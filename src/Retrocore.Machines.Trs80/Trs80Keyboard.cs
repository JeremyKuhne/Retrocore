// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

/// <summary>
///  The keyboard: an 8x8 matrix read at <c>$3800</c>-<c>$3BFF</c>, where address bits 0-7 select rows and a
///  read returns the pressed keys of the selected rows ORed together.
/// </summary>
/// <remarks>
///  <para>
///   Typed characters queue as key presses held long enough for BASIC's scan and debounce, then released. The next goes
///   down once the program reads its row again, as neither BASIC reads the keyboard while it stores a line. Level II
///   took 130 ms for one with numbers and functions, and either takes longer as the program grows.
///  </para>
///  <para>
///   Letters are typed as the ROM's keyboard driver reads them (<see cref="Trs80TypedLetters"/>). Level II on the
///   Model I reads a letter alone as uppercase and with shift as lowercase. The Model III's and Model 4's Level II
///   ROM and their DOSes read shift and a letter as uppercase whatever the state of caps lock (shift lock), and the
///   letter alone as lowercase only while caps lock is off, so there an uppercase letter is its key with shift and a
///   lowercase letter its key alone, as MAME types them; with caps lock on, a lowercase letter comes out in
///   uppercase, as no key then gives lowercase. Level I reads shift and a letter as its control code, so there every
///   letter is its key alone.
///  </para>
///  <para>
///   Level II's exponent sign is code <c>$5B</c>, the up arrow's key, which the Model I shows as an arrow and the
///   Model III as [, so ^ and [ are both that key. TRSDOS 6 and LS-DOS on the Model 4 and 4P read that key as a
///   cursor code, and take ^ as CLEAR and ; (<i>TRS-80 Model 4 Disk System Owner's Manual</i>, the note on the
///   exponent operator). [, \, ] and _ are CLEAR with the comma, slash, period and ENTER, and {, |, } and ~ CLEAR and
///   SHIFT with the comma, slash, period and ;, found by typing them in its BASIC. Level I reads SHIFT and an arrow
///   as [, \, ] and ^, by <c>KEY_SPECIAL_CODES</c> in <c>Level1.asm</c>. Montezuma Micro's CP/M on the Model 4 has
///   them, and others, on CTRL and a key (<i>Montezuma Micro CP/M</i>, 1984, section 5).
///  </para>
/// </remarks>
public sealed partial class Trs80Keyboard
{
    // A typed key is held 40 ms and released for 60 ms before the next. Level II 1.3 rereads a new key after
    // 19 ms to debounce it, then takes about 50 ms before it scans again, so a shorter release hides the
    // release of a doubled letter.
    private readonly int _holdCycles;
    private readonly int _releaseCycles;
    private readonly Trs80TypedLetters _letters;
    // On the Model 4 and 4P, what reads the keys; null on the others.
    private readonly Func<Trs80TypedSymbols>? _symbols;

    private readonly byte[] _rows = new byte[8];
    // What is left to type: each key, whether SHIFT is down with it, and the CLEAR or CTRL that goes down before it.
    private readonly Queue<(Trs80Key Key, bool Shift, Trs80Key? Lead)> _typed = new();
    private (Trs80Key Key, bool Shift, Trs80Key? Lead)? _current;
    // Whether only the current key's CLEAR or CTRL is down yet.
    private bool _leading;
    private int _remaining;

    // The longest that keys wait for the program to read the next one's row, 10 seconds; the clocks they have waited,
    // from 0 again once it does; and the rows read since the gap after the last key ended, or all before the first key.
    private readonly int _longestWait;
    private int _waited;
    private byte _readRows = 0xFF;

