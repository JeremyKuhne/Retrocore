// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  Where an interrupt comes from.
/// </summary>
internal enum I80286InterruptSource : byte
{
    /// <summary>
    ///  There is none.
    /// </summary>
    None,

    /// <summary>
    ///  An exception.
    /// </summary>
    Exception,

    /// <summary>
    ///  TF, after an instruction.
    /// </summary>
    Trap,

    /// <summary>
    ///  NMI.
    /// </summary>
    NonMaskable,

    /// <summary>
    ///  INTR, whose vector the acknowledge cycles read.
    /// </summary>
    Maskable
}
