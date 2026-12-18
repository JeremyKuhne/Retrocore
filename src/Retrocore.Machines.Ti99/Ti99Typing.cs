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
///   The other symbols, on the fronts of the keys with FCTN or on 1, 6, 8 and / with SHIFT, are not legible in the
///   documents, so they are left out (<see cref="Type"/> refuses them). While Alpha Lock is down, which locks the
///   letters into upper case, <see cref="Type"/> refuses lower-case letters too.
///  </para>
/// </remarks>
public sealed class Ti99Typing
{
    /// <summary>
    ///  The processor clocks a typed key is held, and then let go before the next: about five frames.
    /// </summary>
    public const int HoldClocks = 250_000;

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
    /// <returns>Whether the keyboard has a key for it, as Alpha Lock stands now; one it lacks is left out.</returns>
    public bool Type(int code)
    {
        if (Chord(code) is not { } chord || (code is >= 'a' and <= 'z' && _keyboard.AlphaLock)) { return false; }
        _keys.Enqueue(chord);
        return true;
    }

    /// <summary>
    ///  Runs processor clocks: presses the next character once the last has been let go long enough, and lets go of
    ///  the one held when its time is up.
    /// </summary>
    /// <param name="clocks">The clocks, not negative.</param>
    public void Advance(long clocks)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(clocks);
        if (_held is null && _keys.Count == 0)
        {
            _remaining = Math.Max(0, _remaining - clocks);
            return;
        }

        _remaining -= clocks;
        if (_remaining > 0) { return; }
        if (_held is { } held)
        {
            Press(held, down: false);
            _held = null;
            _remaining += HoldClocks;
            return;
        }

        if (_keys.TryDequeue(out (Ti99Key Key, Ti99Key? Modifier) next))
        {
            Press(next, down: true);
            _held = next;
            _remaining += HoldClocks;
        }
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
    }

    /// <summary>
    ///  Gets the key, and SHIFT or FCTN if it needs one, for a character.
    /// </summary>
    /// <param name="code">The character's ASCII code, or 13 for ENTER.</param>
    /// <returns>The key and its modifier, or null for a character there is no documented key for.</returns>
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
        _ => null
    };

    private static Ti99Key Letter(int index) => s_letters[index];

    private static Ti99Key Digit(int digit) => s_digits[digit];

    private void Press((Ti99Key Key, Ti99Key? Modifier) chord, bool down)
    {
        _keyboard.SetKey(chord.Key, down);
        if (chord.Modifier is { } modifier) { _keyboard.SetKey(modifier, down); }
    }
}
