// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  The 64's BASIC's addresses, taken from the VIC-20's BASIC source, until the debugger takes them from the 64's own,
///  C3a's <c>C64/Basic.asm</c> (phase C4d).
/// </summary>
/// <remarks>
///  <para>
///   The 64's BASIC, 901226-01 at <c>$A000-$BFFF</c>, is the VIC-20's <c>$C000-$DFFF</c> moved down <c>$2000</c>: of
///   its 8,192 bytes, all but 34 are the VIC-20's byte, or that byte less <c>$20</c> where it is the high byte of an
///   address in BASIC. The 34 are the cold- and warm-start vectors, USR's entry in the function table, the addresses
///   of and calls to the routines BASIC has in the kernal's chip, which are elsewhere on the 64, the comma's print
///   zone (10 columns rather than 11), a byte after the error messages, a spare byte, and the jump on into the
///   kernal's chip at the end. The page zero, page two and page three the two BASICs use are the same but for USR's
///   jump, at <c>$00-$02</c> on the VIC-20 and <c>$0310</c> on the 64, whose <c>$00</c> and <c>$01</c> are the 6510's
///   port. So a name for <c>$03-$03FF</c> keeps its address, a name in <c>$C000-$DFFF</c> moves down <c>$2000</c>,
///   and a name at <c>$00-$02</c> or in BASIC's part of the VIC-20's kernal chip, which the 64 has elsewhere, is left
///   out.
///  </para>
///  <para>
///   <see cref="Matches"/> checks each name the BASIC thread runs on against the machine's ROM, so a different BASIC
///   gets no BASIC thread rather than a wrong one.
///  </para>
/// </remarks>
internal static class C64BasicSymbols
{
    /// <summary>
    ///  The distance the 64's BASIC is below the VIC-20's.
    /// </summary>
    internal const int Offset = 0x2000;

    // Past the VIC-20's USR jump in page zero, which the 64 has at $0310 instead.
    private const int UsrJumpEnd = 3;

    // The VIC-20's BASIC chip, which the 64's BASIC is, moved.
    private const int Vic20Start = 0xC000;
    private const int Vic20End = 0xE000;

    // The names the BASIC thread runs on, in code: where BASIC fetches, starts and ends statements, its command loop,
    // where it reports errors, and the table of their messages.
    private static readonly string[] s_checked =
        ["NEWSTT", "GONE", "MAIN", "ERROR", "RUN", "CONT", "STOP", "END", "ENDCON", "ERRTAB"];

    /// <summary>
    ///  Moves the VIC-20's BASIC's names to the 64's.
    /// </summary>
    /// <param name="vic20">The VIC-20's BASIC's symbols, with their historical names.</param>
    /// <returns>The 64's: <c>$03-$03FF</c> as they are, BASIC's chip moved down <see cref="Offset"/>.</returns>
    internal static Dictionary<string, long> FromVic20(IReadOnlyDictionary<string, long> vic20)
    {
        Dictionary<string, long> symbols = [];
        foreach ((string name, long value) in vic20)
        {
            if (value is >= UsrJumpEnd and < 0x0400)
            {
                symbols[name] = value;
            }
            else if (value is >= Vic20Start and < Vic20End)
            {
                symbols[name] = value - Offset;
            }
        }

        return symbols;
    }

    /// <summary>
    ///  Gets whether the machine's BASIC is the VIC-20's moved, at each name the BASIC thread runs on: the eight bytes
    ///  there are the VIC-20's, or less <c>$20</c> where they are the high byte of an address in BASIC.
    /// </summary>
    /// <param name="vic20">The VIC-20's BASIC's bytes, from <c>$C000</c>.</param>
    /// <param name="symbols">The 64's names, as <see cref="FromVic20"/> gives them.</param>
    /// <param name="peek">Reads the 64's BASIC ROM.</param>
    /// <returns>True when every name's bytes match.</returns>
    internal static bool Matches(
        ReadOnlySpan<byte> vic20,
        IReadOnlyDictionary<string, long> symbols,
        Func<ushort, byte> peek)
    {
        foreach (string name in s_checked)
        {
            if (!symbols.TryGetValue(name, out long address) || address is < 0xA000 or > 0xBFF8) { return false; }
            for (int offset = 0; offset < 8; offset++)
            {
                byte expected = vic20[(int)(address + Offset - Vic20Start) + offset];
                byte actual = peek((ushort)(address + offset));
                if (actual != expected && (byte)(expected - 0x20) != actual) { return false; }
            }
        }

        return true;
    }
}
