// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  A segment register, or LDTR or TR: the selector a program sees, and the descriptor the processor keeps with it.
/// </summary>
/// <param name="Selector">The selector.</param>
/// <param name="Base">The segment's 24-bit physical address.</param>
/// <param name="Limit">The last offset in the segment, or the last one below a segment that expands down.</param>
/// <param name="Access">The access rights byte, whose present bit is clear when there is no usable segment.</param>
public readonly record struct I80286SegmentRegister(ushort Selector, uint Base, ushort Limit, byte Access)
{
    /// <summary>
    ///  Gets whether the register holds a segment that can be used.
    /// </summary>
    public bool IsValid => (Access & 0x80) != 0;
}
