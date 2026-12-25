// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  Every register an instruction can change. The processor copies it when an instruction starts, and a fault puts the
///  copy back.
/// </summary>
internal struct I80286RegisterFile
{
    /// <summary>
    ///  AX to DI.
    /// </summary>
    public I80286WordRegisters Words;

    /// <summary>
    ///  ES, CS, SS and DS with their descriptors.
    /// </summary>
    public I80286SegmentRegisters Segments;

    /// <summary>
    ///  LDTR with its descriptor.
    /// </summary>
    public I80286SegmentRegister LocalTable;

    /// <summary>
    ///  TR with its descriptor.
    /// </summary>
    public I80286SegmentRegister Task;

    /// <summary>
    ///  GDTR.
    /// </summary>
    public I80286TableRegister GlobalTable;

    /// <summary>
    ///  IDTR.
    /// </summary>
    public I80286TableRegister InterruptTable;

    /// <summary>
    ///  IP. While an instruction runs it is the next one's.
    /// </summary>
    public ushort IP;

    /// <summary>
    ///  The flags.
    /// </summary>
    public I80286Flags Flags;

    /// <summary>
    ///  The machine status word's four bits.
    /// </summary>
    public I80286MachineStatus Status;

    /// <summary>
    ///  CPL, the privilege level the program runs at.
    /// </summary>
    public byte Level;
}
