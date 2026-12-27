// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  Types characters on the MSX's keyboard, a T-state at a time on the machine's thread, in the order typed: each key
///  is held for <see cref="Frames"/> of the display's frames, then let go for as long; SHIFT or CTRL goes down with
///  a key that needs it.
/// </summary>
/// <remarks>
///  <para>
///   The SVI-728's BIOS scans the matrix in every third frame's interrupt, so three frames down and three up are the
///   fewest that it always sees. The characters are the international keyboard's, or the Panasonics' Japanese one's,
///   which the key tops show. While CAPS LOCK is on, letters are capitals with SHIFT or without, so a small one can't
///   be typed.
///  </para>
/// </remarks>
/// <param name="keyboard">The keyboard.</param>
/// <param name="video">The display, whose frame can change its length on an MSX2.</param>
public sealed class MsxTyping(MsxKeyboard keyboard, IVideoSource video)
{
    /// <summary>
    ///  The frames a key is held, and then let go before the next.
    /// </summary>
    public const int Frames = 3;

    /// <summary>
    ///  The code of F1, which F2 to F10 follow; F6 to F10 are SHIFT with F1 to F5.
    /// </summary>
    public const int FirstFunctionKey = 0x81;

    /// <summary>
    ///  The code of STOP, which pauses a BASIC program.
    /// </summary>
    public const int StopKey = 0x8B;

    /// <summary>
    ///  The code of CAPS LOCK.
    /// </summary>
    public const int CapsKey = 0x8C;

    /// <summary>
    ///  The code of a Japanese keyboard's kana key, which locks as CAPS LOCK does: the keys then type their kana.
    /// </summary>
    public const int KanaKey = 0x8D;

    /// <summary>
    ///  The code of SHIFT with the kana key, after which letters spell kana in roman ones, until it is pressed again.
    /// </summary>
    public const int RomanKanaKey = 0x8E;

    /// <summary>
    ///  The code of the Execute key of the FS-A1WX and the FS-A1ST.
    /// </summary>
    public const int ExecuteKey = 0x8F;

    /// <summary>
    ///  The code of their Cancel key.
    /// </summary>
    public const int CancelKey = 0x90;

    /// <summary>
    ///  The code of the FS-A1ST's PAUSE key, which isn't in the keyboard's matrix: <see cref="MsxMachine"/> takes it,
    ///  and <see cref="Type"/> doesn't.
    /// </summary>
    public const int PauseKey = 0x91;

    private readonly Queue<(MsxKey Key, MsxKey? With)> _keys = new();
    private (MsxKey Key, MsxKey? With)? _down;
    private bool _lastReturn;
    private int _remaining;

    /// <summary>
    ///  Gets or sets what to call when a key is queued.
    /// </summary>
    internal Action? Wake { get; set; }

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
    ///  The character: ASCII, whose control codes are the CTRL keys, but for BS, TAB, RETURN (13 or 10) and ESC,
    ///  which have keys, 3, which is CTRL and STOP together, as breaks a BASIC program, and, as the BIOS numbers
    ///  them, 11, HOME, 18, INS, 24, SELECT, 28 to 31, the cursor keys, right, left, up and down, and 127, DEL; then
    ///  the keys without a character, from <see cref="FirstFunctionKey"/> F1 to F10, to <see cref="CancelKey"/>.
    /// </param>
    /// <returns>
    ///  Whether the keyboard has a key for it, or it is a line feed after a return, which is part of that return.
    /// </returns>
    public bool Type(int code)
    {
        bool lineFeedAfterReturn = _lastReturn && code == '\n';
        _lastReturn = code == '\r';
        if (lineFeedAfterReturn) { return true; }
        if (Key(code, keyboard.IsJapanese) is not { } key) { return false; }
        _keys.Enqueue(key);
        Wake?.Invoke();
        return true;
    }

    /// <summary>
    ///  Runs one T-state: lets go of the key held when its time is up, and presses the next when the last has been let
    ///  go as long.
    /// </summary>
    public void Tick()
    {
        if (_remaining > 0 && --_remaining > 0) { return; }
        if (_down is { } down)
        {
            Set(down, down: false);
            _down = null;
            _remaining = Frames * video.CyclesPerFrame;
            return;
        }

        if (!_keys.TryDequeue(out (MsxKey Key, MsxKey? With) next)) { return; }
        Set(next, down: true);
        _down = next;
        _remaining = Frames * video.CyclesPerFrame;
    }

    /// <summary>
    ///  Gets the key for a character, and the one that goes with it.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <param name="japanese">
    ///  Whether the keyboard is the Panasonics', whose matrix is on the FS-A1WX's schematic. Its yen sign has the
    ///  backslash's code.
    /// </param>
    /// <returns>The key and SHIFT, CTRL or null, or null for a character the keyboard has none for.</returns>
    public static (MsxKey Key, MsxKey? With)? Key(int code, bool japanese = false) =>
        (japanese ? JapaneseKey(code) : null) ?? InternationalKey(code);

