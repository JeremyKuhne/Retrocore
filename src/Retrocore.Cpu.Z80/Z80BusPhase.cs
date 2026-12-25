// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Z80;

/// <summary>
///  What the Z80's request lines do as a T-state starts, which is what a machine that stops the Z80's clock sees when
///  it decides whether to.
/// </summary>
public enum Z80BusPhase : byte
{
    /// <summary>
    ///  Neither MREQ nor IORQ is low: a machine cycle's T1, when the address is new, or a T-state of an internal
    ///  operation, when the last address stays on the bus.
    /// </summary>
    Idle,

    /// <summary>
    ///  A memory cycle after its T1, a fetch's refresh and an interrupt's acknowledge included.
    /// </summary>
    Memory,

    /// <summary>
    ///  T2 of an I/O cycle, in which IORQ goes low.
    /// </summary>
    PortRequest,

    /// <summary>
    ///  An I/O cycle after its T2.
    /// </summary>
    Port
}
