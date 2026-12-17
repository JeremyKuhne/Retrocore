// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The Alto's ALU: a 16-bit 74181, its function chosen by a PROM from the microinstruction's 4-bit ALUF field. BUS is
///  its A input and T its B input.
/// </summary>
/// <remarks>
///  <para>
///   The functions are section 2.1's table (<i>Alto Hardware Manual</i>, May 1979). The carry is the true carry out
///   of bit 0 in the arithmetic functions (so a subtraction carries when it does not borrow) and 0 in the logical
///   ones, which section 2.1 says force it to zero. Section 3.1's Nova arithmetic, built on it by the standard
///   microcode, takes it that way.
///  </para>
///  <para>
///   ALUF 16B and 17B are undefined in the manual. The ALU PROM (<see cref="BuildProm"/>) gives them the 74181's
///   logical A, BUS, as ALUF 0 has.
///  </para>
///  <para>
///   Section 2.1 marks ALUF 0 as loading T from the ALU's output and appendix A does not; for ALUF 0 the ALU's output
///   is BUS, so the two say the same. The PROM's TSELECT takes T from the bus for ALUF 0 and from the ALU for 16B and
///   17B, which for those three functions is the same value; this class follows section 2.1.
///  </para>
///  <para>
///   <b>The PROM.</b> The ALU board's U10 (drawing 218090, sheet <c>ALU09.sil</c>, <c>218090A_ALU.pdf</c> in the plans
///   repository), a 32 x 8 82S23. A0 to A3 are ALUF[3] to ALUF[0] (A0 the low bit) and A4 is SKIP. B0 is unused; B1
///   is TSELECT, 0 when T takes the ALU's output; B2 is ALUCI', the carry in complemented; B3 is ALUM', the 74181's
///   mode complemented (1 for arithmetic); B4 to B7 are ALUS0' to ALUS3', its function select complemented. Bn is the
///   image's bit n. The 74181 is read with active-high data: logical BUS is S = 1111, T 1010, OR 1110, AND 1011, XOR
///   0110 and BUS AND NOT T 0111; arithmetic BUS plus a carry is 0000, BUS - 1 + carry 1111, BUS + T + carry 1001 and
///   BUS - T - 1 + carry 0110. Only <c>BUS+SKIP</c>'s carry in depends on SKIP. The image built this way is the
///   <c>alu.a10</c> image kept with the Salto simulator's PROM dumps, byte for byte.
///  </para>
/// </remarks>
public static class AltoAlu
{
    /// <summary>
    ///  The functions after which <c>T&lt;-</c> takes the ALU's output rather than the bus, a bit per ALUF: 0, 2, 5,
    ///  6, 12B, 13B and 14B.
    /// </summary>
    private const int LoadsTFromAluMask = (1 << 0) | (1 << 2) | (1 << 5) | (1 << 6) | (1 << 10) | (1 << 11) | (1 << 12);

    /// <summary>
    ///  The ALU PROM's file in the Salto simulator's PROM folder (the plans repository's <c>alto-roms/Salto_roms</c>).
    /// </summary>
    public const string PromFile = "alu.a10";

    /// <summary>
    ///  Builds the ALU PROM, U10: for each ALUF and SKIP, the 74181's mode, function select and carry in, and
    ///  TSELECT.
    /// </summary>
    /// <returns>The PROM's 32 bytes.</returns>
    public static byte[] BuildProm()
    {
        // Per ALUF: S3-S0, arithmetic (M = 0), the carry in (-1: SKIP), and whether T takes the ALU's output.
        ReadOnlySpan<(int Select, bool Arithmetic, int CarryIn, bool TFromAlu)> functions =
        [
            (0b1111, false, 1, false), // BUS
            (0b1010, false, 1, false), // T
            (0b1110, false, 1, true), // BUS OR T
            (0b1011, false, 1, false), // BUS AND T
            (0b0110, false, 1, false), // BUS XOR T
            (0b0000, true, 1, true), // BUS + 1
            (0b1111, true, 0, true), // BUS - 1
            (0b1001, true, 0, false), // BUS + T
            (0b0110, true, 1, false), // BUS - T
            (0b0110, true, 0, false), // BUS - T - 1
            (0b1001, true, 1, true), // BUS + T + 1
            (0b0000, true, -1, true), // BUS + SKIP
            (0b1011, false, 1, true), // BUS.T, AND loading T from the ALU
            (0b0111, false, 1, false), // BUS AND NOT T
            (0b1111, false, 1, true), // Undefined: BUS
            (0b1111, false, 1, true), // Undefined: BUS
        ];

        byte[] prom = new byte[32];
        for (int address = 0; address < prom.Length; address++)
        {
            (int select, bool arithmetic, int carryIn, bool tFromAlu) = functions[address & 0xF];
            bool carry = carryIn < 0 ? address >= 16 : carryIn != 0;
            int outputs = (tFromAlu ? 0 : 2) | (carry ? 0 : 4) | (arithmetic ? 8 : 0) | ((~select & 0xF) << 4);
            prom[address] = (byte)outputs;
        }

        return prom;
    }

    /// <summary>
    ///  Computes an ALU function.
    /// </summary>
    /// <param name="function">ALUF, 0-17B.</param>
    /// <param name="bus">The bus, the A input.</param>
    /// <param name="t">T, the B input.</param>
    /// <param name="skip">The emulator's SKIP flip-flop, added by <c>BUS+SKIP</c> (13B).</param>
    /// <param name="carry">The carry out.</param>
    /// <returns>The ALU's output.</returns>
    public static ushort Compute(int function, ushort bus, ushort t, bool skip, out bool carry)
    {
        int result;
        switch (function & 0xF)
        {
            case 1:
                carry = false;
                return t;
            case 2:
                carry = false;
                return (ushort)(bus | t);
            case 3:
            case 12:
                carry = false;
                return (ushort)(bus & t);
            case 4:
                carry = false;
                return (ushort)(bus ^ t);
            case 5:
                result = bus + 1;
                break;
            case 6:
                result = bus + 0xFFFF;
                break;
            case 7:
                result = bus + t;
                break;
            case 8:
                result = bus + (ushort)~t + 1;
                break;
            case 9:
                result = bus + (ushort)~t;
                break;
            case 10:
                result = bus + t + 1;
                break;
            case 11:
                result = bus + (skip ? 1 : 0);
                break;
            case 13:
                carry = false;
                return (ushort)(bus & ~t);
            default:
                // 0, BUS, and the undefined 16B and 17B.
                carry = false;
                return bus;
        }

        carry = result > 0xFFFF;
        return (ushort)result;
    }

    /// <summary>
    ///  Gets whether <c>T&lt;-</c> in an instruction with this function loads T from the ALU's output rather than the
    ///  bus (the functions starred in section 2.1).
    /// </summary>
    /// <param name="function">ALUF, 0-17B.</param>
    /// <returns><see langword="true"/> if T takes the ALU's output.</returns>
    public static bool LoadsTFromAlu(int function) => (LoadsTFromAluMask & (1 << (function & 0xF))) != 0;
}
