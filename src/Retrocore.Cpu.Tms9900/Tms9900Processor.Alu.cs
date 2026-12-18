// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using static Retrocore.Cpu.Tms9900.Tms9900Status;

namespace Retrocore.Cpu.Tms9900;

// The status bits as §3.4 sets them. A byte operation's result is its byte, whose most significant bit is bit 7.
public sealed partial class Tms9900Processor<TBus>
{
    // A, AB, AI, INC, INCT, DEC and DECT (DEC and DECT add >FFFF and >FFFE): ST0-ST4.
    private ushort Add(ushort destination, ushort source, bool isByte)
    {
        int mask = isByte ? 0xFF : 0xFFFF;
        int sign = isByte ? 0x80 : 0x8000;
        int sum = (destination & mask) + (source & mask);
        ushort result = (ushort)(sum & mask);
        bool overflow = ((destination ^ result) & (source ^ result) & sign) != 0;
        SetArithmetic(result, isByte, carry: sum > mask, overflow);
        return result;
    }

    // S, SB and NEG (0 less the operand): ST0-ST4. Carry is the carry out of adding the source's complement and 1,
    // set when no borrow is needed.
    private ushort Subtract(ushort destination, ushort source, bool isByte)
    {
        int mask = isByte ? 0xFF : 0xFFFF;
        int sign = isByte ? 0x80 : 0x8000;
        int minuend = destination & mask;
        int subtrahend = source & mask;
        ushort result = (ushort)((minuend - subtrahend) & mask);
        bool overflow = ((minuend ^ subtrahend) & (minuend ^ result) & sign) != 0;
        SetArithmetic(result, isByte, carry: minuend >= subtrahend, overflow);
        return result;
    }

    private void SetArithmetic(ushort result, bool isByte, bool carry, bool overflow)
    {
        SetCompareToZero(result, isByte);
        _st = (ushort)((_st & ~(Carry | Overflow)) | (carry ? Carry : 0) | (overflow ? Overflow : 0));
    }

    // ST0-ST2 for "all others": logical greater if not zero, arithmetic greater if positive, equal if zero.
    private void SetCompareToZero(ushort value, bool isByte)
    {
        int sign = isByte ? 0x80 : 0x8000;
        int bits = value == 0 ? Equal : LogicalGreater | ((value & sign) == 0 ? ArithmeticGreater : 0);
        _st = (ushort)((_st & ~(LogicalGreater | ArithmeticGreater | Equal)) | bits);
    }

    // C, CB and CI: ST0 if the first operand is greater unsigned, ST1 if greater signed, ST2 if equal.
    private void Compare(ushort first, ushort second, bool isByte)
    {
        // Flipping the sign bits orders two's complement values as unsigned ones.
        int sign = isByte ? 0x80 : 0x8000;
        bool signedGreater = (first ^ sign) > (second ^ sign);
        int bits = first > second ? LogicalGreater : 0;
        bits |= signedGreater ? ArithmeticGreater : 0;
        bits |= first == second ? Equal : 0;
        _st = (ushort)((_st & ~(LogicalGreater | ArithmeticGreater | Equal)) | bits);
    }

    private void SetEqual(bool equal) => _st = (ushort)((_st & ~Equal) | (equal ? Equal : 0));

    // ST5: set when the byte has an odd number of ones.
    private void SetParity(byte value) =>
        _st = (ushort)((_st & ~OddParity) | ((BitOperations.PopCount(value) & 1) != 0 ? OddParity : 0));
}
