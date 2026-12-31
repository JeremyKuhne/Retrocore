// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  Types characters on the Adam's keyboard, one T-state at a time on the machine's thread, in the order typed: each
///  key waits its step after the last key is let go, or after it is typed while idle, then is held for its step (a
///  step is <see cref="HoldCycles"/> T-states, RETURN's <see cref="ReturnCycles"/>); a character that needs SHIFT has
///  it held alone for <see cref="ShiftCycles"/> first.
/// </summary>
/// <remarks>
///  <para>
///   The keyboard's firmware takes one change of the matrix at a time: it looks for one from row 12 down and waits
///   ten ticks of its timer, about 10 ms, for it to settle before sending it. Each step here lasts three frames,
///   about the 50 ms of MAME's natural keyboard, and SHIFT goes down a step before its key, as there; RETURN's steps
///   are 200 ms, as there too. The typed key is held apart from the keys pressed with
///   <see cref="AdamKeyboard.SetKey(AdamKey, bool)"/>. The characters are those MAME's <c>kb.cpp</c> gives the keys,
///   and besides them a line feed for RETURN (one after a carriage return is left out, as MAME does) and escape
///   (<c>$1B</c>) for ESCAPE/WP, and Control-C.
///  </para>
/// </remarks>
/// <param name="keyboard">The keyboard.</param>
public sealed class AdamTyping(AdamKeyboard keyboard)
{
    /// <summary>
    ///  The T-states a typed key other than RETURN is held, and let go before it: three NTSC frames.
    /// </summary>
    public const int HoldCycles = 3 * 59_736;

    /// <summary>
    ///  The T-states SHIFT is held alone before a shifted key goes down with it: three NTSC frames.
    /// </summary>
    public const int ShiftCycles = 3 * 59_736;

    /// <summary>
    ///  The first of the codes that type a key by itself, whatever character it has or lacks: <see cref="KeyCodes"/>
    ///  plus the <see cref="AdamKey"/>, through <c>$E0</c> for HOME.
    /// </summary>
    public const int KeyCodes = 0x80;

    /// <summary>
    ///  Control-C, which stops a SmartBASIC program: the only code typed with CONTROL.
    /// </summary>
    public const int Break = 3;

    /// <summary>
    ///  The T-states RETURN is held, and let go before it: twelve NTSC frames, MAME's 200 ms.
    /// </summary>
    public const int ReturnCycles = 12 * 59_736;

    private readonly Queue<(AdamKey Key, AdamKey? With)> _keys = new();
    private (AdamKey Key, AdamKey With)? _shifting;
    private bool _holding;
    private bool _lastReturn;
    private int _remaining;

    /// <summary>
    ///  Gets the keys typed that have not yet been let go, the one held among them.
    /// </summary>
    public int Pending => _keys.Count + (_holding || _shifting is not null ? 1 : 0);

    /// <summary>
    ///  Gets whether a key is held, let go or waiting, so <see cref="Tick"/> has something to do.
    /// </summary>
    public bool IsActive => _remaining > 0 || _keys.Count > 0;

    /// <summary>
    ///  Queues a character's key.
    /// </summary>
    /// <param name="code">
    ///  The character: printable ASCII, or a tab, return (carriage return or line feed), backspace, escape or
    ///  <see cref="Break"/>; or <see cref="KeyCodes"/> plus a key, to type that key alone.
    /// </param>
    /// <returns>
    ///  Whether the keyboard has a key for it, or it is a line feed after a carriage return, which is left out as part
    ///  of that return; a character the keyboard lacks is left out.
    /// </returns>
    public bool Type(int code)
    {
        // As MAME's natural keyboard does, a line feed after a carriage return is the same return.
        bool lineFeedAfterReturn = _lastReturn && code == '\n';
        _lastReturn = code == '\r';
        if (lineFeedAfterReturn) { return true; }
        (AdamKey Key, AdamKey? With) key;
        if (code == Break) { key = (AdamKey.C, AdamKey.Control); }
        else if (Key(code) is { } found) { key = (found.Key, found.Shift ? AdamKey.Shift : null); }
        else { return false; }


        // Typed while idle, a key waits its step before it goes down, as MAME's first key does.
        if (!IsActive) { _remaining = Step(key.Key); }
        _keys.Enqueue(key);
        return true;
    }

