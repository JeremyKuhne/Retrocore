// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  The VIC-20's or the 64's keyboard: 64 keys in an 8 × 8 matrix, whose columns one port drives low one at a time
///  while another reads the rows, a pressed key pulling its row low. On the VIC-20, VIA 2's port B drives the columns
///  and port A reads the rows, and RESTORE is wired to VIA 1's CA1; on the 64, CIA 1's port A drives them and port B
///  reads them, and RESTORE pulls the NMI line.
/// </summary>
/// <remarks>
///  <para>
///   The kernal scans the matrix in its 60 Hz interrupt and keeps a ten-key buffer, so a typed key is held for three
///   jiffies and released for three before the next, and twice as long while a 128's Z80 runs.
///  </para>
/// </remarks>
public sealed class CommodoreKeyboard
{
    private readonly byte[] _columns = new byte[8];
    private readonly CommodoreKeyboardLayout _layout;
    private readonly Queue<(CommodoreKey Key, CommodoreKey? Modifier)> _typed = new();
    private readonly int _holdCycles;
    private readonly int _releaseCycles;
    private readonly int _releaseAfterReturnCycles;

    // The longest that keys wait for the program to take some of a full buffer, 10 seconds; and the cycles they have
    // waited, from 0 again once it does.
    private readonly int _longestWait;
    private int _waited;
    private (CommodoreKey Key, CommodoreKey? Modifier)? _current;
    private int _remaining;

    /// <summary>
    ///  Creates a keyboard with every key up.
    /// </summary>
    /// <param name="cpuHertz">The machine's clock, which times typed keys in jiffies.</param>
    /// <param name="layout">How the machine wires the keys into its matrix.</param>
    public CommodoreKeyboard(double cpuHertz, CommodoreKeyboardLayout layout = CommodoreKeyboardLayout.Vic20)
    {
        _layout = layout;
        int jiffy = (int)(cpuHertz / 60);
        _holdCycles = 3 * jiffy;
        _releaseCycles = 3 * jiffy;

        // BASIC stores a line after RETURN without reading the buffer; a long line can take longer than ten keys.
        _releaseAfterReturnCycles = 12 * jiffy;
        _longestWait = 600 * jiffy;
    }

    /// <summary>
    ///  Gets or sets whether RESTORE is down.
    /// </summary>
    public bool Restore { get; set; }

    /// <summary>
    ///  Gets whether typed characters are still being pressed.
    /// </summary>
    public bool IsTyping => _current is not null || _typed.Count != 0;

