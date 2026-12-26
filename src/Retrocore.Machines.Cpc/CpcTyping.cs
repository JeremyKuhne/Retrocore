// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  Types on the CPC's keyboard, a T-state at a time on the machine's thread, in the order typed: each key is held for
///  some of the display's frames, then let go for as many.
/// </summary>
/// <remarks>
///  <para>
///   The firmware scans the keyboard fifty times a second, and a key must be up for two scans before it can be taken
///   again (SOFT 968, 3.1), so a key is down for <see cref="Frames"/> frames and up for as many, one more than that
///   needs. The characters are the British keyboard's.
///  </para>
///  <para>
///   SHIFT or CTRL is down for <see cref="ShiftFrames"/> before its key, as it is under a person's fingers. Both are in
///   row 2, which the firmware reads before most keys', so if they closed together between those reads it would take the
///   key without them.
///  </para>
/// </remarks>
/// <param name="keyboard">The keyboard.</param>
public sealed class CpcTyping(CpcKeyboard keyboard)
{
    /// <summary>
    ///  The frames a key is held, and the frames it is up before the next.
    /// </summary>
    public const int Frames = 3;

    /// <summary>
    ///  The frames SHIFT or CTRL is down before its key.
    /// </summary>
    public const int ShiftFrames = 1;

    /// <summary>
    ///  The code of the first key without a character, function key 0, which the other nine follow.
    /// </summary>
    public const int FirstFunctionKey = 0x80;

    /// <summary>
    ///  The code of COPY.
    /// </summary>
    public const int CopyKey = 0x8A;

    /// <summary>
    ///  The code of the small ENTER key.
    /// </summary>
    public const int EnterKey = 0x8B;

    /// <summary>
    ///  The code of CAPS LOCK, the last key without a character.
    /// </summary>
    public const int CapsLockKey = 0x8C;

    /// <summary>
    ///  The code of the pound sign, the largest that <see cref="Type"/> takes.
    /// </summary>
    public const int PoundSign = 0xA3;

    private readonly Queue<(CpcKey Key, CpcKey? With)> _keys = new();
    private (CpcKey Key, CpcKey? With)? _down;
    private bool _shifting;
    private bool _lastReturn;
    private int _remaining;

    /// <summary>
    ///  Gets the keys typed that have not yet been let go, the one held among them.
    /// </summary>
    public int Pending => _keys.Count + (_down is null ? 0 : 1);

    /// <summary>
    ///  Gets whether a key is held, let go or waiting, so <see cref="Tick"/> has something to do.
    /// </summary>
    public bool IsActive => _remaining > 0 || _keys.Count > 0;

    /// <summary>
    ///  Queues a character's key.
    /// </summary>
    /// <param name="code">
    ///  The character: ASCII, whose control codes are the CTRL keys, but for 8, DEL, 9, TAB, 13 or 10, RETURN, 3 or
    ///  27, ESC, 28 to 31, the cursor keys, right, left, up and down, and 127, CLR; 163 for the pound sign; then the
    ///  keys without a character, from <see cref="FirstFunctionKey"/> to <see cref="CapsLockKey"/>.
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
    ///  Runs one T-state: lets go of the key held when its time is up, and presses the next, its shift first, when the
    ///  last has been let go as long.
    /// </summary>
    public void Tick()
    {
        if (_remaining > 0 && --_remaining > 0) { return; }
        if (_down is { } down)
        {
            if (_shifting)
            {
                PressKey(down.Key);
                return;
            }

            if (down.With is { } with) { keyboard.SetTyped(with, down: false); }
            keyboard.SetTyped(down.Key, down: false);
            _down = null;
            _remaining = Frames * CpcVideo.FrameCycles;
            return;
        }

        if (!_keys.TryDequeue(out (CpcKey Key, CpcKey? With) next)) { return; }
        _down = next;
        if (next.With is not { } shift)
        {
            PressKey(next.Key);
            return;
        }

        keyboard.SetTyped(shift, down: true);
        _shifting = true;
        _remaining = ShiftFrames * CpcVideo.FrameCycles;
    }

    /// <summary>
    ///  Gets the key for a character, and the one that goes with it.
    /// </summary>
    /// <param name="code">The character, as <see cref="Type"/> takes it.</param>
    /// <returns>The key and SHIFT, CTRL or null, or null for a character the keyboard has none for.</returns>
    public static (CpcKey Key, CpcKey? With)? Key(int code)
    {
        const string Plain = "[]\\^-@;:/.,";
        const string Shifted = "{}`\u00A3=|+*?><";
        ReadOnlySpan<CpcKey> symbols =
        [
            CpcKey.OpenBracket, CpcKey.CloseBracket, CpcKey.Backslash, CpcKey.Caret, CpcKey.Minus, CpcKey.At,
            CpcKey.Semicolon, CpcKey.Colon, CpcKey.Slash, CpcKey.Period, CpcKey.Comma
        ];

        switch (code)
        {
            case 3 or 0x1B: return (CpcKey.Escape, null);
            case '\b': return (CpcKey.Delete, null);
            case '\t': return (CpcKey.Tab, null);
            case '\r' or '\n': return (CpcKey.Return, null);
            case 28: return (CpcKey.CursorRight, null);
            case 29: return (CpcKey.CursorLeft, null);
            case 30: return (CpcKey.CursorUp, null);
            case 31: return (CpcKey.CursorDown, null);
            case 127: return (CpcKey.Clr, null);
            case ' ': return (CpcKey.Space, null);
            case CopyKey: return (CpcKey.Copy, null);
            case EnterKey: return (CpcKey.KeypadEnter, null);
            case CapsLockKey: return (CpcKey.CapsLock, null);
            case >= FirstFunctionKey and < CopyKey: return (Function(code - FirstFunctionKey), null);
            case >= 1 and <= 26: return (Letter(code + 0x40), CpcKey.Control);
            case >= '0' and <= '9': return (Digit(code - '0'), null);
            case >= 'a' and <= 'z': return (Letter(code & 0xDF), null);
            case >= 'A' and <= 'Z': return (Letter(code), CpcKey.Shift);
        }

        if (code is < 0 or > 0xFF) { return null; }
        int symbol = Plain.IndexOf((char)code);
        if (symbol >= 0) { return (symbols[symbol], null); }
        symbol = Shifted.IndexOf((char)code);
        if (symbol >= 0) { return (symbols[symbol], CpcKey.Shift); }
        int digit = "_!\"#$%&'()".IndexOf((char)code);
        return digit >= 0 ? (Digit(digit), CpcKey.Shift) : null;
    }

    private static CpcKey Digit(int digit) => Enum.Parse<CpcKey>($"D{digit}");

    private static CpcKey Function(int number) => Enum.Parse<CpcKey>($"F{number}");

    private static CpcKey Letter(int letter) => Enum.Parse<CpcKey>([(char)letter]);

    private void PressKey(CpcKey key)
    {
        keyboard.SetTyped(key, down: true);
        _shifting = false;
        _remaining = Frames * CpcVideo.FrameCycles;
    }
}