    /// <summary>
    ///  Runs one T-state: presses the next key when the last has been let go long enough (SHIFT first, alone, if the
    ///  key needs it), and lets go of the one held when its time is up.
    /// </summary>
    public void Tick()
    {
        if (_remaining > 0 && --_remaining > 0) { return; }
        if (_shifting is { } shifted)
        {
            keyboard.SetTyped(shifted.Key, shifted.With);
            _shifting = null;
            Hold(shifted.Key);
            return;
        }

        if (_holding)
        {
            keyboard.SetTyped(key: null, with: null);
            _holding = false;
            // MAME waits the next key's step before pressing it, and with none left is idle.
            _remaining = _keys.TryPeek(out (AdamKey Key, AdamKey? With) next) ? Step(next.Key) : 0;
            return;
        }

        if (!_keys.TryDequeue(out (AdamKey Key, AdamKey? With) key)) { return; }
        if (key.With is { } with)
        {
            // SHIFT or CONTROL goes down first, as a typist's would and MAME's natural keyboard does.
            keyboard.SetTyped(key: null, with);
            _shifting = (key.Key, with);
            _remaining = ShiftCycles;
            return;
        }

        keyboard.SetTyped(key.Key, with: null);
        Hold(key.Key);
    }

    // Starts holding a key down for its step.
    private void Hold(AdamKey key)
    {
        _holding = true;
        _remaining = Step(key);
    }

    // A key's step: RETURN's is four times the others', as in MAME's natural keyboard.
    private static int Step(AdamKey key) => key == AdamKey.Return ? ReturnCycles : HoldCycles;

    /// <summary>
    ///  Gets the key for a character, and whether SHIFT goes with it.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <returns>The key and SHIFT, or null for a character the keyboard has none for.</returns>
    public static (AdamKey Key, bool Shift)? Key(int code) => code switch
    {
        >= 'a' and <= 'z' => (Letter(code - 'a'), false),
        >= 'A' and <= 'Z' => (Letter(code - 'A'), true),
        '1' => (AdamKey.D1, false),
        '!' => (AdamKey.D1, true),
        '2' => (AdamKey.D2, false),
        '@' => (AdamKey.D2, true),
        '3' => (AdamKey.D3, false),
        '#' => (AdamKey.D3, true),
        '4' => (AdamKey.D4, false),
        '$' => (AdamKey.D4, true),
        '5' => (AdamKey.D5, false),
        '%' => (AdamKey.D5, true),
        '6' => (AdamKey.D6, false),
        '_' => (AdamKey.D6, true),
        '7' => (AdamKey.D7, false),
        '&' => (AdamKey.D7, true),
        '8' => (AdamKey.D8, false),
        '*' => (AdamKey.D8, true),
        '9' => (AdamKey.D9, false),
        '(' => (AdamKey.D9, true),
        '0' => (AdamKey.D0, false),
        ')' => (AdamKey.D0, true),
        '-' => (AdamKey.Minus, false),
        '`' => (AdamKey.Minus, true),
        '+' => (AdamKey.Plus, false),
        '=' => (AdamKey.Plus, true),
        '^' => (AdamKey.Caret, false),
        '~' => (AdamKey.Caret, true),
        ';' => (AdamKey.Semicolon, false),
        ':' => (AdamKey.Semicolon, true),
        '\'' => (AdamKey.Quote, false),
        '"' => (AdamKey.Quote, true),
        ',' => (AdamKey.Comma, false),
        '<' => (AdamKey.Comma, true),
        '.' => (AdamKey.Period, false),
        '>' => (AdamKey.Period, true),
        '/' => (AdamKey.Slash, false),
        '?' => (AdamKey.Slash, true),
        '[' => (AdamKey.OpenBracket, false),
        '{' => (AdamKey.OpenBracket, true),
        ']' => (AdamKey.CloseBracket, false),
        '}' => (AdamKey.CloseBracket, true),
        '\\' => (AdamKey.Backslash, false),
        '|' => (AdamKey.Backslash, true),
        ' ' => (AdamKey.Space, false),
        '\t' => (AdamKey.Tab, false),
        '\r' or '\n' => (AdamKey.Return, false),
        '\b' => (AdamKey.Backspace, false),
        0x1B => (AdamKey.Escape, false),
        >= KeyCodes and < KeyCodes + (AdamKeyboard.Rows * 8) when Enum.IsDefined((AdamKey)(code - KeyCodes)) =>
            ((AdamKey)(code - KeyCodes), false),
        _ => null
    };

    // The letters in alphabetical order.
    private static AdamKey Letter(int index) => index switch
    {
        0 => AdamKey.A,
        1 => AdamKey.B,
        2 => AdamKey.C,
        3 => AdamKey.D,
        4 => AdamKey.E,
        5 => AdamKey.F,
        6 => AdamKey.G,
        7 => AdamKey.H,
        8 => AdamKey.I,
        9 => AdamKey.J,
        10 => AdamKey.K,
        11 => AdamKey.L,
        12 => AdamKey.M,
        13 => AdamKey.N,
        14 => AdamKey.O,
        15 => AdamKey.P,
        16 => AdamKey.Q,
        17 => AdamKey.R,
        18 => AdamKey.S,
        19 => AdamKey.T,
        20 => AdamKey.U,
        21 => AdamKey.V,
        22 => AdamKey.W,
        23 => AdamKey.X,
        24 => AdamKey.Y,
        _ => AdamKey.Z
    };
}
