// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  Types characters on the TI-99/4A's keyboard: each is pressed, with SHIFT, FCTN or CTRL where it needs one, held long
///  enough for the console's key scan to see it, and let go before the next.
/// </summary>
/// <remarks>
///  <para>
///   The keys are the User's Reference Guide's (I-4 to I-5): a key alone types its lower-case character, a letter's
///   small capital; with SHIFT, its upper-case one, a letter's capital, or the symbol printed at the top of its face;
///   with FCTN, the symbol on its front. A lower-case letter types a capital while Alpha Lock is down, as the guide
///   says (I-4).
///  </para>
///  <para>
///   The codes are those the console's key scan gives for its Pascal keyboard (System Software Comprehensive
///   Specification, §4.2.2 and table 4-2), which has a code for each key: ASCII, control codes included, and
///   <c>&gt;81</c> to <c>&gt;8F</c> for the FCTN keys that edit, such as <see cref="ClearKey"/>, and <c>&gt;B0</c> to
///   <c>&gt;C6</c> for the rest. TI BASIC and most programs read the BASIC keyboard (§4.2.3), where the FCTN keys that
///   edit give <c>&gt;01</c> to <c>&gt;0F</c> and the control codes are <c>&gt;80</c> to <c>&gt;9F</c>. ENTER and CTRL
///   with M have one code, 13, which types ENTER.
///  </para>
///  <para>
///   A program that is busy does not scan the keyboard, as TI BASIC doesn't while it takes in a line, so a key goes
///   down, and is let go, only once the program has read one of the columns 1 to 5 since the last change
///   (<see cref="Ti99Keyboard.LinesRead"/>). Column 0, with FCTN, CTRL, SHIFT, ENTER, the space bar and =, says
///   nothing: the console ROM looks at it for FCTN on each interrupt, for the QUIT key, and while TI BASIC is busy, for
///   the CLEAR key, whose own column, 3, it reads only with FCTN down; so while a character typed with FCTN is held,
///   column 3 says nothing either. Its scan starts at column 5. A program that reads column 0 alone gets no typed
///   keys, and one that reads only column 3 besides keeps an FCTN character held.
///  </para>
///  <para>
///   CLEAR and QUIT are for just such a busy program: they go down without waiting, and are let go once the program has
///   read a column 1 to 5, column 3 included, or for QUIT, column 0.
///  </para>
///  <para>
///   The TI-99/4's keys are the GPL Programmer's Guide's figures D.1 and D.1.A: letters are capitals, and SHIFT gives the
///   symbols, those on the letters' keys too, and the keys that edit, which have the same codes here as the 99/4A's.
///   So <c>[</c>, <c>]</c>, <c>\</c>, the characters after <c>_</c> but for the letters, and the control codes but for
///   ENTER's are on no key. SHIFT with C is CLEAR and with Q is QUIT, in columns 3 and 0 as on the 99/4A.
///   Its columns end at 4, so a read of line 5, a joystick, isn't a scan. Its console ROM's scan starts at column 0 (<c>&gt;0378</c>), so SHIFT goes down before the key it changes, or a
///   scan under way would see that key alone.
///  </para>
/// </remarks>
public sealed class Ti99Typing
{
    /// <summary>
    ///  The processor clocks a typed key is held once the program has scanned the keyboard, and then let go once it has
    ///  scanned again, before the next: about five frames.
    /// </summary>
    public const int HoldClocks = 250_000;

    /// <summary>
    ///  The processor clocks the TI-99/4's SHIFT is down before the key it changes: more than a scan of the keyboard.
    /// </summary>
    public const int ShiftClocks = 15_000;

    /// <summary>
    ///  The code of CLEAR, FCTN with 4, which stops a TI BASIC program.
    /// </summary>
    public const int ClearKey = 0x82;

    /// <summary>
    ///  The code of QUIT, FCTN with =, which the console's interrupt routine takes for a reset.
    /// </summary>
    public const int QuitKey = 0x85;

    /// <summary>
    ///  The largest code a key gives, FCTN with Y.
    /// </summary>
    public const int MaximumCode = 0xC6;

    // The lines whose reading is a scan: the key columns but column 0. The 99/4 has five, and its line 5 is a joystick.
    private const int ScanLines = ((1 << Ti99Keyboard.KeyColumns) - 1) & ~1;
    private const int OriginalScanLines = ScanLines >> 1 & ~1;

    // The column of 4, which with FCTN is the CLEAR key, and of the 99/4's C.
    private const int ClearLine = 1 << 3;

    // The column of =, which with FCTN is the QUIT key, and of the 99/4's Q.
    private const int QuitLine = 1 << 0;

