// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The PCjr's cordless keyboard of 62 keys, and the serial line that it sends their codes on.
/// </summary>
/// <remarks>
///  <para>
///   From "Cordless Keyboard" and "Keyboard Encoding" in the <i>IBM PCjr Technical Reference</i> (November 1983). A key
///   sends its code when pressed and that with bit 7 when let go, and the last one pressed repeats, the
///   shift keys too. Sixteen codes wait their turn; more are lost, and FFh, "keyboard
///   buffer full", follows the sixteen. A code is 21 cells of 440 µs: a start bit, eight
///   bits of data from the lowest, a bit that makes their parity odd, and eleven stop bits. A 1 is high for the cell's
///   first half and low for the other, a 0 the other way around, and a stop bit is low. The start bit is a 1. The
///   machine has no hardware for any of it: a line that goes high makes an NMI, whose routine times the cells.
///  </para>
///  <para>
///   The keys have the codes of those of the PC's keyboard, and <see cref="FunctionKey"/> is a new one. What the PC
///   has and this keyboard doesn't comes from two or three keys together, which <see cref="SetKey"/> presses for it, as
///   the manual's table has them. The line is infrared light or a cable, which look the same from here; the machine is
///   told that there is no cable.
///  </para>
///  <para>
///   IBM's manual gives no times for repeating keys. A key repeats here after half a second and then 10 times a second.
///  </para>
/// </remarks>
public sealed class PcjrKeyboard
{
    /// <summary>
    ///  Fn, the key that the PC's keyboard doesn't have.
    /// </summary>
    public const PcKey FunctionKey = (PcKey)0x54;

    /// <summary>
    ///  The codes the keyboard holds.
    /// </summary>
    public const int BufferSize = 16;

    /// <summary>
    ///  The processor's clocks in half a bit's cell of 440 µs.
    /// </summary>
    internal const int HalfCellClocks = (int)(PcTiming.ClockHertz * 220L / 1_000_000);

    private const byte BufferFull = 0xFF;
    private const int DataBits = 8;
    private const int StopBits = 11;
    private const int HalfCells = 2 * (1 + DataBits + 1 + StopBits);
    private const int RepeatDelayClocks = PcTiming.ClockHertz / 2;
    private const int RepeatClocks = PcTiming.ClockHertz / 10;

    private readonly Queue<byte> _codes = [];

    // How many of the keys that the host holds need each of the keyboard's own.
    private readonly int[] _holds = new int[0x80];

    // The keyboard's keys that each key the host holds went to.
    private readonly PcKey[]?[] _pressed = new PcKey[0x80][];

    // The cells of the code being sent, a half to a bit, the first in bit 0.
    private long _halves;
    private int _halvesLeft;
    private int _clocks;
    private int _repeating;
    private PcKey? _repeat;

    /// <summary>
    ///  Gets the line's level.
    /// </summary>
    public bool Data { get; private set; }

    /// <summary>
    ///  Gets the codes the keyboard has still to send, with the one being sent.
    /// </summary>
    public int Pending => _codes.Count + (_halvesLeft != 0 ? 1 : 0);

    /// <summary>
    ///  Gets whether the keyboard has work to clock.
    /// </summary>
    internal bool IsActive => _repeat is not null || Pending != 0;

    /// <summary>
    ///  Gets or sets the callback when a code is queued.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets whether a key of the keyboard is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is down.</returns>
    public bool IsDown(PcKey key) => _holds[(int)key & 0x7F] != 0;

    /// <summary>
    ///  Presses or lets go of a key, or the keys that stand in for one of the PC's.
    /// </summary>
    /// <param name="key">The key, one of the PC's or <see cref="FunctionKey"/>.</param>
    /// <param name="down">Whether it is down.</param>
    /// <returns>Whether the keyboard has it.</returns>
    public bool SetKey(PcKey key, bool down)
    {
        if ((int)key >= _pressed.Length) { return false; }
        ref PcKey[]? pressed = ref _pressed[(int)key];
        if (!down)
        {
            if (pressed is null) { return KeysOf(key).Length != 0; }
            for (int index = pressed.Length - 1; index >= 0; index--) { Release(pressed[index]); }
            pressed = null;
            return true;
        }

        if (pressed is not null) { return true; }
        PcKey[] keys = KeysOf(key);
        if (keys.Length == 0) { return false; }
        pressed = keys;
        foreach (PcKey own in keys) { Press(own); }
        return true;
    }

