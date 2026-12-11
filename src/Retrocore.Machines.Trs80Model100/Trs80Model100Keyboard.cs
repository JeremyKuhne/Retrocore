// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  The Model 100's keyboard: a matrix of nine columns of eight rows, and the keys typed into it.
/// </summary>
/// <remarks>
///  <para>
///   The ROM's RST 7.5 handler scans the keyboard every third interrupt, about every 11.7 ms (its counter at
///   <c>$FF8F</c>), takes a key seen on two scans in a row, and forgets the last key once no key has been down for two
///   scans (<c>$FF90</c>). A typed key is held 50 ms and released for 50 ms before the next, so each is seen at least
///   four times either way, and a doubled letter reads as two. A key's SHIFT, CTRL, GRPH, CODE or NUM goes down 20 ms
///   before it and up with it, since the ROM reads the modifiers' column apart from the others, and a key pressed
///   between the two reads with its modifier would be taken without it. Held keys do not repeat in BASIC. MAME's
///   <c>trsm100</c> needs keys held longer, about 100 ms, as its driver's notes say its keyboard is slow.
///  </para>
/// </remarks>
public sealed partial class Trs80Model100Keyboard
{
    private const int Columns = 9;

    private readonly byte[] _columns = new byte[Columns];
    private readonly Queue<(Trs80Model100Key Key, Trs80Model100Modifiers Modifiers)> _typed = new();
    private readonly int _holdCycles;
    private readonly int _releaseCycles;
    private readonly int _leadCycles;
    private (Trs80Model100Key Key, Trs80Model100Modifiers Modifiers)? _current;
    private int _remaining;

    // The modifiers GRPH, CODE and NUM typed as prefixes, held with the next key typed.
    private Trs80Model100Modifiers _prefix;

    // Whether the key itself is down yet; its modifier goes down first.
    private bool _keyDown;

    /// <summary>
    ///  Builds a keyboard with no keys down.
    /// </summary>
    /// <param name="clockHertz">The CPU clock, which times typed keys.</param>
    internal Trs80Model100Keyboard(int clockHertz = Trs80Model100Timing.ClockHertz)
    {
        _holdCycles = 50 * (clockHertz / 1000);
        _releaseCycles = 50 * (clockHertz / 1000);
        _leadCycles = 20 * (clockHertz / 1000);
    }

    /// <summary>
    ///  Gets whether keys typed with <see cref="Type"/> are still being pressed.
    /// </summary>
    public bool IsTyping => _current is not null || _typed.Count != 0;

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="pressed">Whether it is down.</param>
    public void Set(Trs80Model100Key key, bool pressed)
    {
        int column = (int)key >> 3;
        byte bit = (byte)(1 << ((int)key & 7));
        _columns[column] = pressed ? (byte)(_columns[column] | bit) : (byte)(_columns[column] & ~bit);
    }

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it is pressed.</returns>
    public bool IsPressed(Trs80Model100Key key) => (_columns[(int)key >> 3] & (1 << ((int)key & 7))) != 0;

    /// <summary>
    ///  Types a character: presses its key, with SHIFT or CTRL if it needs one and any GRPH, CODE or NUM typed before it,
    ///  holds it, and lets it go.
    /// </summary>
    /// <param name="code">
    ///  The ASCII code: letters, digits and punctuation as the keycaps have them, carriage return for ENTER, backspace
    ///  for DEL, tab, escape, space, and the other control codes from 1 to 26 as CTRL and a letter; and for the Model
    ///  100's own keys, 28 to 31 for the arrows, right, left, up and down (the codes the ROM gives them), 128 to 135
    ///  for F1 to F8, 136 LABEL, 137 PRINT, 138 PASTE, 139 PAUSE (the PAUSE/BREAK key) and 140 BREAK (it with SHIFT);
    ///  and 141 GRPH, 142 CODE and 143 NUM, which press nothing themselves but are held with the next key typed, with its
    ///  SHIFT if it has one, so 141 then <c>p</c> types GRPH+P; a code that is no key, or a reset, forgets them.
    /// </param>
    /// <returns>Whether the keyboard can type it.</returns>
    public bool Type(byte code)
    {
        Trs80Model100Modifiers prefix = code switch
        {
            GraphCode => Trs80Model100Modifiers.Graph,
            CodeCode => Trs80Model100Modifiers.Code,
            NumCode => Trs80Model100Modifiers.Num,
            _ => Trs80Model100Modifiers.None
        };

        if (prefix != Trs80Model100Modifiers.None)
        {
            _prefix |= prefix;
            return true;
        }

        if (Map(code) is not { } key)
        {
            _prefix = Trs80Model100Modifiers.None;
            return false;
        }

        _typed.Enqueue((key.Key, key.Modifiers | _prefix));
        _prefix = Trs80Model100Modifiers.None;
        return true;
    }