    private static readonly Ti99Key[] s_letters =
    [
        Ti99Key.A, Ti99Key.B, Ti99Key.C, Ti99Key.D, Ti99Key.E, Ti99Key.F, Ti99Key.G, Ti99Key.H, Ti99Key.I, Ti99Key.J,
        Ti99Key.K, Ti99Key.L, Ti99Key.M, Ti99Key.N, Ti99Key.O, Ti99Key.P, Ti99Key.Q, Ti99Key.R, Ti99Key.S, Ti99Key.T,
        Ti99Key.U, Ti99Key.V, Ti99Key.W, Ti99Key.X, Ti99Key.Y, Ti99Key.Z
    ];

    private static readonly Ti99Key[] s_digits =
    [
        Ti99Key.D0, Ti99Key.D1, Ti99Key.D2, Ti99Key.D3, Ti99Key.D4, Ti99Key.D5, Ti99Key.D6, Ti99Key.D7, Ti99Key.D8,
        Ti99Key.D9
    ];

    private readonly Ti99Keyboard _keyboard;
    private readonly Queue<(Ti99Key Key, Ti99Key? Modifier)> _keys = new();
    private (Ti99Key Key, Ti99Key? Modifier)? _held;
    private long _remaining;

    // The 99/4's SHIFT, down before the next key.
    private bool _shifts;

    // Whether the time waits for the program to scan the keyboard.
    private bool _awaitsScan;

    /// <summary>
    ///  Creates the typing for a keyboard.
    /// </summary>
    /// <param name="keyboard">The keyboard.</param>
    public Ti99Typing(Ti99Keyboard keyboard)
    {
        ArgumentNullException.ThrowIfNull(keyboard);
        _keyboard = keyboard;
    }

    /// <summary>
    ///  Gets the characters typed that have not yet been let go, the one held among them.
    /// </summary>
    public int Pending => _keys.Count + (_held is null ? 0 : 1);

    /// <summary>
    ///  Queues a key. CLEAR and QUIT, which stop a program that may not be scanning the keyboard, drop those queued and
    ///  go down at once.
    /// </summary>
    /// <param name="code">The key's code: ASCII, 13 for ENTER, or one from 128 up for an FCTN or CTRL key.</param>
    /// <returns>Whether the keyboard has a key for it; one it lacks is left out.</returns>
    public bool Type(int code)
    {
        if (KeyFor(code) is not { } chord) { return false; }
        if (code is ClearKey or QuitKey) { Clear(); }
        else if (Pending == 0) { AwaitScan(); }
        _keys.Enqueue(chord);
        return true;
    }

    /// <summary>
    ///  Runs processor clocks: presses the next character once the last has been let go long enough, and lets go of
    ///  the one held when its time is up. Neither time runs until the program has seen the last change, but for CLEAR
    ///  and QUIT, which go down at once.
    /// </summary>
    /// <param name="clocks">The clocks, not negative.</param>
    public void Advance(long clocks)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(clocks);
        if (Pending == 0)
        {
            _remaining = Math.Max(0, _remaining - clocks);
            return;
        }

        if (_awaitsScan)
        {
            // The modifier of CLEAR and QUIT, which the console looks for as it runs a program.
            Ti99Key modifier = _keyboard.IsOriginal ? Ti99Key.Shift : Ti99Key.Function;
            int scan = _keyboard.IsOriginal ? OriginalScanLines : ScanLines;
            if (_held is { } key && key.Modifier == modifier)
            {
                if (key == KeyFor(QuitKey)) { scan |= QuitLine; }
                else if (key != KeyFor(ClearKey)) { scan &= ~ClearLine; }
            }

            if ((_keyboard.LinesRead & scan) == 0) { return; }
            _awaitsScan = false;
        }

        _remaining -= clocks;
        if (_remaining > 0) { return; }
        if (_held is { } held)
        {
            Press(held, down: false);
            _held = null;
        }
        else if (!_shifts && _keyboard.IsOriginal && _keys.Peek().Modifier is { } shift)
        {
            _keyboard.SetKey(shift, down: true);
            _shifts = true;
            _remaining = ShiftClocks;
            return;
        }
        else
        {
            _shifts = false;
            _held = _keys.Dequeue();
            Press(_held.Value, down: true);
        }

