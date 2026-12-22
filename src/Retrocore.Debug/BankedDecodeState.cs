// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;

namespace Retrocore.Debug;

/// <summary>
///  Follows a W65C816 listing's register widths from one instruction to the next, and what X was just loaded with.
/// </summary>
/// <remarks>
///  <para>
///   Known widths change with <c>REP</c>, <c>SEP</c>, and <c>CLC</c> or <c>SEC</c> with <c>XCE</c>. A routine is taken
///   to return with the widths it was called with. In native mode they are unknown after <c>PLP</c>, and always after
///   an instruction that never goes on to the next one, which something else reaches.
///  </para>
/// </remarks>
internal struct BankedDecodeState
{
    private const byte Accumulator = 0x20;
    private const byte IndexRegisters = 0x10;

    private bool? _carry;

    /// <summary>
    ///  Gets the widths at the next instruction.
    /// </summary>
    public IsaDecodeState Widths { get; private set; }

    /// <summary>
    ///  Gets what the last instruction loaded X with, or null when it was not a 16-bit constant.
    /// </summary>
    public int? Index { get; private set; }

    /// <summary>
    ///  Starts again at an instruction with known widths.
    /// </summary>
    /// <param name="widths">The widths.</param>
    public void Start(IsaDecodeState widths)
    {
        Widths = widths;
        Index = null;
        _carry = null;
    }

    /// <summary>
    ///  Goes on past an instruction.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    public void Pass(in DisassembledInstruction instruction)
    {
        byte opcode = instruction.GetByte(0);
        byte operand = instruction.Size > 1 ? instruction.GetByte(1) : (byte)0;
        Index = opcode == 0xA2 && instruction.Size == 3 ? operand | (instruction.GetByte(2) << 8) : null;
        bool? carry = _carry;
        _carry = opcode switch
        {
            0x18 => false,
            0x38 => true,
            _ => null
        };

        Widths = opcode switch
        {
            0xC2 => Set(operand, narrow: false),
            0xE2 => Set(operand, narrow: true),
            0xFB => carry is { } emulation ? Exchanged(emulation) : default,
            0x28 => Widths.E == true ? Widths : new(Widths.E, M: null, X: null), // PLP
            0x40 or 0x60 or 0x6B => default, // RTI, RTS and RTL
            0x80 or 0x82 => default, // BRA and BRL
            0x4C or 0x5C or 0x6C or 0x7C or 0xDC => default, // JMP and JML
            0xDB => default, // STP
            _ => Widths
        };
    }

    // In emulation mode the registers are narrow whatever REP says.
    private readonly IsaDecodeState Set(byte flags, bool narrow) => Widths.E == true
        ? Widths
        : Widths with
        {
            M = (flags & Accumulator) != 0 ? narrow : Widths.M,
            X = (flags & IndexRegisters) != 0 ? narrow : Widths.X
        };

    // Emulation mode makes the registers narrow, and native mode starts with them so. Where the mode before is unknown,
    // so is a wide register's width.
    private readonly IsaDecodeState Exchanged(bool emulation)
    {
        if (emulation || Widths.E == true) { return new(emulation, M: true, X: true); }
        return Widths.E == false ? Widths : new(E: false, Narrow(Widths.M), Narrow(Widths.X));

        static bool? Narrow(bool? width) => width == true ? true : null;
    }
}