    // The keys whose characters differ from the international keyboard's.
    private static (MsxKey Key, MsxKey? With)? JapaneseKey(int code) => code switch
    {
        '"' => (MsxKey.D2, MsxKey.Shift),
        '&' => (MsxKey.D6, MsxKey.Shift),
        '\'' => (MsxKey.D7, MsxKey.Shift),
        '(' => (MsxKey.D8, MsxKey.Shift),
        ')' => (MsxKey.D9, MsxKey.Shift),
        '=' => (MsxKey.Minus, MsxKey.Shift),
        '^' => (MsxKey.Equals, null),
        '~' => (MsxKey.Equals, MsxKey.Shift),
        '@' => (MsxKey.OpenBracket, null),
        '`' => (MsxKey.OpenBracket, MsxKey.Shift),
        '[' => (MsxKey.CloseBracket, null),
        '{' => (MsxKey.CloseBracket, MsxKey.Shift),
        '+' => (MsxKey.Semicolon, MsxKey.Shift),
        ':' => (MsxKey.Quote, null),
        '*' => (MsxKey.Quote, MsxKey.Shift),
        ']' => (MsxKey.Grave, null),
        '}' => (MsxKey.Grave, MsxKey.Shift),
        '_' => (MsxKey.DeadAccent, MsxKey.Shift),
        KanaKey => (MsxKey.Code, null),
        RomanKanaKey => (MsxKey.Code, MsxKey.Shift),
        ExecuteKey => (MsxKey.Execute, null),
        CancelKey => (MsxKey.Cancel, null),
        _ => null
    };

    private static (MsxKey Key, MsxKey? With)? InternationalKey(int code) => code switch
    {
        3 => (MsxKey.Stop, MsxKey.Control),
        '\b' => (MsxKey.Backspace, null),
        '\t' => (MsxKey.Tab, null),
        11 => (MsxKey.Home, null),
        '\r' or '\n' => (MsxKey.Return, null),
        18 => (MsxKey.Insert, null),
        24 => (MsxKey.Select, null),
        0x1B => (MsxKey.Escape, null),
        28 => (MsxKey.Right, null),
        29 => (MsxKey.Left, null),
        30 => (MsxKey.Up, null),
        31 => (MsxKey.Down, null),
        0x7F => (MsxKey.Delete, null),
        >= FirstFunctionKey and < FirstFunctionKey + 5 => (Function(code - FirstFunctionKey), null),
        >= FirstFunctionKey + 5 and < FirstFunctionKey + 10 =>
            (Function(code - FirstFunctionKey - 5), MsxKey.Shift),
        StopKey => (MsxKey.Stop, null),
        CapsKey => (MsxKey.Caps, null),
        >= 1 and <= 26 => (Letter(code - 1), MsxKey.Control),
        ' ' => (MsxKey.Space, null),
        >= 'a' and <= 'z' => (Letter(code - 'a'), null),
        >= 'A' and <= 'Z' => (Letter(code - 'A'), MsxKey.Shift),
        >= '0' and <= '9' => (Digit(code - '0'), null),
        '!' => (MsxKey.D1, MsxKey.Shift),
        '@' => (MsxKey.D2, MsxKey.Shift),
        '#' => (MsxKey.D3, MsxKey.Shift),
        '$' => (MsxKey.D4, MsxKey.Shift),
        '%' => (MsxKey.D5, MsxKey.Shift),
        '^' => (MsxKey.D6, MsxKey.Shift),
        '&' => (MsxKey.D7, MsxKey.Shift),
        '*' => (MsxKey.D8, MsxKey.Shift),
        '(' => (MsxKey.D9, MsxKey.Shift),
        ')' => (MsxKey.D0, MsxKey.Shift),
        '-' => (MsxKey.Minus, null),
        '_' => (MsxKey.Minus, MsxKey.Shift),
        '=' => (MsxKey.Equals, null),
        '+' => (MsxKey.Equals, MsxKey.Shift),
        '\\' => (MsxKey.Backslash, null),
        '|' => (MsxKey.Backslash, MsxKey.Shift),
        '[' => (MsxKey.OpenBracket, null),
        '{' => (MsxKey.OpenBracket, MsxKey.Shift),
        ']' => (MsxKey.CloseBracket, null),
        '}' => (MsxKey.CloseBracket, MsxKey.Shift),
        ';' => (MsxKey.Semicolon, null),
        ':' => (MsxKey.Semicolon, MsxKey.Shift),
        '\'' => (MsxKey.Quote, null),
        '"' => (MsxKey.Quote, MsxKey.Shift),
        '`' => (MsxKey.Grave, null),
        '~' => (MsxKey.Grave, MsxKey.Shift),
        ',' => (MsxKey.Comma, null),
        '<' => (MsxKey.Comma, MsxKey.Shift),
        '.' => (MsxKey.Period, null),
        '>' => (MsxKey.Period, MsxKey.Shift),
        '/' => (MsxKey.Slash, null),
        '?' => (MsxKey.Slash, MsxKey.Shift),
        _ => null
    };

    private void Set((MsxKey Key, MsxKey? With) key, bool down)
    {
        keyboard.SetTyped(key.Key, down);
        if (key.With is { } with) { keyboard.SetTyped(with, down); }
    }

    // The digits, and the letters after A and B, run on from row to row.
    private static MsxKey Digit(int digit) => (MsxKey)(((digit >> 3) << 4) | (digit & 7));

    // F4 and F5 are in the row after F3's.
    private static MsxKey Function(int index) =>
        (MsxKey)(index < 3 ? (int)MsxKey.F1 + index : (int)MsxKey.F4 + index - 3);

    private static MsxKey Letter(int index)
    {
        int position = (int)MsxKey.A - 0x20 + index;
        return (MsxKey)(0x20 + ((position >> 3) << 4) + (position & 7));
    }
}
