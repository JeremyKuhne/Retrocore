// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The 80286's sideband for one bus cycle: what it is for, how wide it is, and LOCK.
/// </summary>
/// <param name="Cycle">What the cycle is for.</param>
/// <param name="IsWord">
///  Whether it moves a word, which it does only at an even address. Otherwise it moves one byte, which is the
///  value's low byte, whichever half of the bus carries it.
/// </param>
/// <param name="IsLocked">
///  Whether LOCK is asserted, which ties the cycle to the next one. The last of a group of locked cycles doesn't
///  assert it.
/// </param>
/// <remarks>
///  <para>
///   The processor uses it in an <see cref="ISignaledBus{TAddress, TData, TAccess}"/> of
///   <c>&lt;uint, ushort, I80286BusAccess&gt;</c>. Memory and port reads, fetches and interrupt acknowledges are bus
///   reads, and the rest are writes; the bus tells memory from ports by <see cref="Cycle"/>. The call comes in the
///   first Tc, and the <see cref="BusResponse.WaitClocks"/> it returns are the further Tc states.
///  </para>
/// </remarks>
public readonly record struct I80286BusAccess(I80286BusCycle Cycle, bool IsWord, bool IsLocked)
{
    /// <summary>
    ///  Gets whether the address is a port's rather than memory's.
    /// </summary>
    public bool IsPort => Cycle is I80286BusCycle.IoRead or I80286BusCycle.IoWrite;
}
