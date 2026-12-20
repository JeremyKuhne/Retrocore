// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  The W65C816S's sideband for one bus cycle: the VDA and VPA qualifiers, VPB and MLB.
/// </summary>
/// <remarks>
///  <para>
///   With an <see cref="ISignaledBus{TAddress, TData, TAccess}"/> of <c>&lt;uint, byte, W65C816BusAccess&gt;</c>,
///   the address is the 24-bit address, the bank byte the machine latches from D0-D7 above A0-A15, and the value is
///   the byte on the data bus. RWB gives the direction, so it is the call, <c>Read</c> or <c>Write</c>, rather than a
///   member.
///  </para>
///  <para>
///   Members denote asserted signals: VDA and VPA are active high, VPB and MLB active low. Only VDA or VPA qualifies a
///   cycle, so the processor calls the bus only when <see cref="Data"/> or <see cref="Program"/> is set; a vector read
///   asserts VDA as well as VPB. A response's wait clocks are the additional W65C816S input-clock periods the cycle is
///   held; the machine owns the fractional master-clock phase.
///  </para>
///  <para>
///   The clocks with neither qualifier still drive an address and RWB. The processor reports them as
///   <see cref="BusOperation.None"/> in its <see cref="ProcessorCycle"/>, and keeps the last sideband and RWB level
///   for tracing.
///  </para>
/// </remarks>
[Flags]
public enum W65C816BusAccess : byte
{
    /// <summary>
    ///  None of these signals is asserted: an internal operation.
    /// </summary>
    None = 0,

    /// <summary>
    ///  VDA is high: valid data address when VPA is low.
    /// </summary>
    Data = 1 << 0,

    /// <summary>
    ///  VPA is high: valid program address when VDA is low.
    /// </summary>
    Program = 1 << 1,

    /// <summary>
    ///  VDA and VPA are both high: opcode fetch.
    /// </summary>
    OpcodeFetch = Data | Program,

    /// <summary>
    ///  VPB is low: a vector location is being read.
    /// </summary>
    VectorPull = 1 << 2,

    /// <summary>
    ///  MLB is low: defer bus arbitration during a read-modify-write sequence.
    /// </summary>
    MemoryLock = 1 << 3
}