    /// <summary>
    ///  Creates the keyboard.
    /// </summary>
    /// <param name="clockHertz">The rate <see cref="Tick"/> is called at: the Model I's Z80 clock by default.</param>
    /// <param name="letters">How a letter's key is pressed: Level II on the Model I's way by default.</param>
    /// <param name="symbols">
    ///  For the Model 4 and 4P, gets what reads the keys, and so how ^ and the like are typed; null for the others.
    /// </param>
    internal Trs80Keyboard(
        int clockHertz = Trs80Timing.ClockHertz,
        Trs80TypedLetters letters = Trs80TypedLetters.ShiftForLowercase,
        Func<Trs80TypedSymbols>? symbols = null)
    {
        _holdCycles = 40 * (clockHertz / 1000);
        _releaseCycles = 60 * (clockHertz / 1000);
        _longestWait = 10 * clockHertz;
        _letters = letters;
        _symbols = symbols;
    }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="pressed">Whether it is down.</param>
    public void Set(Trs80Key key, bool pressed)
    {
        int row = (int)key >> 3;
        byte bit = (byte)(1 << ((int)key & 7));
        _rows[row] = pressed ? (byte)(_rows[row] | bit) : (byte)(_rows[row] & ~bit);
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is pressed.</returns>
    public bool IsPressed(Trs80Key key) => (_rows[(int)key >> 3] & (1 << ((int)key & 7))) != 0;

    /// <summary>
    ///  Queues a typed character: ASCII, with 13 Enter, 8 left, 9 right, 10 down, 11 up, 31 Clear and 1 Break. A
    ///  letter's case decides whether shift is pressed, as the keyboard was created to type it, and ^ is the key or
    ///  keys that give the exponent sign.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <returns>Whether the keyboard has a key for it.</returns>
    public bool Type(byte code)
    {
        (Trs80Key Key, bool Shift, Trs80Key? Lead)? symbol = _symbols?.Invoke() switch
        {
            Trs80TypedSymbols.Trsdos6 => MapTrsdos6(code),
            Trs80TypedSymbols.Cpm => MapCpm(code),
            _ => null
        };

        if (symbol is { } chord)
        {
            _typed.Enqueue(chord);
            return true;
        }

        if (Map(code, _letters) is not { } key) { return false; }
        _typed.Enqueue((key.Key, key.Shift, null));
        return true;
    }

    /// <summary>
    ///  Gets whether typed characters are still being pressed.
    /// </summary>
    public bool IsTyping => _current is not null || _typed.Count != 0;

    /// <summary>
    ///  Reads the rows the address selects, for the program: a typed key waits for it.
    /// </summary>
    /// <param name="address">The address, whose low byte selects rows.</param>
    /// <returns>The pressed keys of those rows.</returns>
    internal byte Read(ushort address)
    {
        _readRows |= (byte)address;
        return Peek(address);
    }

    /// <summary>
    ///  Reads the rows the address selects without side effects, for the debugger.
    /// </summary>
    /// <param name="address">The address, whose low byte selects rows.</param>
    /// <returns>The pressed keys of those rows.</returns>
    internal byte Peek(ushort address)
    {
        int value = 0;
        for (int row = 0; row < _rows.Length; row++)
        {
            if ((address & (1 << row)) != 0) { value |= _rows[row]; }
        }

        return (byte)value;
    }

    /// <summary>
    ///  Advances typing by one T-state.
    /// </summary>
    internal void Tick()
    {
        // Every clock, and nearly always with nothing to type.
        if (_remaining == 0 && _current is null && _typed.Count == 0) { return; }
        TickTyping();
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickTyping()
    {
        if (_remaining > 0)
        {
            if (--_remaining > 0) { return; }

            // The reads so far may be the program's watching the last key come up before it goes to work.
            if (_current is null) { _readRows = 0; }
        }

        if (_current is { } held)
        {
            if (_leading)
            {
                _leading = false;
                Press(held.Key, held.Shift);
                _remaining = _holdCycles;
                return;
            }

            Set(held.Key, pressed: false);
            if (held.Shift) { Set(Trs80Key.Shift, pressed: false); }
            if (held.Lead is { } lead) { Set(lead, pressed: false); }
            _current = null;
            _remaining = _releaseCycles;
            return;
        }

        if (!_typed.TryPeek(out (Trs80Key Key, bool Shift, Trs80Key? Lead) next)) { return; }

        // The key's own row, not its lead's: a program may look at CTRL's only once it has found a key.
        if ((_readRows & (1 << ((int)next.Key >> 3))) != 0)
        {
            _waited = 0;
        }
        else if (_waited < _longestWait)
        {
            _waited++;
            return;
        }

        _typed.Dequeue();
        _current = next;
        if (next.Lead is { } first)
        {
            // TRSDOS 6 must scan CLEAR down before the key, or it reads the key alone. SHIFT waits for the key, as CLEAR
            // and SHIFT alone clear the screen.
            Set(first, pressed: true);
            _leading = true;
        }
        else
        {
            Press(next.Key, next.Shift);
        }

        _remaining = _holdCycles;
    }

    private void Press(Trs80Key key, bool shift)
    {
        Set(key, pressed: true);
        if (shift) { Set(Trs80Key.Shift, pressed: true); }
    }

    // What TRSDOS 6 and LS-DOS read as characters that have no key of their own.
    private static (Trs80Key Key, bool Shift, Trs80Key? Lead)? MapTrsdos6(byte code) => (char)code switch
    {
        '[' => (Trs80Key.Comma, false, Trs80Key.Clear),
        '\\' => (Trs80Key.Slash, false, Trs80Key.Clear),
        ']' => (Trs80Key.Period, false, Trs80Key.Clear),
        '^' => (Trs80Key.Semicolon, false, Trs80Key.Clear),
        '_' => (Trs80Key.Enter, false, Trs80Key.Clear),
        '{' => (Trs80Key.Comma, true, Trs80Key.Clear),
        '|' => (Trs80Key.Slash, true, Trs80Key.Clear),
        '}' => (Trs80Key.Period, true, Trs80Key.Clear),
        '~' => (Trs80Key.Semicolon, true, Trs80Key.Clear),
        _ => null
    };

    // Montezuma Micro CP/M's default keys for them, which its KEYDEF and CONFIG leave alone.
    private static (Trs80Key Key, bool Shift, Trs80Key? Lead)? MapCpm(byte code) => (char)code switch
    {
        '[' => (Trs80Key.D8, false, Trs80Key.Control),
        '\\' => (Trs80Key.Slash, false, Trs80Key.Control),
        ']' => (Trs80Key.D9, false, Trs80Key.Control),
        '^' => (Trs80Key.D5, false, Trs80Key.Control),
        '_' => (Trs80Key.Minus, false, Trs80Key.Control),
        '`' => (Trs80Key.D7, false, Trs80Key.Control),
        '{' => (Trs80Key.Comma, false, Trs80Key.Control),
        '|' => (Trs80Key.D1, false, Trs80Key.Control),
        '}' => (Trs80Key.Period, false, Trs80Key.Control),
        '~' => (Trs80Key.D3, false, Trs80Key.Control),
        _ => null
    };

    // Shifted digits and punctuation follow the Model I keycaps, which the Model III's keep.
    private static (Trs80Key Key, bool Shift)? Map(byte code, Trs80TypedLetters letters) => (char)code switch
    {
        >= 'A' and <= 'Z' => ((Trs80Key)(code - 'A' + (int)Trs80Key.A), letters == Trs80TypedLetters.ShiftForUppercase),
        >= 'a' and <= 'z' => ((Trs80Key)(code - 'a' + (int)Trs80Key.A), letters == Trs80TypedLetters.ShiftForLowercase),
        '@' => (Trs80Key.At, false),
        '`' when letters != Trs80TypedLetters.Unshifted => (Trs80Key.At, true),
        '^' or '[' when letters != Trs80TypedLetters.Unshifted => (Trs80Key.Up, false),
        '[' => (Trs80Key.Up, true),
        '\\' when letters == Trs80TypedLetters.Unshifted => (Trs80Key.Down, true),
        ']' when letters == Trs80TypedLetters.Unshifted => (Trs80Key.Left, true),
        '^' => (Trs80Key.Right, true),
        >= '0' and <= '9' => ((Trs80Key)(code - '0' + (int)Trs80Key.D0), false),
        >= '!' and <= ')' and not '"' => ((Trs80Key)(code - '!' + (int)Trs80Key.D1), true),
        '"' => (Trs80Key.D2, true),
        ':' => (Trs80Key.Colon, false),
        '*' => (Trs80Key.Colon, true),
        ';' => (Trs80Key.Semicolon, false),
        '+' => (Trs80Key.Semicolon, true),
        ',' => (Trs80Key.Comma, false),
        '<' => (Trs80Key.Comma, true),
        '-' => (Trs80Key.Minus, false),
        '=' => (Trs80Key.Minus, true),
        '.' => (Trs80Key.Period, false),
        '>' => (Trs80Key.Period, true),
        '/' => (Trs80Key.Slash, false),
        '?' => (Trs80Key.Slash, true),
        '\r' => (Trs80Key.Enter, false),
        ' ' => (Trs80Key.Space, false),
        '\b' => (Trs80Key.Left, false),
        '\t' => (Trs80Key.Right, false),
        '\n' => (Trs80Key.Down, false),
        '\v' => (Trs80Key.Up, false),
        '\u001F' => (Trs80Key.Clear, false),
        '\u0001' => (Trs80Key.Break, false),
        _ => null
    };
}
