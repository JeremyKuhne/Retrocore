// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  What the execution unit is doing.
/// </summary>
internal enum V30Phase : byte
{
    /// <summary>
    ///  Taking an opcode or a prefix from the queue.
    /// </summary>
    Opcode,

    /// <summary>
    ///  Spending a prefix's second clock.
    /// </summary>
    Prefix,

    /// <summary>
    ///  Taking the ModR/M byte.
    /// </summary>
    ModRM,

    /// <summary>
    ///  Spending the clock before a displacement's last byte.
    /// </summary>
    DisplacementGap,

    /// <summary>
    ///  Taking a displacement byte.
    /// </summary>
    Displacement,

    /// <summary>
    ///  Working out the memory operand's address.
    /// </summary>
    Address,

    /// <summary>
    ///  Waiting for the memory operand.
    /// </summary>
    OperandRead,

    /// <summary>
    ///  Running the instruction's routine.
    /// </summary>
    Execute,

    /// <summary>
    ///  Waiting for the bus to finish what the instruction started.
    /// </summary>
    Finish
}
