// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Frozen;
using System.Globalization;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The byte codes that Mesa programs are compiled to, as the Alto's Mesa microcode runs them: their names, their
///  operands and where the next one is.
/// </summary>
/// <remarks>
///  <para>
///   The names and codes are the table of Xerox's <i>Mesa 6.0 Bytecodes</i>, with the three that its Alto microcode
///   adds for the extended memory's long pointers, <c>RBL</c>, <c>WBL</c> and <c>BLTL</c>. Which codes are aligned, and
///   what their jumps count from, is the memo <i>Mesa 4.0 Microcode Update</i> (May 31, 1978), where the Alto differs
///   from the <i>Mesa Processor Principles of Operation</i>. The memo calls <c>LADRB</c> and <c>GADRB</c> aligned, but
///   the microcode takes their operand from the next byte, whichever word it is in, and programs count on that.
///   Its <c>JIB</c> has neither a code in the table nor a routine in ROM1. <c>LINKB</c> and <c>CATCH</c> are aligned by
///   what ROM1 does with them.
///  </para>
///  <para>
///   Bytes are numbered in the order they run: byte 2w is word w's right half and byte 2w + 1 its left half.
///  </para>
/// </remarks>
public static class MesaByteCodes
{
    // The table, 16 codes a row from 0; a dash is a code without a meaning.
    private static readonly string[] s_names = """
        NOOP ME MRE MXW MXD NOTIFY BCAST REQUEUE LL0 LL1 LL2 LL3 LL4 LL5 LL6 LL7
        LLB LLDB SL0 SL1 SL2 SL3 SL4 SL5 SL6 SL7 SLB PL0 PL1 PL2 PL3 LG0
        LG1 LG2 LG3 LG4 LG5 LG6 LG7 LGB LGDB SG0 SG1 SG2 SG3 SGB LI0 LI1
        LI2 LI3 LI4 LI5 LI6 LIN1 LINI LIB LIW LINB LADRB GADRB - - - -
        R0 R1 R2 R3 R4 RB W0 W1 W2 WB RF WF RDB RD0 WDB WD0
        RSTR WSTR RXLP WXLP RILP RIGP WILP RIL0 WS0 WSB WSF WSDB RFC RFS WFS RBL
        WBL - - - - - - - - - - - - - - -
        - - SLDB SGDB PUSH POP EXCH LINKB DUP NILCK - BNDCK - - - -
        J2 J3 J4 J5 J6 J7 J8 J9 JB JW JEQ2 JEQ3 JEQ4 JEQ5 JEQ6 JEQ7
        JEQ8 JEQ9 JEQB JNE2 JNE3 JNE4 JNE5 JNE6 JNE7 JNE8 JNE9 JNEB JLB JGEB JGB JLEB
        JULB JUGEB JUGB JULEB JZEQB JZNEB - JIW ADD SUB MUL DBL DIV LDIV NEG INC
        AND OR XOR SHIFT DADD DSUB DCOMP DUCOMP ADD01 - - - - - - -
        EFC0 EFC1 EFC2 EFC3 EFC4 EFC5 EFC6 EFC7 EFC8 EFC9 EFC10 EFC11 EFC12 EFC13 EFC14 EFC15
        EFCB LFC1 LFC2 LFC3 LFC4 LFC5 LFC6 LFC7 LFC8 - - - - - - -
        - LFCB SFC RET LLKB PORTO PORTI KFCB DESCB DESCBS BLT BLTL BLTC - ALLOC FREE
        IWDC DWDC STOP CATCH MISC BITBLT STARTIO JRAM DST LST LSTF - WR RR BRK STKUF
        """.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries);

    // Those with a byte after them, wherever they are in their word.
    private static readonly FrozenSet<string> s_byte = FrozenSet.Create(
        "LLB", "SLB", "LGB", "SGB", "LIB", "LINB", "RB", "WB", "RXLP", "WXLP", "RILP", "RIGP", "WILP", "EFCB", "LFCB",
        "KFCB", "MISC", "LADRB", "GADRB", "RBL", "WBL");

    // Those with a byte after them in the same word, whose next code is in the next word.
    private static readonly FrozenSet<string> s_aligned = FrozenSet.Create(
        "LLDB", "SLDB", "LGDB", "SGDB", "RDB", "WDB", "WSB", "WSDB", "RSTR", "WSTR", "JB", "JEQB",
        "JNEB", "JLB", "JGEB", "JGB", "JLEB", "JULB", "JUGEB", "JUGB", "JULEB", "JZEQB", "JZNEB", "LINKB", "LLKB",
        "DESCB", "DESCBS", "CATCH", "DST", "LST", "LSTF", "WR", "RR");

    // Those with a word after the one they are in, its left half the first operand.
    private static readonly FrozenSet<string> s_word = FrozenSet.Create("LIW", "JW", "JIW", "RF", "WF", "WSF", "RFC");

    // Those without an operand that are the last of their word.
    private static readonly FrozenSet<string> s_last = FrozenSet.Create("RFS", "WFS", "BITBLT");

    /// <summary>
    ///  Gets a code's name, or <see langword="null"/> for a code without a meaning.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <returns>The name in Xerox's table, such as <c>LL0</c>.</returns>
    public static string? Name(byte code) => s_names[code] is not "-" and var name ? name : null;

    /// <summary>
    ///  Decodes the byte code at a place in a code segment.
    /// </summary>
    /// <param name="read">Reads a word of the code segment by its number.</param>
    /// <param name="start">The code's byte, counted from the segment's start.</param>
    /// <returns>The code, with its operands.</returns>
    public static MesaInstruction Decode(Func<int, ushort> read, int start)
    {
        ArgumentNullException.ThrowIfNull(read);
        ArgumentOutOfRangeException.ThrowIfNegative(start);
        byte code = ByteAt(start);
        string? name = Name(code);
        if (name is null)
        {
            return new(start, start + 1, $"? {ToOctal(code)}", Target: null);
        }

        int nextWord = (start & ~1) + 2;
        if (s_word.Contains(name))
        {
            ushort word = read(nextWord >> 1);
            int last = nextWord + 1;
            return name switch
            {
                "JW" => Jump(last + (short)word, last + 1),
                "LIW" or "JIW" => new(start, last + 1, $"{name} {ToOctal(word)}", Target: null),
                _ => new(start, last + 1, $"{name} {ToOctal(word >> 8)} {ToOctal(word & 0xFF)}", Target: null)
            };
        }

        if (s_byte.Contains(name))
        {
            return new(start, start + 2, $"{name} {ToOctal(ByteAt(start + 1))}", Target: null);
        }

        if (s_aligned.Contains(name))
        {
            byte operand = ByteAt(nextWord - 1);
            return name[0] == 'J'
                ? Jump(nextWord - 1 + (sbyte)operand, nextWord)
                : new(start, nextWord, $"{name} {ToOctal(operand)}", Target: null);
        }

        // J2 to J9, JEQ2 to JEQ9 and JNE2 to JNE9.
        return name[0] == 'J' && char.IsAsciiDigit(name[^1])
            ? Jump(start + (name[^1] - '0'), start + 1)
            : new(start, s_last.Contains(name) ? nextWord : start + 1, name, Target: null);

        MesaInstruction Jump(int target, int next) => new(start, next, $"{name} {ToOctal(target)}", target);

        byte ByteAt(int place)
        {
            ushort word = read(place >> 1);
            return (place & 1) == 0 ? (byte)word : (byte)(word >> 8);
        }
    }

    // As Xerox's documents write octal, with a B after more than one digit.
    private static string ToOctal(int value) => value is >= 0 and < 8
        ? value.ToString(CultureInfo.InvariantCulture)
        : value < 0 ? $"-{ToOctal(-value)}" : $"{Convert.ToString(value, 8)}B";
}