    /// <summary>
    ///  Lets go of every key.
    /// </summary>
    public void ReleaseAll()
    {
        for (int key = 0; key < _pressed.Length; key++)
        {
            if (_pressed[key] is not null) { SetKey((PcKey)key, down: false); }
        }
    }

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    internal void Clock()
    {
        if (_repeat is { } key && --_repeating <= 0)
        {
            _repeating = RepeatClocks;
            Add((byte)key);
        }

        if (_halvesLeft == 0)
        {
            if (_codes.Count == 0) { return; }
            _halves = Encode(_codes.Dequeue());
            _halvesLeft = HalfCells;
            _clocks = 0;
        }

        if (_clocks == 0) { Data = (_halves & 1) != 0; }
        if (++_clocks < HalfCellClocks) { return; }
        _clocks = 0;
        _halves >>= 1;
        _halvesLeft--;
    }

    private static long Encode(byte code)
    {
        int parity = 1 ^ (int.PopCount(code) & 1);
        int bits = 1 | (code << 1) | (parity << (1 + DataBits));
        long halves = 0;
        for (int bit = 0; bit < 1 + DataBits + 1; bit++)
        {
            halves |= ((bits >> bit) & 1) != 0 ? 1L << (bit * 2) : 2L << (bit * 2);
        }

        return halves;
    }

    // The keyboard's keys for one of the PC's: itself, or what the manual's table of the 83 keys' functions gives. With
    // Shift, the two that Alt stands in for are the characters above them.
    private PcKey[] KeysOf(PcKey key) => key switch
    {
        PcKey.Backquote => [PcKey.Alt, IsShifted ? PcKey.RightBracket : PcKey.Quote],
        PcKey.Backslash => [PcKey.Alt, IsShifted ? PcKey.LeftBracket : PcKey.Slash],
        PcKey.PrintScreen => IsControl
            ? [FunctionKey, PcKey.E]
            : IsShifted ? [FunctionKey, PcKey.P] : [PcKey.Alt, PcKey.Period],
        >= PcKey.F1 and <= PcKey.F10 => [FunctionKey, PcKey.D1 + (byte)(key - PcKey.F1)],
        PcKey.NumLock => IsControl ? [FunctionKey, PcKey.Q] : [PcKey.Alt, FunctionKey, PcKey.N],
        PcKey.ScrollLock => [FunctionKey, IsControl ? PcKey.B : PcKey.S],
        PcKey.Keypad7 => [FunctionKey, PcKey.Keypad8],
        PcKey.Keypad9 => [FunctionKey, PcKey.Keypad4],
        PcKey.Keypad1 => [FunctionKey, PcKey.Keypad2],
        PcKey.Keypad3 => [FunctionKey, PcKey.Keypad6],
        PcKey.KeypadMinus => [FunctionKey, PcKey.Minus],
        PcKey.KeypadPlus => [FunctionKey, PcKey.Equals],
        PcKey.Keypad5 => [],
        >= PcKey.Escape and <= FunctionKey => [key],
        _ => []
    };

    private bool IsControl => IsDown(PcKey.Control);

    private bool IsShifted => IsDown(PcKey.LeftShift) || IsDown(PcKey.RightShift);

    private void Press(PcKey key)
    {
        if (_holds[(int)key]++ != 0) { return; }
        Add((byte)key);
        _repeat = key;
        _repeating = RepeatDelayClocks;
    }

    private void Release(PcKey key)
    {
        if (--_holds[(int)key] != 0) { return; }
        Add((byte)((byte)key | 0x80));
        if (_repeat == key) { _repeat = null; }
    }

    private void Add(byte code)
    {
        if (_codes.Count < BufferSize)
        {
            _codes.Enqueue(code);
        }
        else if (!_codes.Contains(BufferFull))
        {
            _codes.Enqueue(BufferFull);
        }

        Wake?.Invoke();
    }
}
