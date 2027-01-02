// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  How a device ended one of the 68030's bus cycles.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="WaitClocks"/> counts from the shortest cycle, two clocks, which only a device that answers with STERM
///   reaches. One that answers with DSACK takes three clocks at least, so its shortest answer has one wait clock.
///  </para>
///  <para>
///   The <see langword="default"/> value is a 32-bit device that answers with no wait and lets its data be cached.
///  </para>
/// </remarks>
public readonly record struct M68030BusResponse
{
    /// <summary>
    ///  Creates a response.
    /// </summary>
    /// <param name="waitClocks">The clocks beyond a two-clock cycle.</param>
    /// <param name="port">How much of the data bus the device uses.</param>
    /// <param name="ending">How the cycle ended; <see cref="BusEnding.Peripheral"/> is AVEC, for an autovector.</param>
    public M68030BusResponse(
        int waitClocks,
        M68030PortSize port = M68030PortSize.Long,
        BusEnding ending = BusEnding.Acknowledged)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(waitClocks);
        WaitClocks = waitClocks;
        Port = port;
        Ending = ending;
    }

    /// <summary>
    ///  Gets the clocks the cycle took beyond two.
    /// </summary>
    public int WaitClocks { get; init; }

    /// <summary>
    ///  Gets how much of the data bus the device uses.
    /// </summary>
    public M68030PortSize Port { get; init; }

    /// <summary>
    ///  Gets how the cycle ended.
    /// </summary>
    public BusEnding Ending { get; init; }

    /// <summary>
    ///  Gets whether the device keeps what was read out of the processor's caches, with CIIN asserted. The processor
    ///  doesn't look at it on a write.
    /// </summary>
    public bool IsCacheInhibited { get; init; }

    /// <summary>
    ///  Gets whether the device agrees to a burst that the processor asked for, with CBACK asserted. Each further
    ///  longword then takes one clock, and the wait clocks of its own response.
    /// </summary>
    public bool IsBurst { get; init; }

    /// <summary>
    ///  Gets a cycle that ended in a bus error, with no wait before it did.
    /// </summary>
    public static M68030BusResponse BusError => new(0, M68030PortSize.Long, BusEnding.BusError);

    /// <summary>
    ///  Gets an interrupt acknowledge that asks for the level's autovector.
    /// </summary>
    public static M68030BusResponse Autovector => new(0, M68030PortSize.Long, BusEnding.Peripheral);
}
