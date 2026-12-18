// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  The TMS 9900's three internal registers. Its sixteen workspace registers are memory words at
///  <see cref="WorkspacePointer"/> (TMS 9900 Microprocessor Data Manual, May 1976, §2.1).
/// </summary>
public record struct Tms9900Registers
{
    /// <summary>
    ///  Gets or sets the program counter (PC): the address of the next instruction.
    /// </summary>
    public ushort ProgramCounter { get; set; }

    /// <summary>
    ///  Gets or sets the workspace pointer (WP): the address of workspace register 0.
    /// </summary>
    public ushort WorkspacePointer { get; set; }

    /// <summary>
    ///  Gets or sets the status register (ST): the bits in <see cref="Tms9900Status"/>.
    /// </summary>
    public ushort Status { get; set; }
}