    /// <summary>
    ///  Forgets a GRPH, CODE or NUM typed for the next key, as the machine's reset does.
    /// </summary>
    internal void ForgetPrefix() => _prefix = Trs80Model100Modifiers.None;

    private const byte GraphCode = 141;
    private const byte CodeCode = 142;
    private const byte NumCode = 143;

    private void SetModifiers(Trs80Model100Modifiers modifiers, bool pressed)
    {
        if ((modifiers & Trs80Model100Modifiers.Shift) != 0) { Set(Trs80Model100Key.Shift, pressed); }
        if ((modifiers & Trs80Model100Modifiers.Control) != 0) { Set(Trs80Model100Key.Control, pressed); }
        if ((modifiers & Trs80Model100Modifiers.Graph) != 0) { Set(Trs80Model100Key.Graph, pressed); }
        if ((modifiers & Trs80Model100Modifiers.Code) != 0) { Set(Trs80Model100Key.Code, pressed); }
        if ((modifiers & Trs80Model100Modifiers.Num) != 0) { Set(Trs80Model100Key.Num, pressed); }
    }

    /// <summary>
    ///  Reads the rows, as a read of ports $E0-$EF does: a bit is low when a key in its row is down in a column
    ///  strobed low.
    /// </summary>
    /// <param name="strobe">The columns' strobes: port A in bits 0-7 and port B bit 0 in bit 8.</param>
    /// <returns>The rows.</returns>
    internal byte Read(int strobe)
    {
        int rows = 0;
        for (int column = 0; column < Columns; column++)
        {
            if ((strobe & (1 << column)) == 0) { rows |= _columns[column]; }
        }

        return (byte)~rows;
    }

    /// <summary>
    ///  Advances typing one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        if (_remaining > 0 && --_remaining > 0) { return; }
        if (_current is { } held && !_keyDown)
        {
            Set(held.Key, pressed: true);
            _keyDown = true;
            _remaining = _holdCycles;
            return;
        }

        if (_current is { } released)
        {
            Set(released.Key, pressed: false);
            SetModifiers(released.Modifiers, pressed: false);
            _current = null;
            _keyDown = false;
            _remaining = _releaseCycles;
            return;
        }

        if (!_typed.TryDequeue(out (Trs80Model100Key Key, Trs80Model100Modifiers Modifiers) next)) { return; }
        _current = next;
        if (next.Modifiers != Trs80Model100Modifiers.None)
        {
            // The modifiers go down first, as a typist presses them: the ROM reads the modifiers' column apart from the
            // others, so a key and its SHIFT pressed together can be taken as the key alone.
            SetModifiers(next.Modifiers, pressed: true);
            _remaining = _leadCycles;
            return;
        }

