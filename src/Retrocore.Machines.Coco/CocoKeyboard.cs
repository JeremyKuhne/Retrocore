// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  The keyboard: a matrix of seven rows, read on PIA 0's port A, and eight columns, strobed by its port B.
/// </summary>
/// <remarks>
///  <para>
///   A <see cref="CocoKey"/>'s value is its place in the Color Computer's matrix. The Dragon has the same keys in the
///   same columns, with the two rows of digits first, on PA0 and PA1, and the four of letters after them (<i>Inside the
///   Dragon</i>, page 202).
///  </para>
///  <para>
///   By <c>CONTAB</c> in <c>ColorBasic.asm</c> and <c>DragonBasic.asm</c>, BASIC reads the up arrow as ^, and SHIFT with
///   the up, down and right arrows and CLEAR as _, [, ] and \, so those characters are typed with them,
///   but for [, ] and \ on the Dragon 200-E, which has other characters there.
///  </para>
///  <para>
///   The Dragon 200-E's BASIC, by <c>CONTAB</c> and <c>ACCENTED</c> in <c>DragonBasic.asm</c>, gives some of the
///   Dragon's keys other characters: the one at <c>;</c> is ñ, the one at <c>@</c> is <c>;</c> and <c>+</c>, and
///   <c>@</c> is SHIFT with CLEAR. The apostrophe is an accent for the vowel after it, and an apostrophe itself when
///   typed twice. SHIFT types a capital, whether or not the keyboard is set to capitals.
///  </para>
/// </remarks>
public sealed class CocoKeyboard
{
    // A typed key is held 40 ms and released for 40 ms before the next.
    private const int HoldCycles = 40 * CocoTiming.CyclesPerMillisecond;
    private const int ReleaseCycles = 40 * CocoTiming.CyclesPerMillisecond;

    // Color BASIC tokenizes and stores a line after ENTER without scanning the keyboard, and the keyboard keeps no
    // buffer, so a key pressed meanwhile is lost; typing waits longer after ENTER, as a person would.
    private const int ReleaseAfterEnterCycles = 400 * CocoTiming.CyclesPerMillisecond;

    /// <summary>
    ///  The characters beyond ASCII that the Dragon 200-E's keyboard types.
    /// </summary>
    public const string SpanishLetters = "ñÑçüáéíóú¡¿";

    // The Dragon 200-E's BASIC keeps a pressed accent in a byte that the cursor's next blink also uses when the cursor
    // has moved, so an accent pressed soon after a character can be lost. Waiting for a blink, one about every 410 ms,
    // avoids it.
    private const int BeforeAccentCycles = 450 * CocoTiming.CyclesPerMillisecond;

    private readonly byte[] _rows = new byte[7];
    // On the Dragon 200-E, whether BASIC has the keyboard in capitals; null on the others.
    private readonly Func<bool>? _spanishCapitals;
    // What is left to type. Without a key it is a pause before an accent, whose Shift says that a vowel follows.
    private readonly Queue<(CocoKey? Key, bool Shift)> _typed = new();
    private (CocoKey Key, bool Shift)? _current;
    private int _remaining;

    // How far the first six rows are moved around, 0 or 2.
    private readonly int _rowOffset;

    /// <summary>
    ///  Creates a keyboard with no key down.
    /// </summary>
    /// <param name="digitRowsFirst">Whether the digits' rows come before the letters', as on a Dragon.</param>
    /// <param name="spanishCapitals">
    ///  For the Dragon 200-E's keys, gets whether its BASIC has the keyboard in capitals; null for the others' keys.
    /// </param>
    public CocoKeyboard(bool digitRowsFirst = false, Func<bool>? spanishCapitals = null)
    {
        _rowOffset = digitRowsFirst ? 2 : 0;
        _spanishCapitals = spanishCapitals;
    }

