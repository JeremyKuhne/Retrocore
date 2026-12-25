// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Types characters on the IBM PC's keyboard in the order given: each key goes down and up again, with Shift or Ctrl
///  around it if it needs one, and the next waits until the BIOS has room for it.
/// </summary>
/// <remarks>
///  <para>
///   The BIOS keeps 15 keystrokes between the pointers at <c>0041Ah</c> and <c>0041Ch</c> and drops the rest with a
///   beep, so a key waits while they are full.
///  </para>
/// </remarks>
public sealed class PcTyping
{
    /// <summary>
    ///  The code of F1, which F2 to F10 follow.
    /// </summary>
    public const int FirstFunctionKey = 0x81;

    /// <summary>
    ///  The largest code.
    /// </summary>
    public const int LastCode = FirstFunctionKey + 9;

    private const int GapClocks = PcTiming.ClockHertz / 100;

    private readonly PcBus _bus;
    private readonly Queue<(PcKey Key, PcKey? With)> _keys = [];
    private bool _lastReturn;
    private int _wait;

    /// <summary>
    ///  Creates the typist.
    /// </summary>
    /// <param name="bus">The machine's bus.</param>
    internal PcTyping(PcBus bus) => _bus = bus;

    /// <summary>
    ///  Gets the keys not yet typed.
    /// </summary>
    public int Pending => _keys.Count;

    /// <summary>
    ///  Queues a character's key.
    /// </summary>
    /// <param name="code">
    ///  The character: ASCII, whose control codes are the Ctrl keys, but for BS, Tab, Enter (13 or 10) and Esc, which
    ///  have keys, 28 to 31, the cursor keys, right, left, up and down, and 127, Del; then F1 to F10 from
    ///  <see cref="FirstFunctionKey"/>.
    /// </param>
    /// <returns>
    ///  Whether the keyboard has a key for it, or it is a line feed after a return, which is part of that return.
    /// </returns>
    public bool Type(int code)
    {
        bool lineFeedAfterReturn = _lastReturn && code == '\n';
        _lastReturn = code == '\r';
        if (lineFeedAfterReturn) { return true; }
        if (Key(code) is not { } key) { return false; }
        _keys.Enqueue(key);
        return true;
    }

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    internal void Clock()
    {
        if (_keys.Count == 0 || --_wait > 0) { return; }
        _wait = GapClocks;
        if (_bus.Keyboard.Pending != 0 || IsBufferFull) { return; }
        (PcKey key, PcKey? with) = _keys.Dequeue();
        if (with is { } shift) { _bus.Keyboard.SetKey(shift, down: true); }
        _bus.Keyboard.SetKey(key, down: true);
        _bus.Keyboard.SetKey(key, down: false);
        if (with is { } same) { _bus.Keyboard.SetKey(same, down: false); }
    }

    // The buffer is 1Eh to 3Dh of segment 40h, and full when the tail is one word behind the head.
    private bool IsBufferFull
    {
        get
        {
            int next = _bus.Peek(0x41C) + 2;
            return (next == 0x3E ? 0x1E : next) == _bus.Peek(0x41A);
        }
    }

    /// <summary>
    ///  Gets the key for a character, and the one held with it.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <returns>The key and Shift, Ctrl or null, or null for a character the keyboard has none for.</returns>
    public static (PcKey Key, PcKey? With)? Key(int code)
    {
        const string Plain = "1234567890-=\0\0qwertyuiop[]\0\0asdfghjkl;'`\0\\zxcvbnm,./\0\0\0 ";
        const string Shifted = "!@#$%^&*()_+\0\0QWERTYUIOP{}\0\0ASDFGHJKL:\"~\0|ZXCVBNM<>?";

        switch (code)
        {
            case '\b': return (PcKey.Backspace, null);
            case '\t': return (PcKey.Tab, null);
            case '\r' or '\n': return (PcKey.Enter, null);
            case 0x1B: return (PcKey.Escape, null);
            case 28: return (PcKey.Keypad6, null);
            case 29: return (PcKey.Keypad4, null);
            case 30: return (PcKey.Keypad8, null);
            case 31: return (PcKey.Keypad2, null);
            case 0x7F: return (PcKey.KeypadPeriod, null);
            case >= FirstFunctionKey and <= LastCode:
                return (PcKey.F1 + (byte)(code - FirstFunctionKey), null);
            case >= 1 and <= 26:
                return (PcKey.D1 + (byte)Plain.IndexOf((char)('a' + code - 1)), PcKey.Control);
            case < ' ' or > '~': return null;
        }

        int plain = Plain.IndexOf((char)code);
        if (plain >= 0) { return (PcKey.D1 + (byte)plain, null); }
        int shifted = Shifted.IndexOf((char)code);
        return shifted >= 0 ? (PcKey.D1 + (byte)shifted, PcKey.LeftShift) : null;
    }
}