        Set(next.Key, pressed: true);
        _keyDown = true;
        _remaining = _holdCycles;
    }

    private static (Trs80Model100Key Key, Trs80Model100Modifiers Modifiers)? Map(byte code)
    {
        const Trs80Model100Modifiers Shift = Trs80Model100Modifiers.Shift;
        const Trs80Model100Modifiers None = Trs80Model100Modifiers.None;
        return (char)code switch
        {
            >= 'a' and <= 'z' => (Letter(code - 'a'), None),
            >= 'A' and <= 'Z' => (Letter(code - 'A'), Shift),
            >= '1' and <= '8' => ((Trs80Model100Key)(code - '1' + (int)Trs80Model100Key.D1), None),
            '9' => (Trs80Model100Key.D9, None),
            '0' => (Trs80Model100Key.D0, None),
            '!' => (Trs80Model100Key.D1, Shift),
            '@' => (Trs80Model100Key.D2, Shift),
            '#' => (Trs80Model100Key.D3, Shift),
            '$' => (Trs80Model100Key.D4, Shift),
            '%' => (Trs80Model100Key.D5, Shift),
            '^' => (Trs80Model100Key.D6, Shift),
            '&' => (Trs80Model100Key.D7, Shift),
            '*' => (Trs80Model100Key.D8, Shift),
            '(' => (Trs80Model100Key.D9, Shift),
            ')' => (Trs80Model100Key.D0, Shift),
            '-' => (Trs80Model100Key.Minus, None),
            '_' => (Trs80Model100Key.Minus, Shift),
            '=' => (Trs80Model100Key.Equals, None),
            '+' => (Trs80Model100Key.Equals, Shift),
            '[' => (Trs80Model100Key.Brackets, None),
            ']' => (Trs80Model100Key.Brackets, Shift),
            ';' => (Trs80Model100Key.Semicolon, None),
            ':' => (Trs80Model100Key.Semicolon, Shift),
            '\'' => (Trs80Model100Key.Quote, None),
            '"' => (Trs80Model100Key.Quote, Shift),
            ',' => (Trs80Model100Key.Comma, None),
            '<' => (Trs80Model100Key.Comma, Shift),
            '.' => (Trs80Model100Key.Period, None),
            '>' => (Trs80Model100Key.Period, Shift),
            '/' => (Trs80Model100Key.Slash, None),
            '?' => (Trs80Model100Key.Slash, Shift),
            ' ' => (Trs80Model100Key.Space, None),
            '\r' => (Trs80Model100Key.Enter, None),
            '\b' => (Trs80Model100Key.Delete, None),
            '\t' => (Trs80Model100Key.Tab, None),
            '\u001B' => (Trs80Model100Key.Escape, None),
            '\u001C' => (Trs80Model100Key.Right, None),
            '\u001D' => (Trs80Model100Key.Left, None),
            '\u001E' => (Trs80Model100Key.Up, None),
            '\u001F' => (Trs80Model100Key.Down, None),
            >= '\u0080' and <= '\u0087' => ((Trs80Model100Key)(code - 0x80 + (int)Trs80Model100Key.F1), None),
            '\u0088' => (Trs80Model100Key.Label, None),
            '\u0089' => (Trs80Model100Key.Print, None),
            '\u008A' => (Trs80Model100Key.Paste, None),
            '\u008B' => (Trs80Model100Key.Break, None),
            '\u008C' => (Trs80Model100Key.Break, Shift),
            >= '\u0001' and <= '\u001A' => (Letter(code - 1), Trs80Model100Modifiers.Control),
            _ => null
        };
    }

    // The letters are spread over columns 0-3 of the matrix.
    private static Trs80Model100Key Letter(int index) => (char)('A' + index) switch
    {
        'A' => Trs80Model100Key.A, 'B' => Trs80Model100Key.B, 'C' => Trs80Model100Key.C, 'D' => Trs80Model100Key.D,
        'E' => Trs80Model100Key.E, 'F' => Trs80Model100Key.F, 'G' => Trs80Model100Key.G, 'H' => Trs80Model100Key.H,
        'I' => Trs80Model100Key.I, 'J' => Trs80Model100Key.J, 'K' => Trs80Model100Key.K, 'L' => Trs80Model100Key.L,
        'M' => Trs80Model100Key.M, 'N' => Trs80Model100Key.N, 'O' => Trs80Model100Key.O, 'P' => Trs80Model100Key.P,
        'Q' => Trs80Model100Key.Q, 'R' => Trs80Model100Key.R, 'S' => Trs80Model100Key.S, 'T' => Trs80Model100Key.T,
        'U' => Trs80Model100Key.U, 'V' => Trs80Model100Key.V, 'W' => Trs80Model100Key.W, 'X' => Trs80Model100Key.X,
        'Y' => Trs80Model100Key.Y, _ => Trs80Model100Key.Z
    };
}
