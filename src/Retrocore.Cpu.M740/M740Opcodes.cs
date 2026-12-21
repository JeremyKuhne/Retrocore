// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M740.M740Mode;
using static Retrocore.Cpu.M740.M740Operation;

namespace Retrocore.Cpu.M740;

/// <summary>
///  The 740 series' opcodes: Mitsubishi's MELPS 740 software manual (1989), Appendix 3, but for the M50740's
///  <c>FST</c> and <c>SLW</c>, which its data book has where the manual's map has <c>DIV</c> and <c>WIT</c>, and
///  without <c>MUL</c>.
/// </summary>
internal static class M740Opcodes
{
    private static readonly (M740Mode Mode, M740Operation Operation)[] s_opcodes = Create();

    /// <summary>
    ///  Gets each opcode's mode and operation.
    /// </summary>
    public static ReadOnlySpan<(M740Mode Mode, M740Operation Operation)> All => s_opcodes;

    private static (M740Mode Mode, M740Operation Operation)[] Create()
    {
        var table = new (M740Mode Mode, M740Operation Operation)[256];

        // The accumulator's instructions: the operation in bits 7-5, the mode in bits 4-2.
        ReadOnlySpan<M740Operation> accumulator = [ORA, AND, EOR, ADC, STA, LDA, CMP, SBC];
        ReadOnlySpan<M740Mode> modes =
            [IndirectX, ZeroPage, Immediate, Absolute, IndirectY, ZeroPageX, AbsoluteY, AbsoluteX];

        for (int i = 0; i < 64; i++)
        {
            table[(i << 2) | 1] = (modes[i & 7], accumulator[i >> 3]);
        }

        table[0x89] = default;

        // The shifts and counts.
        ReadOnlySpan<M740Operation> shifts = [ASL, ROL, LSR, ROR, None, None, DEC, INC];
        for (int i = 0; i < 8; i++)
        {
            if (shifts[i] == None) { continue; }

            int row = i << 5;
            table[row | 0x06] = (ZeroPage, shifts[i]);
            table[row | 0x0E] = (Absolute, shifts[i]);
            table[row | 0x16] = (ZeroPageX, shifts[i]);
            table[row | 0x1E] = (AbsoluteX, shifts[i]);
            if (i < 4) { table[row | 0x0A] = (Accumulator, shifts[i]); }
        }

        table[0x1A] = (Accumulator, DEC);
        table[0x3A] = (Accumulator, INC);

        // The branches, and the instructions on a bit, whose number is in bits 7-5.
        ReadOnlySpan<M740Operation> branches = [BPL, BMI, BVC, BVS, BCC, BCS, BNE, BEQ];
        for (int bit = 0; bit < 8; bit++)
        {
            int row = bit << 5;
            table[row | 0x10] = (Relative, branches[bit]);
            table[row | 0x03] = (AccumulatorBitRelative, BBS);
            table[row | 0x13] = (AccumulatorBitRelative, BBC);
            table[row | 0x07] = (ZeroPageBitRelative, BBS);
            table[row | 0x17] = (ZeroPageBitRelative, BBC);
            table[row | 0x0B] = (Accumulator, SEB);
            table[row | 0x1B] = (Accumulator, CLB);
            table[row | 0x0F] = (ZeroPage, SEB);
            table[row | 0x1F] = (ZeroPage, CLB);
        }

        ReadOnlySpan<(byte Opcode, M740Mode Mode, M740Operation Operation)> others =
        [
            (0x00, Break, None), (0x02, CallZeroPageIndirect, None), (0x08, Push, PHP), (0x12, Implied, CLT),
            (0x18, Implied, CLC), (0x20, CallAbsolute, None), (0x22, CallSpecialPage, None), (0x24, ZeroPage, BIT),
            (0x28, Pull, PLP), (0x2C, Absolute, BIT), (0x32, Implied, SET), (0x38, Implied, SEC),
            (0x3C, ImmediateToZeroPage, None), (0x40, ReturnFromInterrupt, None), (0x42, Implied, STP),
            (0x44, ZeroPage, COM), (0x48, Push, PHA), (0x4C, JumpAbsolute, None), (0x58, Implied, CLI),
            (0x60, ReturnFromSubroutine, None), (0x64, ZeroPage, TST), (0x68, Pull, PLA), (0x6C, JumpIndirect, None),
            (0x78, Implied, SEI), (0x80, Relative, BRA), (0x82, ZeroPage, RRF), (0x84, ZeroPage, STY),
            (0x86, ZeroPage, STX), (0x88, Implied, DEY), (0x8A, Implied, TXA), (0x8C, Absolute, STY),
            (0x8E, Absolute, STX), (0x94, ZeroPageX, STY), (0x96, ZeroPageY, STX), (0x98, Implied, TYA),
            (0x9A, Implied, TXS), (0xA0, Immediate, LDY), (0xA2, Immediate, LDX), (0xA4, ZeroPage, LDY),
            (0xA6, ZeroPage, LDX), (0xA8, Implied, TAY), (0xAA, Implied, TAX), (0xAC, Absolute, LDY),
            (0xAE, Absolute, LDX), (0xB2, JumpZeroPageIndirect, None), (0xB4, ZeroPageX, LDY), (0xB6, ZeroPageY, LDX),
            (0xB8, Implied, CLV), (0xBA, Implied, TSX), (0xBC, AbsoluteX, LDY), (0xBE, AbsoluteY, LDX),
            (0xC0, Immediate, CPY), (0xC2, Implied, SLW), (0xC4, ZeroPage, CPY), (0xC8, Implied, INY),
            (0xCA, Implied, DEX), (0xCC, Absolute, CPY), (0xD8, Implied, CLD), (0xE0, Immediate, CPX),
            (0xE2, Implied, FST), (0xE4, ZeroPage, CPX), (0xE8, Implied, INX), (0xEA, Implied, NOP),
            (0xEC, Absolute, CPX), (0xF8, Implied, SED)
        ];

        foreach ((byte opcode, M740Mode mode, M740Operation operation) in others)
        {
            table[opcode] = (mode, operation);
        }

        return table;
    }
}
