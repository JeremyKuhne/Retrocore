// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  The interrupt that comes before the next instruction.
/// </summary>
internal enum I80186InterruptSource : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None,

    /// <summary>
    ///  The single step, type 1.
    /// </summary>
    Trap,

    /// <summary>
    ///  NMI, type 2.
    /// </summary>
    NonMaskable,

    /// <summary>
    ///  The maskable request, whose type the bus gives.
    /// </summary>
    Maskable
}