    /// <summary>
    ///  Gets a counter that changes whenever a key goes up or down, so the bus knows to rescan the matrix.
    /// </summary>
    internal int Version { get; private set; }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="pressed">Whether it is down.</param>
    public void Set(CocoKey key, bool pressed)
    {
        int row = Row(key);
        byte bit = (byte)(1 << ((int)key & 7));
        byte old = _rows[row];
        _rows[row] = pressed ? (byte)(old | bit) : (byte)(old & ~bit);
        if (_rows[row] != old) { Version++; }
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is pressed.</returns>
    public bool IsPressed(CocoKey key) => (_rows[Row(key)] & (1 << ((int)key & 7))) != 0;

    /// <summary>
    ///  Gets whether any key is down.
    /// </summary>
    public bool AnyPressed => _rows.AsSpan().ContainsAnyExcept((byte)0);

    /// <summary>
    ///  Queues a typed character: ASCII, with 13 ENTER, 8 left, 9 right, 10 down, 11 up, 12 or 31 CLEAR, 1 or 27
    ///  BREAK, and 18 what changes between capitals and lowercase, SHIFT with 0. Letters of either case type unshifted,
    ///  so they read as Color BASIC's uppercase.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   On the Dragon 200-E a capital types shifted, 18 is SHIFT with ENTER, and Latin-1 codes type its Spanish
    ///   letters: ñ, Ñ, ç, ü, ¡, ¿, and the accented vowels. Only ñ has a capital. While the keyboard is in capitals an
    ///   accented vowel types without its accent, since BASIC then loses every key after an accent.
    ///  </para>
    /// </remarks>
    /// <param name="code">The character.</param>
    /// <returns>Whether the keyboard has a key for it.</returns>
    public bool Type(byte code)
    {
        if (_spanishCapitals is not null) { return TypeSpanish(code); }
        if (Map(code) is not { } key) { return false; }
        _typed.Enqueue(key);
        return true;
    }

    /// <summary>
    ///  Gets whether typed characters are still being pressed.
    /// </summary>
    public bool IsTyping => _current is not null || _typed.Count != 0;

    /// <summary>
    ///  Releases every key and forgets typed ones.
    /// </summary>
    public void Clear()
    {
        _rows.AsSpan().Clear();
        _typed.Clear();
        _current = null;
        _remaining = 0;
        Version++;
    }

    /// <summary>
    ///  Reads the matrix both ways: the rows that see a pressed key in a column driven low, and the columns that see
    ///  a pressed key in a row driven low.
    /// </summary>
    /// <param name="columnsOut">Port B's output, low on strobed columns.</param>
    /// <param name="rowsOut">Port A's output, low on rows a program drives, as a reverse scan does.</param>
    /// <param name="rowsIn">Receives port A's bits 0-6, low on rows that see a pressed key.</param>
    /// <param name="columnsIn">Receives port B's levels, low on columns that see a pressed key.</param>
    internal void Scan(byte columnsOut, byte rowsOut, out byte rowsIn, out byte columnsIn)
    {
        int rows = 0x7F;
        int columns = 0xFF;
        for (int row = 0; row < _rows.Length; row++)
        {
            byte pressed = _rows[row];
            if ((pressed & ~columnsOut) != 0) { rows &= ~(1 << row); }
            if ((rowsOut & (1 << row)) == 0) { columns &= ~pressed; }
        }

        rowsIn = (byte)rows;
        columnsIn = (byte)columns;
    }

    /// <summary>
    ///  Advances typing by one slow CPU cycle.
    /// </summary>
    internal void Tick()
    {
        if (_remaining > 0)
        {
            _remaining--;
            return;
        }

        if (_current is { } held)
        {
            Set(held.Key, pressed: false);
            if (held.Shift) { Set(CocoKey.Shift, pressed: false); }
            _current = null;
            _remaining = held.Key == CocoKey.Enter ? ReleaseAfterEnterCycles : ReleaseCycles;
            return;
        }

        if (_typed.TryDequeue(out (CocoKey? Key, bool Shift) next))
        {
            if (next.Key is not { } key)
            {
                if (next.Shift && _spanishCapitals?.Invoke() == true)
                {
                    // Not the accent, only its vowel.
                    _typed.Dequeue();
                    return;
                }

                _remaining = BeforeAccentCycles;
                return;
            }

            if (next.Shift) { Set(CocoKey.Shift, pressed: true); }
            Set(key, pressed: true);
            _current = (key, next.Shift);
            _remaining = HoldCycles;
        }
    }

    // The row a key is on. The last, with ENTER and SHIFT, is where it is on every keyboard.
    private int Row(CocoKey key)
    {
        int row = (int)key >> 3;
        return row < 6 ? (row + _rowOffset) % 6 : row;
    }

    private bool TypeSpanish(byte code)
    {
        // The accent key, then the vowel it goes on, or itself again.
        int accented = "áéíóú'".IndexOf((char)code, StringComparison.Ordinal);
        if (accented >= 0)
        {
            _typed.Enqueue((null, code != '\''));
            _typed.Enqueue((CocoKey.D7, true));
        }

        if (MapSpanish(accented >= 0 ? (byte)"aeiou'"[accented] : code) is not { } key) { return false; }
        _typed.Enqueue(key);
        return true;
    }

    // The keys that BASIC 1.4 reads as other characters than the Dragon's, by its table.
    private static (CocoKey Key, bool Shift)? MapSpanish(byte code) => (char)code switch
    {
        >= 'A' and <= 'Z' => ((CocoKey)(code - 'A' + (int)CocoKey.A), true),
        'ñ' => (CocoKey.Semicolon, false),
        'Ñ' => (CocoKey.Semicolon, true),
        ';' => (CocoKey.At, false),
        '+' => (CocoKey.At, true),
        '@' => (CocoKey.Clear, true),
        '[' or ']' or '\\' => null,
        '¡' => (CocoKey.Down, true),
        '¿' => (CocoKey.Right, true),
        'ç' => (CocoKey.D0, true),
        'ü' => (CocoKey.Break, true),
        (char)18 => (CocoKey.Enter, true),
        _ => Map(code)
    };

    private static (CocoKey Key, bool Shift)? Map(byte code) => code switch
    {
        >= (byte)'A' and <= (byte)'Z' => ((CocoKey)(code - 'A' + (int)CocoKey.A), false),
        >= (byte)'a' and <= (byte)'z' => ((CocoKey)(code - 'a' + (int)CocoKey.A), false),
        >= (byte)'0' and <= (byte)'9' => ((CocoKey)(code - '0' + (int)CocoKey.D0), false),
        (byte)'@' => (CocoKey.At, false),
        (byte)' ' => (CocoKey.Space, false),
        (byte)':' => (CocoKey.Colon, false),
        (byte)';' => (CocoKey.Semicolon, false),
        (byte)',' => (CocoKey.Comma, false),
        (byte)'-' => (CocoKey.Minus, false),
        (byte)'.' => (CocoKey.Period, false),
        (byte)'/' => (CocoKey.Slash, false),
        (byte)'!' => (CocoKey.D1, true),
        (byte)'"' => (CocoKey.D2, true),
        (byte)'#' => (CocoKey.D3, true),
        (byte)'$' => (CocoKey.D4, true),
        (byte)'%' => (CocoKey.D5, true),
        (byte)'&' => (CocoKey.D6, true),
        (byte)'\'' => (CocoKey.D7, true),
        (byte)'(' => (CocoKey.D8, true),
        (byte)')' => (CocoKey.D9, true),
        (byte)'*' => (CocoKey.Colon, true),
        (byte)'+' => (CocoKey.Semicolon, true),
        (byte)'<' => (CocoKey.Comma, true),
        (byte)'=' => (CocoKey.Minus, true),
        (byte)'>' => (CocoKey.Period, true),
        (byte)'?' => (CocoKey.Slash, true),
        (byte)'^' => (CocoKey.Up, false),
        (byte)'_' => (CocoKey.Up, true),
        (byte)'[' => (CocoKey.Down, true),
        (byte)']' => (CocoKey.Right, true),
        (byte)'\\' => (CocoKey.Clear, true),
        13 => (CocoKey.Enter, false),
        8 => (CocoKey.Left, false),
        9 => (CocoKey.Right, false),
        10 => (CocoKey.Down, false),
        11 => (CocoKey.Up, false),
        12 or 31 => (CocoKey.Clear, false),
        1 or 27 => (CocoKey.Break, false),
        18 => (CocoKey.D0, true),
        _ => null
    };
}
