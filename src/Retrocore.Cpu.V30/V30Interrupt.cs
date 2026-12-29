// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  What an instruction boundary leads to.
/// </summary>
internal enum V30Interrupt : byte
{
    /// <summary>
    ///  The next instruction.
    /// </summary>
    None,

    /// <summary>
    ///  The trap after an instruction that started with TF set, type 1.
    /// </summary>
    Trap,

    /// <summary>
    ///  NMI, type 2.
    /// </summary>
    NonMaskable,

    /// <summary>
    ///  INTR, whose type comes from the bus.
    /// </summary>
    Maskable
}
