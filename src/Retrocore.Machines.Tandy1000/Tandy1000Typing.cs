// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  Types characters on the Tandy 1000's keyboard in order, on the machine's thread: each key goes down, with SHIFT or
///  CTRL if it needs one, and is let go half its time later.
/// </summary>
/// <remarks>
///  <para>
///   A character takes a thirtieth of a second, so that a program taking them as they come keeps the BIOS's buffer of
///   15 from filling. The backslash, tilde, bar and accent are the keypad's 7, 8, 4 and 2, which the BIOS reads as such
///   while NUM LOCK is off, or with SHIFT while it is on. While CAPS is on, the letters come out in the other case.
///  </para>
/// </remarks>
/// <param name="keyboard">The keyboard.</param>
public sealed class Tandy1000Typing(Tandy1000Keyboard keyboard)
{
    // A sixtieth of a second.
    private const int HalfDots = 238_636;

    private readonly Queue<int> _codes = new();
    private Tandy1000Key? _key;
    private Tandy1000Key? _with;
    private bool _lastReturn;
    private int _remaining;

    /// <summary>
    ///  Gets or sets the callback when a key is queued.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets the characters typed whose codes the keyboard has not yet all sent.
    /// </summary>
    public int Pending => _codes.Count + (_key is null && keyboard.Pending == 0 ? 0 : 1);

    /// <summary>
    ///  Queues a character's key.
    /// </summary>
    /// <param name="code">
    ///  The character: ASCII, whose control codes are the CTRL keys, but for BS, TAB, ENTER (13 or 10) and ESC, which
    ///  have keys, and 127, which is DELETE.
    /// </param>
    /// <returns>
    ///  Whether the keyboard has a key for it, or it is a line feed after a return, which is part of that return.
    /// </returns>
    public bool Type(int code)
    {
        bool lineFeedAfterReturn = _lastReturn && code == '\n';
        _lastReturn = code == '\r';
        if (lineFeedAfterReturn) { return true; }
        if (Key(code, numLocked: false) is null) { return false; }
        _codes.Enqueue(code);
        Wake?.Invoke();
        return true;
    }

    /// <summary>
    ///  Gets whether a key or the pause after it is still in progress, or another character is waiting.
    /// </summary>
    internal bool IsActive => _remaining > 0 || _key.HasValue || _codes.Count != 0;

    /// <summary>
    ///  Runs some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots)
    {
        if (_remaining > 0 && (_remaining -= dots) > 0) { return; }
        if (_key is { } down)
        {
            keyboard.SetKey(down, down: false);
            if (_with is { } held) { keyboard.SetKey(held, down: false); }
            _key = _with = null;
            _remaining = HalfDots;
            return;
        }

        // The next key waits until the keyboard has sent the last one's codes, as the computer takes none while it is busy.
        if (keyboard.Pending != 0) { return; }
        if (!_codes.TryDequeue(out int code) || Key(code, keyboard.NumLocked) is not { } next) { return; }
        (_key, _with) = next;
        if (_with is { } with) { keyboard.SetKey(with, down: true); }
        keyboard.SetKey(next.Key, down: true);
        _remaining = HalfDots;
    }

    /// <summary>
    ///  Gets the key for a character, and the one that goes with it.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <param name="numLocked">Whether NUM LOCK is on.</param>
    /// <returns>The key and SHIFT, CTRL or null, or null for a character the keyboard has none for.</returns>
    public static (Tandy1000Key Key, Tandy1000Key? With)? Key(int code, bool numLocked) => code switch
    {
        '\b' => (Tandy1000Key.Backspace, null),
        '\t' => (Tandy1000Key.Tab, null),
        '\r' or '\n' => (Tandy1000Key.Enter, null),
        0x1B => (Tandy1000Key.Escape, null),
        0x7F => (Tandy1000Key.Delete, null),
        >= 1 and <= 26 => (Letter(code - 1), Tandy1000Key.Control),
        ' ' => (Tandy1000Key.Space, null),
        >= 'a' and <= 'z' => (Letter(code - 'a'), null),
        >= 'A' and <= 'Z' => (Letter(code - 'A'), Tandy1000Key.LeftShift),
        '0' => (Tandy1000Key.D0, null),
        >= '1' and <= '9' => (Offset(Tandy1000Key.D1, code - '1'), null),
        ')' => (Tandy1000Key.D0, Tandy1000Key.LeftShift),
        '\\' => (Tandy1000Key.Keypad7, numLocked ? Tandy1000Key.LeftShift : null),
        '~' => (Tandy1000Key.Keypad8, numLocked ? Tandy1000Key.LeftShift : null),
        '|' => (Tandy1000Key.Keypad4, numLocked ? Tandy1000Key.LeftShift : null),
        '`' => (Tandy1000Key.Keypad2, numLocked ? Tandy1000Key.LeftShift : null),
        '-' => (Tandy1000Key.Minus, null),
        '=' => (Tandy1000Key.EqualSign, null),
        '[' => (Tandy1000Key.LeftBracket, null),
        ']' => (Tandy1000Key.RightBracket, null),
        ';' => (Tandy1000Key.Semicolon, null),
        '\'' => (Tandy1000Key.Quote, null),
        ',' => (Tandy1000Key.Comma, null),
        '.' => (Tandy1000Key.Period, null),
        '/' => (Tandy1000Key.Slash, null),
        >= ' ' and < 0x7F => Shifted(code) is { } key ? (key, Tandy1000Key.LeftShift) : null,
        _ => null
    };

    private static Tandy1000Key? Shifted(int code)
    {
        int digit = "!@#$%^&*(".IndexOf((char)code);
        if (digit >= 0) { return Offset(Tandy1000Key.D1, digit); }
        return code switch
        {
            '_' => Tandy1000Key.Minus,
            '+' => Tandy1000Key.EqualSign,
            '{' => Tandy1000Key.LeftBracket,
            '}' => Tandy1000Key.RightBracket,
            ':' => Tandy1000Key.Semicolon,
            '"' => Tandy1000Key.Quote,
            '<' => Tandy1000Key.Comma,
            '>' => Tandy1000Key.Period,
            '?' => Tandy1000Key.Slash,
            _ => null
        };
    }

    // The keyboard's letters, A to Z, by the row and place of each.
    private static Tandy1000Key Letter(int index)
    {
        char letter = (char)('A' + index);
        int place = "QWERTYUIOP".IndexOf(letter);
        if (place >= 0) { return Offset(Tandy1000Key.Q, place); }
        place = "ASDFGHJKL".IndexOf(letter);
        return place >= 0 ? Offset(Tandy1000Key.A, place) : Offset(Tandy1000Key.Z, "ZXCVBNM".IndexOf(letter));
    }

    private static Tandy1000Key Offset(Tandy1000Key first, int place) => (Tandy1000Key)((int)first + place);
}
