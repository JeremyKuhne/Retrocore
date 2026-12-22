// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  Types characters on the TI-99/4A's keyboard: each is pressed, with SHIFT or FCTN where it needs one, held long
///  enough for the console's key scan to see it, and let go before the next.
/// </summary>
/// <remarks>
///  <para>
///   The keys are the User's Reference Guide's (I-4 to I-5): a key alone types its lower-case character, a letter's
///   small capital; with SHIFT, its upper-case one, a letter's capital, or the symbol printed at the top of its face
///   (<c>@ # $ % &amp; ( ) +</c> on 2, 3, 4, 5, 7, 9, 0 and =, and <c>: &lt; &gt;</c> on ;, comma and period, as the
///   keyboard's wiring matrix also labels them). FCTN with F, G, R and T types <c>{ } [ ]</c> (Editor/Assembler
///   manual §1.3).
///  </para>
///  <para>
///   The other symbols, on the fronts of the keys with FCTN and on 1, 6, 8 and / with SHIFT, are not legible in the
///   documents; their keys are those the console's own key scan gives the characters for. A lower-case letter types a
///   capital while Alpha Lock is down, as the guide says (I-4).
///  </para>
///  <para>
///   A program that is busy does not scan the keyboard, as TI BASIC doesn't while it takes in a line. So a key goes
///   down only after the program has read all the key columns with no typed key down, and its time starts once the
///   program reads its column; the console's scan stops at a key it finds. Reading some columns is not a scan: TI
///   BASIC looks for the CLEAR key alone while it is busy. A program that never reads them all gets the key
///   <see cref="PartialScanClocks"/> after it reads the key's column.
///  </para>
/// </remarks>
public sealed class Ti99Typing
{
    /// <summary>
    ///  The processor clocks a typed key is held once the program has read its column, and then let go, once the
    ///  program has scanned the keyboard, before the next: about five frames.
    /// </summary>
    public const int HoldClocks = 250_000;

    /// <summary>
    ///  The processor clocks after which reading the next key's column alone counts as a scan: a second.
    /// </summary>
    public const int PartialScanClocks = 3_000_000;

    private const int AllColumns = (1 << Ti99Keyboard.KeyColumns) - 1;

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

    // Whether the time waits for the program to read the held key's column, or, with none held, to scan the keyboard;
    // and the clocks left before the next key's column alone is enough of a scan.
    private bool _awaitsScan;
    private long _partial;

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
    ///  Queues a character.
    /// </summary>
    /// <param name="code">The character's ASCII code, or 13 for ENTER.</param>
    /// <returns>Whether the keyboard has a key for it; a character it lacks is left out.</returns>
    public bool Type(int code)
    {
        if (Chord(code) is not { } chord) { return false; }
        if (Pending == 0) { AwaitScan(); }
        _keys.Enqueue(chord);
        return true;
    }

    /// <summary>
    ///  Runs processor clocks: presses the next character once the last has been let go long enough, and lets go of
    ///  the one held when its time is up. Neither time runs until the program has seen the last change.
    /// </summary>
    /// <param name="clocks">The clocks, not negative.</param>
    public void Advance(long clocks)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(clocks);
        if (_held is { } held)
        {
            if (_awaitsScan)
            {
                if ((_keyboard.LinesRead & Column(held.Key)) == 0) { return; }
                _awaitsScan = false;
            }

            _remaining -= clocks;
            if (_remaining > 0) { return; }
            Press(held, down: false);
            _held = null;
            _remaining = HoldClocks;
            AwaitScan();
            return;
        }

        if (!_keys.TryPeek(out (Ti99Key Key, Ti99Key? Modifier) next))
        {
            _remaining = Math.Max(0, _remaining - clocks);
            return;
        }

        if (_awaitsScan)
        {
            int read = _keyboard.LinesRead;
            if ((read & AllColumns) != AllColumns)
            {
                if ((read & Column(next.Key)) == 0) { return; }
                _partial -= clocks;
                if (_partial > 0) { return; }
            }

            _awaitsScan = false;
        }

        _remaining -= clocks;
        if (_remaining > 0) { return; }
        _keys.Dequeue();
        Press(next, down: true);
        _held = next;
        _remaining = HoldClocks;
        AwaitScan();
    }

    /// <summary>
    ///  Lets go of a typed key and forgets those queued.
    /// </summary>
    public void Clear()
    {
        if (_held is { } held) { Press(held, down: false); }
        _held = null;
        _keys.Clear();
        _remaining = 0;
        _awaitsScan = false;
    }

    /// <summary>
    ///  Gets the key, and SHIFT or FCTN if it needs one, for a character.
    /// </summary>
    /// <param name="code">The character's ASCII code, or 13 for ENTER.</param>
    /// <returns>The key and its modifier, or null for a character the keyboard doesn't have.</returns>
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
        _ => null
    };

    private static Ti99Key Letter(int index) => s_letters[index];

    private static Ti99Key Digit(int digit) => s_digits[digit];

    private static int Column(Ti99Key key) => 1 << Ti99Keyboard.LineOf(key);

    private void AwaitScan()
    {
        _awaitsScan = true;
        _partial = PartialScanClocks;
        _keyboard.ForgetReads();
    }

    private void Press((Ti99Key Key, Ti99Key? Modifier) chord, bool down)
    {
        _keyboard.SetKey(chord.Key, down);
        if (chord.Modifier is { } modifier) { _keyboard.SetKey(modifier, down); }
    }
}
