// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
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
    ///  The order of a file with two chips' bytes in turn, for the chip whose byte is first.
    /// </summary>
    internal const string Even = "even";

    /// <summary>
    ///  The order of a file with two chips' bytes in turn, for the chip whose byte is second.
    /// </summary>
    internal const string Odd = "odd";

    /// <summary>
    ///  The order of a file with a chip's bytes backwards.
    /// </summary>
    internal const string Reversed = "reversed";

    // The part of a file with several chips' bytes one after another that is the chip's, such as $2000-$2FFF.
    private static Range? Part(string order) => order.Split('-') is [['$', .. string first], ['$', .. string last]]
        && int.TryParse(first, NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int start)
        && int.TryParse(last, NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out int end)
        && start <= end
            ? start..(end + 1)
            : null;

    /// <summary>
    ///  Gets whether an order is known.
    /// </summary>
    /// <param name="order">The order.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Knows(string order) => order is DiskIIBootSocket or Even or Odd or Reversed || Part(order) is not null;

    /// <summary>
    ///  Gets a chip's bytes from a dump.
    /// </summary>
    /// <param name="order">The order the dump's bytes are in.</param>
    /// <param name="dump">The dump.</param>
    /// <returns>The chip's bytes.</returns>
    /// <exception cref="ArgumentException">The order is not known.</exception>
    internal static byte[] Restore(string order, byte[] dump) => order switch
    {
        DiskIIBootSocket => [.. Enumerable.Range(0, dump.Length).Select(address => DiskIIFirmware.FromBootSocket(dump, address))],
        Even => [.. Enumerable.Range(0, dump.Length / 2).Select(index => dump[index * 2])],
        Odd => [.. Enumerable.Range(0, dump.Length / 2).Select(index => dump[(index * 2) + 1])],
        Reversed => [.. dump.AsEnumerable().Reverse()],
        _ when Part(order) is { } part && part.End.Value <= dump.Length => dump[part],
        _ => throw new ArgumentException($"{order} is not a known order of a ROM's bytes.", nameof(order)),
    };
}
