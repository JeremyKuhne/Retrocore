// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  The registers an instruction can change.
/// </summary>
internal struct I80186RegisterFile
{
    /// <summary>
    ///  AX, CX, DX, BX, SP, BP, SI and DI.
    /// </summary>
    public I8086WordRegisters Words;

    /// <summary>
    ///  ES, CS, SS and DS.
    /// </summary>
    public I8086SegmentRegisters Segments;

    /// <summary>
    ///  The offset in CS of the next instruction.
    /// </summary>
    public ushort IP;

    /// <summary>
    ///  The flags.
    /// </summary>
    public I8086Flags Flags;
}
