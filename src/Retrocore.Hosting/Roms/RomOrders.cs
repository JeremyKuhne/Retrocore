// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Puts dumps whose bytes are in another order back in their chip's.
/// </summary>
internal static class RomOrders
{
    /// <summary>
    ///  The order of a Disk II sequencer PROM (P6) that was read in the boot ROM's socket (P5).
    /// </summary>
    internal const string DiskIIBootSocket = "disk2-p5-socket";

    /// <summary>
    ///  Gets whether an order is known.
    /// </summary>
    /// <param name="order">The order.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Knows(string order) => order == DiskIIBootSocket;

    /// <summary>
    ///  Gets a chip's bytes from a dump.
    /// </summary>
    /// <param name="order">The order the dump's bytes are in.</param>
    /// <param name="dump">The dump.</param>
    /// <returns>The chip's bytes.</returns>
    /// <exception cref="ArgumentException">The order is not known.</exception>
    internal static byte[] Restore(string order, byte[] dump) => order == DiskIIBootSocket
        ? [.. Enumerable.Range(0, dump.Length).Select(address => DiskIIFirmware.FromBootSocket(dump, address))]
        : throw new ArgumentException($"{order} is not a known order of a ROM's bytes.", nameof(order));
}
