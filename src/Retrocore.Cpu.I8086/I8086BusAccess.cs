// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  The 8086's and 8088's sideband for one bus cycle: what it is for, how wide it is, the segment register its address
///  came from, and LOCK.
/// </summary>
/// <param name="Cycle">What the cycle is for.</param>
/// <param name="IsWord">
///  Whether it moves a word, which only an 8086 does in one cycle and only at an even address. Otherwise it moves one
///  byte, which is the value's low byte, whichever half of an 8086's bus carries it.
/// </param>
/// <param name="Segment">
///  The segment register the address came from, as S4 and S3 report. For ports and acknowledges they report CS, and
///  an acknowledge's address, which the chip doesn't drive, is zero.
/// </param>
/// <param name="IsLocked">Whether LOCK is asserted.</param>
/// <remarks>
///  <para>
///   The processor uses it in an <see cref="ISignaledBus{TAddress, TData, TAccess}"/> of
///   <c>&lt;uint, ushort, I8086BusAccess&gt;</c>. Memory and port reads, fetches and interrupt acknowledges are bus
///   reads, and the rest are writes; the bus tells memory from ports by <see cref="Cycle"/>. The call comes in
///   the first T3 or Tw that finds READY high, and the <see cref="BusResponse.WaitClocks"/> it returns are the wait
///   states (Tw) that follow.
///  </para>
/// </remarks>
public readonly record struct I8086BusAccess(
    I8086BusCycle Cycle,
    bool IsWord,
    I8086Segment Segment,
    bool IsLocked)
{
    /// <summary>
    ///  Gets whether the address is a port's rather than memory's.
    /// </summary>
    public bool IsPort => Cycle is I8086BusCycle.IoRead or I8086BusCycle.IoWrite;
}
