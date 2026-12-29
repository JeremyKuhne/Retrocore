// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  An instruction as it was decoded.
/// </summary>
internal struct I80186Instruction
{
    /// <summary>
    ///  The bytes after the opcode and its ModR/M byte, the first lowest.
    /// </summary>
    public ulong Operands;

    /// <summary>
    ///  The offset in CS of its first byte, prefixes included.
    /// </summary>
    public ushort Start;

    /// <summary>
    ///  The offset in CS of the byte after those taken so far.
    /// </summary>
    public ushort Next;

    /// <summary>
    ///  Its displacement, or the address that <c>MOV</c> with the accumulator names.
    /// </summary>
    public ushort Displacement;

    /// <summary>
    ///  Its immediate operand, the offset a relative jump adds, or a far address's offset.
    /// </summary>
    public ushort Immediate;

    /// <summary>
    ///  A far address's segment, or <c>ENTER</c>'s level.
    /// </summary>
    public ushort Second;

    /// <summary>
    ///  The opcode.
    /// </summary>
    public byte Opcode;

    /// <summary>
    ///  The byte that names the operands.
    /// </summary>
    public byte ModRM;

    /// <summary>
    ///  Its length without prefixes, or how much of it has been taken.
    /// </summary>
    public byte Length;

    /// <summary>
    ///  What its bytes are, from <see cref="I80186InstructionFormat"/>.
    /// </summary>
    public byte Format;

    /// <summary>
    ///  How many bytes follow the opcode and its ModR/M byte.
    /// </summary>
    public byte OperandLength;

    /// <summary>
    ///  Its prefixes.
    /// </summary>
    public I80186Prefixes Prefixes;

    /// <summary>
    ///  The segment an override prefix names, or -1.
    /// </summary>
    public sbyte Override;
}
