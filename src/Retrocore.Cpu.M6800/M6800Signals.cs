// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  Asserted input lines. NMI is edge-triggered; IRQ is level-sensitive except that an unmasked request sampled
///  during HALT is retained. HALT takes effect at an instruction boundary.
/// </summary>
[Flags]
public enum M6800Signals : byte
{
    /// <summary>
    ///  No inputs are asserted.
    /// </summary>
    None = 0,

    /// <summary>
    ///  RESET is asserted.
    /// </summary>
    Reset = 1,

    /// <summary>
    ///  IRQ is asserted.
    /// </summary>
    InterruptRequest = 2,

    /// <summary>
    ///  NMI is asserted.
    /// </summary>
    NonMaskableInterrupt = 4,

    /// <summary>
    ///  HALT is asserted.
    /// </summary>
    Halt = 8
}