    /// <summary>
    ///  Gets a counter that changes whenever a key goes up or down, so the bus knows to read the matrix again.
    /// </summary>
    internal int Version { get; private set; }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="pressed">Whether it is down.</param>
    public void Set(CommodoreKey key, bool pressed)
    {
        int place = Place(key);
        int column = place >> 3;
        byte bit = (byte)(1 << (place & 7));
        byte old = _columns[column];
        _columns[column] = pressed ? (byte)(old | bit) : (byte)(old & ~bit);
        if (_columns[column] != old) { Version++; }
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is pressed.</returns>
    public bool IsPressed(CommodoreKey key)
    {
        int place = Place(key);
        return (_columns[place >> 3] & (1 << (place & 7))) != 0;
    }

    /// <summary>
    ///  Gets a key's place in the 64's matrix: CIA 1's port A bit, the column, times 8 plus its port B bit, the row,
    ///  the order of the 64 kernal's key tables at <c>$EB81</c>.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Its place.</returns>
    public static int C64Place(CommodoreKey key) => key switch
    {
        CommodoreKey.Delete => 0,
        CommodoreKey.Return => 1,
        CommodoreKey.CursorRight => 2,
        CommodoreKey.F7 => 3,
        CommodoreKey.F1 => 4,
        CommodoreKey.F3 => 5,
        CommodoreKey.F5 => 6,
        CommodoreKey.CursorDown => 7,
        CommodoreKey.Digit3 => 8,
        CommodoreKey.W => 9,
        CommodoreKey.A => 10,
        CommodoreKey.Digit4 => 11,
        CommodoreKey.Z => 12,
        CommodoreKey.S => 13,
        CommodoreKey.E => 14,
        CommodoreKey.LeftShift => 15,
        CommodoreKey.Digit5 => 16,
        CommodoreKey.R => 17,
        CommodoreKey.D => 18,
        CommodoreKey.Digit6 => 19,
        CommodoreKey.C => 20,
        CommodoreKey.F => 21,
        CommodoreKey.T => 22,
        CommodoreKey.X => 23,
        CommodoreKey.Digit7 => 24,
        CommodoreKey.Y => 25,
        CommodoreKey.G => 26,
        CommodoreKey.Digit8 => 27,
        CommodoreKey.B => 28,
        CommodoreKey.H => 29,
        CommodoreKey.U => 30,
        CommodoreKey.V => 31,
        CommodoreKey.Digit9 => 32,
        CommodoreKey.I => 33,
        CommodoreKey.J => 34,
        CommodoreKey.Digit0 => 35,
        CommodoreKey.M => 36,
        CommodoreKey.K => 37,
        CommodoreKey.O => 38,
        CommodoreKey.N => 39,
        CommodoreKey.Plus => 40,
        CommodoreKey.P => 41,
        CommodoreKey.L => 42,
        CommodoreKey.Minus => 43,
        CommodoreKey.Period => 44,
        CommodoreKey.Colon => 45,
        CommodoreKey.At => 46,
        CommodoreKey.Comma => 47,
        CommodoreKey.Pound => 48,
        CommodoreKey.Asterisk => 49,
        CommodoreKey.Semicolon => 50,
        CommodoreKey.Home => 51,
        CommodoreKey.RightShift => 52,
        CommodoreKey.Equals => 53,
        CommodoreKey.UpArrow => 54,
        CommodoreKey.Slash => 55,
        CommodoreKey.Digit1 => 56,
        CommodoreKey.LeftArrow => 57,
        CommodoreKey.Control => 58,
        CommodoreKey.Digit2 => 59,
        CommodoreKey.Space => 60,
        CommodoreKey.Commodore => 61,
        CommodoreKey.Q => 62,
        CommodoreKey.Stop => 63,
        _ => throw new ArgumentOutOfRangeException(nameof(key), key, "Not a key of the matrix.")
    };

    /// <summary>
    ///  Queues a typed character, in PETSCII, with SHIFT or CTRL where the keyboard needs it: letters of either case
    ///  type unshifted, as the capitals the VIC shows at power-on; 13 is RETURN, 20 or 8 DEL, 148 INST, 3 STOP, 19
    ///  HOME, 147 CLR, 17 and 145 cursor down and up, 29 and 157 right and left, 133-140 f1-f8, 18 RVS ON and 146 RVS
    ///  OFF, and the colour codes (144, 5, 28, 159, 156, 30, 31, 158) CTRL with 1-8. <c>\</c> types £.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <returns>Whether the keyboard has a key for it.</returns>
    public bool Type(byte code)
    {
        if (Map(code) is not { } key) { return false; }
        _typed.Enqueue(key);
        return true;
    }

    /// <summary>
    ///  Releases every key and forgets typed ones.
    /// </summary>
    public void Clear()
    {
        _columns.AsSpan().Clear();
        Version++;
        _typed.Clear();
        _current = null;
        _remaining = 0;
        _waited = 0;
        Restore = false;
    }

    /// <summary>
    ///  Reads the rows: each bit low whose row has a pressed key in a column driven low. The VIC-20 drives the columns
    ///  from VIA 2's port B and reads the rows on its port A; the 64 drives them from CIA 1's port A and reads them on
    ///  its port B.
    /// </summary>
    /// <param name="columns">The columns' levels, a low bit driving its column.</param>
    /// <returns>The rows' levels.</returns>
    internal byte ReadRows(byte columns)
    {
        int rows = 0;
        for (int column = 0; column < 8; column++)
        {
            if ((columns & (1 << column)) == 0) { rows |= _columns[column]; }
        }

        return (byte)~rows;
    }

    /// <summary>
    ///  Reads the columns the other way: each bit low whose column has a pressed key in a row driven low, as a
    ///  program that drives the rows and reads the columns sees.
    /// </summary>
    /// <param name="rows">The rows' levels, a low bit driving its row.</param>
    /// <returns>The columns' levels.</returns>
    internal byte ReadColumns(byte rows)
    {
        int columns = 0;
        for (int column = 0; column < 8; column++)
        {
            if ((_columns[column] & ~rows) != 0) { columns |= 1 << column; }
        }

        return (byte)~columns;
    }

    private int Place(CommodoreKey key) => _layout == CommodoreKeyboardLayout.C64 ? C64Place(key) : (int)key;

    /// <summary>
    ///  Advances typing by one bus cycle.
    /// </summary>
    /// <param name="slowly">Whether the next key pressed or released stays so for twice as long.</param>
    /// <param name="full">
    ///  Whether the kernal's buffer is full, so that it would drop the next character. Every key waits, function keys too
    ///  to keep their order, except STOP, which the kernal reads without the buffer.
    /// </param>
    internal void Tick(bool slowly = false, bool full = false)
    {
        if (_remaining > 0)
        {
            _remaining--;
            return;
        }

        if (_current is { } held)
        {
            Set(held.Key, pressed: false);
            SetModifier(held.Modifier, pressed: false);
            _current = null;
            _remaining = held.Key == CommodoreKey.Return ? _releaseAfterReturnCycles : _releaseCycles;
            if (slowly)
            {
                _remaining *= 2;
            }

            return;
        }

        if (_typed.TryPeek(out (CommodoreKey Key, CommodoreKey? Modifier) next))
        {
            if (!full)
            {
                _waited = 0;
            }
            else if (next.Key != CommodoreKey.Stop && _waited < _longestWait)
            {
                _waited++;
                return;
            }

            _typed.Dequeue();
            SetModifier(next.Modifier, pressed: true);
            Set(next.Key, pressed: true);
            _current = next;
            _remaining = slowly ? 2 * _holdCycles : _holdCycles;
        }
    }

    private void SetModifier(CommodoreKey? modifier, bool pressed)
    {
        if (modifier is { } key) { Set(key, pressed); }
    }

    private static (CommodoreKey Key, CommodoreKey? Modifier)? Map(byte code) => code switch
    {
        >= (byte)'A' and <= (byte)'Z' => (Letter((char)code), null),
        >= (byte)'a' and <= (byte)'z' => (Letter((char)(code - 0x20)), null),
        >= (byte)'0' and <= (byte)'9' => (Digit(code - '0'), null),
        >= (byte)'!' and <= (byte)')' => (Digit(code - '!' + 1), CommodoreKey.LeftShift),
        (byte)'*' => (CommodoreKey.Asterisk, null),
        (byte)'+' => (CommodoreKey.Plus, null),
        (byte)',' => (CommodoreKey.Comma, null),
        (byte)'-' => (CommodoreKey.Minus, null),
        (byte)'.' => (CommodoreKey.Period, null),
        (byte)'/' => (CommodoreKey.Slash, null),
        (byte)':' => (CommodoreKey.Colon, null),
        (byte)';' => (CommodoreKey.Semicolon, null),
        (byte)'<' => (CommodoreKey.Comma, CommodoreKey.LeftShift),
        (byte)'=' => (CommodoreKey.Equals, null),
        (byte)'>' => (CommodoreKey.Period, CommodoreKey.LeftShift),
        (byte)'?' => (CommodoreKey.Slash, CommodoreKey.LeftShift),
        (byte)'@' => (CommodoreKey.At, null),
        (byte)'[' => (CommodoreKey.Colon, CommodoreKey.LeftShift),
        (byte)'\\' => (CommodoreKey.Pound, null),
        (byte)']' => (CommodoreKey.Semicolon, CommodoreKey.LeftShift),
        (byte)'^' => (CommodoreKey.UpArrow, null),
        (byte)'_' => (CommodoreKey.LeftArrow, null),
        (byte)' ' => (CommodoreKey.Space, null),
        13 => (CommodoreKey.Return, null),
        8 or 20 => (CommodoreKey.Delete, null),
        148 => (CommodoreKey.Delete, CommodoreKey.LeftShift),
        3 => (CommodoreKey.Stop, null),
        19 => (CommodoreKey.Home, null),
        147 => (CommodoreKey.Home, CommodoreKey.LeftShift),
        17 => (CommodoreKey.CursorDown, null),
        145 => (CommodoreKey.CursorDown, CommodoreKey.LeftShift),
        29 => (CommodoreKey.CursorRight, null),
        157 => (CommodoreKey.CursorRight, CommodoreKey.LeftShift),
        133 => (CommodoreKey.F1, null),
        134 => (CommodoreKey.F3, null),
        135 => (CommodoreKey.F5, null),
        136 => (CommodoreKey.F7, null),
        137 => (CommodoreKey.F1, CommodoreKey.LeftShift),
        138 => (CommodoreKey.F3, CommodoreKey.LeftShift),
        139 => (CommodoreKey.F5, CommodoreKey.LeftShift),
        140 => (CommodoreKey.F7, CommodoreKey.LeftShift),
        18 => (CommodoreKey.Digit9, CommodoreKey.Control),
        146 => (CommodoreKey.Digit0, CommodoreKey.Control),
        144 => (CommodoreKey.Digit1, CommodoreKey.Control),
        5 => (CommodoreKey.Digit2, CommodoreKey.Control),
        28 => (CommodoreKey.Digit3, CommodoreKey.Control),
        159 => (CommodoreKey.Digit4, CommodoreKey.Control),
        156 => (CommodoreKey.Digit5, CommodoreKey.Control),
        30 => (CommodoreKey.Digit6, CommodoreKey.Control),
        31 => (CommodoreKey.Digit7, CommodoreKey.Control),
        158 => (CommodoreKey.Digit8, CommodoreKey.Control),
        _ => null
    };

    private static readonly CommodoreKey[] s_letters =
    [
        CommodoreKey.A, CommodoreKey.B, CommodoreKey.C, CommodoreKey.D, CommodoreKey.E, CommodoreKey.F, CommodoreKey.G,
        CommodoreKey.H, CommodoreKey.I, CommodoreKey.J, CommodoreKey.K, CommodoreKey.L, CommodoreKey.M, CommodoreKey.N,
        CommodoreKey.O, CommodoreKey.P, CommodoreKey.Q, CommodoreKey.R, CommodoreKey.S, CommodoreKey.T, CommodoreKey.U,
        CommodoreKey.V, CommodoreKey.W, CommodoreKey.X, CommodoreKey.Y, CommodoreKey.Z
    ];

    private static CommodoreKey Letter(char letter) => s_letters[letter - 'A'];

    private static CommodoreKey Digit(int digit) => digit switch
    {
        0 => CommodoreKey.Digit0, 1 => CommodoreKey.Digit1, 2 => CommodoreKey.Digit2, 3 => CommodoreKey.Digit3,
        4 => CommodoreKey.Digit4, 5 => CommodoreKey.Digit5, 6 => CommodoreKey.Digit6, 7 => CommodoreKey.Digit7,
        8 => CommodoreKey.Digit8, _ => CommodoreKey.Digit9
    };
}
