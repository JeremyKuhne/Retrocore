// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  How a bus ended a <see cref="ISignaledBus{TAddress, TData, TAccess}"/> cycle, and how many clocks it held the
///  cycle first.
/// </summary>
/// <param name="Ending">How the cycle ended.</param>
/// <param name="WaitClocks">
///  The clocks the bus held the cycle beyond its shortest form before ending it, such as a late DTACK's wait states,
///  memory shared with video, or the clock stretched for a slow device. The CPU adds them to the cycle.
/// </param>
/// <remarks>
///  <para>
///   Returning the wait from the access lets a machine charge contention at the moment it happens, from the address
///   and the video position it knows then, without the CPU asking again. It is two bytes, so it returns in a
///   register. A machine that can hold a cycle longer than 255 clocks, such as one whose shared memory another
///   processor keeps for long stretches, needs more than this gives.
///  </para>
/// </remarks>
public readonly record struct BusResponse(BusEnding Ending, byte WaitClocks = 0)
{
    /// <summary>
    ///  Gets a cycle acknowledged with no wait, the common case, which is also the <see langword="default"/> value.
    /// </summary>
    public static BusResponse Acknowledged => default;

    /// <summary>
    ///  Gets a cycle a 6800-family peripheral answered, with no wait before it did.
    /// </summary>
    public static BusResponse Peripheral => new(BusEnding.Peripheral);

    /// <summary>
    ///  Gets a cycle that ended in a bus error, with no wait before it did.
    /// </summary>
    public static BusResponse BusError => new(BusEnding.BusError);

    /// <summary>
    ///  Gets a cycle acknowledged after a number of wait clocks.
    /// </summary>
    /// <param name="clocks">The wait clocks, 0 to 255.</param>
    /// <returns>The response.</returns>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="clocks"/> is outside 0 to 255.</exception>
    public static BusResponse AcknowledgedAfter(int clocks) => new(BusEnding.Acknowledged, Clocks(clocks));

    /// <summary>
    ///  Gets the same ending after a number of further wait clocks, as when a machine adds its own contention to a
    ///  device's response.
    /// </summary>
    /// <param name="clocks">The further clocks.</param>
    /// <returns>The response.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The total is outside 0 to 255.</exception>
    public BusResponse Delayed(int clocks) => this with { WaitClocks = Clocks(WaitClocks + clocks) };

    private static byte Clocks(int clocks)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(clocks);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(clocks, byte.MaxValue);
        return (byte)clocks;
    }
}
