// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Machines.Chips;

namespace Retrocore.Desktop;

/// <summary>
///  The Apple IIgs's or the Macintosh's keys the screen holds down: by a key of the host's while it is down, or by a button that latches
///  one, such as Open Apple.
/// </summary>
/// <remarks>
///  <para>
///   The keys go by their place on the keyboard, as the display panel's <c>iigsKeys</c> have them, so that Open Apple
///   and Option, the Alt keys, work with any key and with the mouse. Caps Lock is a switch, as theirs is: each press
///   turns it over.
///  </para>
///  <para>
///   The Macintosh's Command is Ctrl, whose shortcuts are the host's own, and its Option either Alt; the Macintosh SE's
///   Control is Right Ctrl. A key that a model's keyboard doesn't have isn't held, so that the host's keypad types on
///   the Macintosh 128K and 512K, without theirs.
///  </para>
/// </remarks>
/// <param name="send">Presses or lets go of a key, by its Apple Desktop Bus code.</param>
internal sealed class HeldKeys(Action<(byte Code, bool Down)> send)
{
    private static readonly Dictionary<PhysicalKey, byte> s_codes = new()
    {
        [PhysicalKey.A] = 0x00,
        [PhysicalKey.S] = 0x01,
        [PhysicalKey.D] = 0x02,
        [PhysicalKey.F] = 0x03,
        [PhysicalKey.H] = 0x04,
        [PhysicalKey.G] = 0x05,
        [PhysicalKey.Z] = 0x06,
        [PhysicalKey.X] = 0x07,
        [PhysicalKey.C] = 0x08,
        [PhysicalKey.V] = 0x09,
        [PhysicalKey.B] = 0x0B,
        [PhysicalKey.Q] = 0x0C,
        [PhysicalKey.W] = 0x0D,
        [PhysicalKey.E] = 0x0E,
        [PhysicalKey.R] = 0x0F,
        [PhysicalKey.Y] = 0x10,
        [PhysicalKey.T] = 0x11,
        [PhysicalKey.Digit1] = 0x12,
        [PhysicalKey.Digit2] = 0x13,
        [PhysicalKey.Digit3] = 0x14,
        [PhysicalKey.Digit4] = 0x15,
        [PhysicalKey.Digit6] = 0x16,
        [PhysicalKey.Digit5] = 0x17,
        [PhysicalKey.Equal] = 0x18,
        [PhysicalKey.Digit9] = 0x19,
        [PhysicalKey.Digit7] = 0x1A,
        [PhysicalKey.Minus] = 0x1B,
        [PhysicalKey.Digit8] = 0x1C,
        [PhysicalKey.Digit0] = 0x1D,
        [PhysicalKey.BracketRight] = 0x1E,
        [PhysicalKey.O] = 0x1F,
        [PhysicalKey.U] = 0x20,
        [PhysicalKey.BracketLeft] = 0x21,
        [PhysicalKey.I] = 0x22,
        [PhysicalKey.P] = 0x23,
        [PhysicalKey.Enter] = AdbKeyboard.Return,
        [PhysicalKey.L] = 0x25,
        [PhysicalKey.J] = 0x26,
        [PhysicalKey.Quote] = 0x27,
        [PhysicalKey.K] = 0x28,
        [PhysicalKey.Semicolon] = 0x29,
        [PhysicalKey.Backslash] = 0x2A,
        [PhysicalKey.Comma] = 0x2B,
        [PhysicalKey.Slash] = 0x2C,
        [PhysicalKey.N] = 0x2D,
        [PhysicalKey.M] = 0x2E,
        [PhysicalKey.Period] = 0x2F,
        [PhysicalKey.Tab] = 0x30,
        [PhysicalKey.Space] = AdbKeyboard.Space,
        [PhysicalKey.Backquote] = 0x32,
        [PhysicalKey.Backspace] = AdbKeyboard.Delete,
        [PhysicalKey.Delete] = AdbKeyboard.Delete,
        [PhysicalKey.Escape] = AdbKeyboard.Escape,
        [PhysicalKey.ControlLeft] = AdbKeyboard.Control,
        [PhysicalKey.ControlRight] = AdbKeyboard.Control,
        [PhysicalKey.AltLeft] = AdbKeyboard.Command,
        [PhysicalKey.AltRight] = AdbKeyboard.Option,
        [PhysicalKey.ShiftLeft] = AdbKeyboard.Shift,
        [PhysicalKey.ShiftRight] = AdbKeyboard.Shift,
        [PhysicalKey.ArrowLeft] = AdbKeyboard.LeftArrow,
        [PhysicalKey.ArrowRight] = AdbKeyboard.RightArrow,
        [PhysicalKey.ArrowDown] = AdbKeyboard.DownArrow,
        [PhysicalKey.ArrowUp] = AdbKeyboard.UpArrow,
        [PhysicalKey.NumPadDecimal] = 0x41,
        [PhysicalKey.NumPadMultiply] = 0x43,
        [PhysicalKey.NumPadAdd] = 0x45,
        [PhysicalKey.NumLock] = 0x47,
        [PhysicalKey.NumPadDivide] = 0x4B,
        [PhysicalKey.NumPadEnter] = 0x4C,
        [PhysicalKey.NumPadSubtract] = 0x4E,
        [PhysicalKey.NumPadEqual] = 0x51,
        [PhysicalKey.NumPad0] = 0x52,
        [PhysicalKey.NumPad1] = 0x53,
        [PhysicalKey.NumPad2] = 0x54,
        [PhysicalKey.NumPad3] = 0x55,
        [PhysicalKey.NumPad4] = 0x56,
        [PhysicalKey.NumPad5] = 0x57,
        [PhysicalKey.NumPad6] = 0x58,
        [PhysicalKey.NumPad7] = 0x59,
        [PhysicalKey.NumPad8] = 0x5B,
        [PhysicalKey.NumPad9] = 0x5C
    };

