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
///   ALUF 16B and 17B are undefined, their PROM entries never documented and the ALU PROM not dumped; this ALU passes
///   BUS through, as ALUF 0 does, until phase 2 settles the PROM's contents.
///  </para>
///  <para>
///   Section 2.1 marks ALUF 0 as loading T from the ALU's output and appendix A does not; for ALUF 0 the ALU's output
///   is BUS, so the two say the same.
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
