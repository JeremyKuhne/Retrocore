// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The 68000's programmer-visible registers.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="A7"/> is the active stack pointer: the supervisor stack pointer while <see cref="StatusRegister"/>'s
///   S bit is set, the user stack pointer otherwise. The other one is in <see cref="UserStackPointer"/> or
///   <see cref="SupervisorStackPointer"/>, which also show the active one, so the two always agree with
///   <see cref="A7"/>.
///  </para>
/// </remarks>
public record struct M68000Registers
{
    /// <summary>
    ///  Gets or sets data register D0.
    /// </summary>
    public uint D0 { get; set; }

    /// <summary>
    ///  Gets or sets data register D1.
    /// </summary>
    public uint D1 { get; set; }

    /// <summary>
    ///  Gets or sets data register D2.
    /// </summary>
    public uint D2 { get; set; }

    /// <summary>
    ///  Gets or sets data register D3.
    /// </summary>
    public uint D3 { get; set; }

    /// <summary>
    ///  Gets or sets data register D4.
    /// </summary>
    public uint D4 { get; set; }

    /// <summary>
    ///  Gets or sets data register D5.
    /// </summary>
    public uint D5 { get; set; }

    /// <summary>
    ///  Gets or sets data register D6.
    /// </summary>
    public uint D6 { get; set; }

    /// <summary>
    ///  Gets or sets data register D7.
    /// </summary>
    public uint D7 { get; set; }

    /// <summary>
    ///  Gets or sets address register A0.
    /// </summary>
    public uint A0 { get; set; }

    /// <summary>
    ///  Gets or sets address register A1.
    /// </summary>
    public uint A1 { get; set; }

    /// <summary>
    ///  Gets or sets address register A2.
    /// </summary>
    public uint A2 { get; set; }

    /// <summary>
    ///  Gets or sets address register A3.
    /// </summary>
    public uint A3 { get; set; }

    /// <summary>
    ///  Gets or sets address register A4.
    /// </summary>
    public uint A4 { get; set; }

    /// <summary>
    ///  Gets or sets address register A5.
    /// </summary>
    public uint A5 { get; set; }

    /// <summary>
    ///  Gets or sets address register A6.
    /// </summary>
    public uint A6 { get; set; }

    /// <summary>
    ///  Gets or sets the user stack pointer, which is A7 in user mode.
    /// </summary>
    public uint UserStackPointer { get; set; }

    /// <summary>
    ///  Gets or sets the supervisor stack pointer, which is A7 in supervisor mode.
    /// </summary>
    public uint SupervisorStackPointer { get; set; }

    /// <summary>
    ///  Gets or sets the address of the next instruction.
    /// </summary>
    public uint ProgramCounter { get; set; }

    /// <summary>
    ///  Gets or sets the status register: the trace bit (15), supervisor bit (13), interrupt mask (10-8) and the
    ///  condition codes X, N, Z, V and C (4-0). The processor reads its other bits as zero.
    /// </summary>
    public ushort StatusRegister { get; set; }

    /// <summary>
    ///  Gets the active stack pointer.
    /// </summary>
    public readonly uint A7 => (StatusRegister & M68000StatusBits.Supervisor) != 0 ? SupervisorStackPointer : UserStackPointer;
}
