// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  The W65C816S sideband for <c>ISignaledBus&lt;uint, byte, W65C816BusAccess&gt;</c>.
/// </summary>
/// <remarks>
///  Flags denote asserted signals: VDA and VPA are active high, while VPB and MLB are active low. Only VDA or
///  VPA qualifies a memory access. Vector reads assert VDA as well as VPB. The core does not call the memory
///  bus for an unqualified cycle, regardless of RWB. For qualified accesses, <see cref="BusResponse.WaitClocks"/>
///  counts additional W65C816 input-clock periods. The machine owns the fractional master-clock phase.
/// </remarks>
[Flags]
public enum W65C816BusAccess : byte
{
    /// <summary>
    ///  None of these signals is asserted.
    /// </summary>
    None = 0,

    /// <summary>
    ///  VDA is high: valid data address when VPA is low.
    /// </summary>
    Data = 1,

    /// <summary>
    ///  VPA is high: valid program address when VDA is low.
    /// </summary>
    Program = 2,

    /// <summary>
    ///  VDA and VPA are both high: opcode fetch.
    /// </summary>
    OpcodeFetch = Data | Program,

    /// <summary>
    ///  VPB is low: a vector location is being read.
    /// </summary>
    VectorPull = 4,

    /// <summary>
    ///  MLB is low: defer bus arbitration during a read-modify-write sequence.
    /// </summary>
    MemoryLock = 8
}