        _remaining = HoldClocks;
        AwaitScan();
    }

    /// <summary>
    ///  Lets go of a typed key and forgets those queued.
    /// </summary>
    public void Clear()
    {
        if (_held is { } held) { Press(held, down: false); }
        else if (_shifts) { _keyboard.SetKey(Ti99Key.Shift, down: false); }
        _held = null;
        _shifts = false;
        _keys.Clear();
        _remaining = 0;
        _awaitsScan = false;
    }

    /// <summary>
    ///  Gets the 99/4A's key, and SHIFT, FCTN or CTRL if it needs one, for a code.
    /// </summary>
    /// <param name="code">The key's code: ASCII, 13 for ENTER, or one from 128 up for an FCTN or CTRL key.</param>
    /// <returns>The key and its modifier, or null for a code no key gives.</returns>
    public static (Ti99Key Key, Ti99Key? Modifier)? Chord(int code) => code switch
    {
        >= 'a' and <= 'z' => (Letter(code - 'a'), null),
        >= 'A' and <= 'Z' => (Letter(code - 'A'), Ti99Key.Shift),
        >= '0' and <= '9' => (Digit(code - '0'), null),
        ' ' => (Ti99Key.Space, null),
        '\r' => (Ti99Key.Enter, null),
        '=' => (Ti99Key.Equals, null),
        '.' => (Ti99Key.Period, null),
        ',' => (Ti99Key.Comma, null),
        ';' => (Ti99Key.Semicolon, null),
        '/' => (Ti99Key.Slash, null),
        '@' => (Ti99Key.D2, Ti99Key.Shift),
        '#' => (Ti99Key.D3, Ti99Key.Shift),
        '$' => (Ti99Key.D4, Ti99Key.Shift),
        '%' => (Ti99Key.D5, Ti99Key.Shift),
        '&' => (Ti99Key.D7, Ti99Key.Shift),
        '(' => (Ti99Key.D9, Ti99Key.Shift),
        ')' => (Ti99Key.D0, Ti99Key.Shift),
        '+' => (Ti99Key.Equals, Ti99Key.Shift),
        ':' => (Ti99Key.Semicolon, Ti99Key.Shift),
        '<' => (Ti99Key.Comma, Ti99Key.Shift),
        '>' => (Ti99Key.Period, Ti99Key.Shift),
        '{' => (Ti99Key.F, Ti99Key.Function),
        '}' => (Ti99Key.G, Ti99Key.Function),
        '[' => (Ti99Key.R, Ti99Key.Function),
        ']' => (Ti99Key.T, Ti99Key.Function),
        '!' => (Ti99Key.D1, Ti99Key.Shift),
        '^' => (Ti99Key.D6, Ti99Key.Shift),
        '*' => (Ti99Key.D8, Ti99Key.Shift),
        '-' => (Ti99Key.Slash, Ti99Key.Shift),
        '|' => (Ti99Key.A, Ti99Key.Function),
        '`' => (Ti99Key.C, Ti99Key.Function),
        '?' => (Ti99Key.I, Ti99Key.Function),
        '\'' => (Ti99Key.O, Ti99Key.Function),
        '"' => (Ti99Key.P, Ti99Key.Function),
        '_' => (Ti99Key.U, Ti99Key.Function),
        '~' => (Ti99Key.W, Ti99Key.Function),
        '\\' => (Ti99Key.Z, Ti99Key.Function),
        0x7F => (Ti99Key.V, Ti99Key.Function),

        // The control codes, but for ENTER's.
        0x00 => (Ti99Key.Comma, Ti99Key.Control),
        >= 0x01 and <= 0x1A => (Letter(code - 0x01), Ti99Key.Control),
        0x1B => (Ti99Key.Period, Ti99Key.Control),
        0x1C => (Ti99Key.Semicolon, Ti99Key.Control),
        0x1D => (Ti99Key.Equals, Ti99Key.Control),
        0x1E => (Ti99Key.D8, Ti99Key.Control),
        0x1F => (Ti99Key.D9, Ti99Key.Control),

        // AID, CLEAR, DELETE, INSERT, QUIT, REDO, ERASE, the arrows left, right, down and up, PROCEED, BEGIN and BACK.
        0x81 => (Ti99Key.D7, Ti99Key.Function),
        ClearKey => (Ti99Key.D4, Ti99Key.Function),
        0x83 => (Ti99Key.D1, Ti99Key.Function),
        0x84 => (Ti99Key.D2, Ti99Key.Function),
        QuitKey => (Ti99Key.Equals, Ti99Key.Function),
        0x86 => (Ti99Key.D8, Ti99Key.Function),
        0x87 => (Ti99Key.D3, Ti99Key.Function),
        0x88 => (Ti99Key.S, Ti99Key.Function),
        0x89 => (Ti99Key.D, Ti99Key.Function),
        0x8A => (Ti99Key.X, Ti99Key.Function),
        0x8B => (Ti99Key.E, Ti99Key.Function),
        0x8C => (Ti99Key.D6, Ti99Key.Function),
        0x8E => (Ti99Key.D5, Ti99Key.Function),
        0x8F => (Ti99Key.D9, Ti99Key.Function),

        // The codes left to programs.
        >= 0xB0 and <= 0xB7 => (Digit(code - 0xB0), Ti99Key.Control),
        0xB8 => (Ti99Key.Comma, Ti99Key.Function),
        0xB9 => (Ti99Key.Period, Ti99Key.Function),
        0xBA => (Ti99Key.Slash, Ti99Key.Function),
        0xBB => (Ti99Key.Slash, Ti99Key.Control),
        0xBC => (Ti99Key.D0, Ti99Key.Function),
        0xBD => (Ti99Key.Semicolon, Ti99Key.Function),
        0xBE => (Ti99Key.B, Ti99Key.Function),
        0xBF => (Ti99Key.H, Ti99Key.Function),
        0xC0 => (Ti99Key.J, Ti99Key.Function),
        0xC1 => (Ti99Key.K, Ti99Key.Function),
        0xC2 => (Ti99Key.L, Ti99Key.Function),
        0xC3 => (Ti99Key.M, Ti99Key.Function),
        0xC4 => (Ti99Key.N, Ti99Key.Function),
        0xC5 => (Ti99Key.Q, Ti99Key.Function),
        MaximumCode => (Ti99Key.Y, Ti99Key.Function),
        _ => null
    };

    /// <summary>
    ///  Gets the TI-99/4's key, and SHIFT if it needs it, for a code.
    /// </summary>
    /// <param name="code">The key's code: ASCII, 13 for ENTER, or one from 129 to 143 for a key that edits.</param>
    /// <returns>The key and its modifier, or null for a code no key gives.</returns>
    public static (Ti99Key Key, Ti99Key? Modifier)? OriginalChord(int code)
    {
        Ti99Key? shifted = code switch
        {
            '!' => Ti99Key.D1,
            '@' => Ti99Key.D2,
            '#' => Ti99Key.D3,
            '$' => Ti99Key.D4,
            '%' => Ti99Key.D5,
            '\'' => Ti99Key.D6,
            '&' => Ti99Key.D7,
            '*' => Ti99Key.D8,
            '(' => Ti99Key.D9,
            ')' => Ti99Key.D0,
            '>' => Ti99Key.Y,
            '_' => Ti99Key.U,
            '-' => Ti99Key.I,
            '+' => Ti99Key.O,
            '"' => Ti99Key.P,
            '<' => Ti99Key.H,
            '^' => Ti99Key.J,
            '/' => Ti99Key.K,
            '=' => Ti99Key.L,
            '?' => Ti99Key.B,
            ':' => Ti99Key.N,
            ';' => Ti99Key.M,
            ',' => Ti99Key.Period,

            // AID, CLEAR, DELETE, INSERT, QUIT, REDO, ERASE, the arrows left, right, down and up, PROCEED, BEGIN and BACK.
            0x81 => Ti99Key.A,
            ClearKey => Ti99Key.C,
            0x83 => Ti99Key.F,
            0x84 => Ti99Key.G,
            QuitKey => Ti99Key.Q,
            0x86 => Ti99Key.R,
            0x87 => Ti99Key.T,
            0x88 => Ti99Key.S,
            0x89 => Ti99Key.D,
            0x8A => Ti99Key.X,
            0x8B => Ti99Key.E,
            0x8C => Ti99Key.V,
            0x8E => Ti99Key.W,
            0x8F => Ti99Key.Z,
            _ => null
        };

        if (shifted is { } key) { return (key, Ti99Key.Shift); }
        return code switch
        {
            >= 'a' and <= 'z' => (Letter(code - 'a'), null),
            >= 'A' and <= 'Z' => (Letter(code - 'A'), null),
            >= '0' and <= '9' => (Digit(code - '0'), null),
            ' ' => (Ti99Key.Space, null),
            '\r' => (Ti99Key.Enter, null),
            '.' => (Ti99Key.Period, null),
            _ => null
        };
    }

    private (Ti99Key Key, Ti99Key? Modifier)? KeyFor(int code) => _keyboard.IsOriginal ? OriginalChord(code) : Chord(code);

    private static Ti99Key Letter(int index) => s_letters[index];

    private static Ti99Key Digit(int digit) => s_digits[digit];

    private void AwaitScan()
    {
        _awaitsScan = true;
        _keyboard.ForgetReads();
    }

    private void Press((Ti99Key Key, Ti99Key? Modifier) chord, bool down)
    {
        _keyboard.SetKey(chord.Key, down);
        if (chord.Modifier is { } modifier) { _keyboard.SetKey(modifier, down); }
    }
}