    // Where the Macintosh's keys are other ones.
    private static readonly Dictionary<PhysicalKey, byte> s_macintosh = new()
    {
        [PhysicalKey.ControlLeft] = AdbKeyboard.Command,
        [PhysicalKey.ControlRight] = AdbKeyboard.Command,
        [PhysicalKey.AltLeft] = AdbKeyboard.Option
    };

    private readonly Dictionary<PhysicalKey, byte> _down = [];
    private readonly HashSet<byte> _latched = [];
    private bool _capsLockDown;

    /// <summary>
    ///  Holds a key the host's keyboard has pressed; its repeats hold nothing more.
    /// </summary>
    /// <param name="key">The host's key.</param>
    /// <param name="machine">The launch's machine, <c>apple2gs</c> or a Macintosh's such as <c>mac128k</c>.</param>
    /// <returns>Whether the machine has the key.</returns>
    internal bool Press(PhysicalKey key, string machine)
    {
        if (key == PhysicalKey.CapsLock)
        {
            if (_capsLockDown) { return true; }
            _capsLockDown = true;
            ToggleLatch(AdbKeyboard.CapsLock);
            return true;
        }

        if (_down.ContainsKey(key)) { return true; }
        if (Code(key, machine) is not { } code) { return false; }
        bool was = IsDown(code);
        _down[key] = code;
        if (!was) { send((code, Down: true)); }
        return true;
    }

    private static byte? Code(PhysicalKey key, string machine)
    {
        if (!s_codes.TryGetValue(key, out byte code)) { return null; }
        if (machine == "apple2gs" || (machine == "macse" && key == PhysicalKey.ControlRight)) { return code; }
        if (s_macintosh.TryGetValue(key, out byte other)) { return other; }

        // Only the Plus and the SE have the arrow keys and the keypad, and only the SE Escape.
        return code switch
        {
            AdbKeyboard.Escape => machine == "macse" ? code : null,
            >= AdbKeyboard.LeftArrow => machine is "macse" or "macplus" ? code : null,
            _ => code
        };
    }

    /// <summary>
    ///  Lets go of a key, unless another of the host's keys or a latch still holds it.
    /// </summary>
    /// <param name="key">The host's key.</param>
    /// <returns>Whether the key was held.</returns>
    internal bool Release(PhysicalKey key)
    {
        if (key == PhysicalKey.CapsLock)
        {
            bool was = _capsLockDown;
            _capsLockDown = false;
            return was;
        }

        if (!_down.Remove(key, out byte code)) { return false; }
        if (!IsDown(code)) { send((code, Down: false)); }
        return true;
    }

    /// <summary>
    ///  Latches a key down, or lets go of its latch.
    /// </summary>
    /// <param name="code">The key's code.</param>
    internal void ToggleLatch(byte code)
    {
        bool was = IsDown(code);
        if (!_latched.Remove(code)) { _latched.Add(code); }
        bool now = IsDown(code);
        if (now != was) { send((code, now)); }
    }

    /// <summary>
    ///  Gets whether a key is down, held or latched.
    /// </summary>
    /// <param name="code">The key's code.</param>
    /// <returns><see langword="true"/> while it is down.</returns>
    internal bool IsDown(byte code) => _latched.Contains(code) || _down.ContainsValue(code);

    /// <summary>
    ///  Lets go of the keys the host's keyboard holds, as when the screen loses it; the latched ones stay down.
    /// </summary>
    internal void ReleaseAll()
    {
        _capsLockDown = false;
        foreach (PhysicalKey key in _down.Keys.ToArray()) { Release(key); }
    }

    /// <summary>
    ///  Forgets every key and latch, sending nothing, for another machine.
    /// </summary>
    internal void Clear()
    {
        _down.Clear();
        _capsLockDown = false;
        _latched.Clear();
    }
}
