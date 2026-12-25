// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  An instruction as the instruction unit decodes it for the execution unit.
/// </summary>
internal struct I80286Instruction
{
    /// <summary>
    ///  The first clock the execution unit can start it in.
    /// </summary>
    public ulong ReadyClock;

    /// <summary>
    ///  The offset in CS of its first byte, prefixes included.
    /// </summary>
    public ushort Start;

    /// <summary>
    ///  Its displacement, or the offset a relative jump adds.
    /// </summary>
    public ushort Displacement;

    /// <summary>
    ///  Its immediate operand.
    /// </summary>
    public ushort Immediate;

    /// <summary>
    ///  A far address's selector, or <c>ENTER</c>'s level.
    /// </summary>
    public ushort Second;

    /// <summary>
    ///  The opcode's last byte.
    /// </summary>
    public byte Opcode;

    /// <summary>
    ///  Whether <c>0F</c> comes before the opcode.
    /// </summary>
    public bool Extended;

    /// <summary>
    ///  The byte that names the operands.
    /// </summary>
    public byte ModRM;

    /// <summary>
    ///  Its length, prefixes included.
    /// </summary>
    public byte Length;

    /// <summary>
    ///  Its prefixes.
    /// </summary>
    public I80286Prefixes Prefixes;

    /// <summary>
    ///  The segment an override prefix names, or -1.
    /// </summary>
    public sbyte Override;

    /// <summary>
    ///  Whether decoding it failed, because it is too long or runs past the end of the code segment.
    /// </summary>
    public bool Overruns;
}
