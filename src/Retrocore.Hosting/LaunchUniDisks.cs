// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Apple2;

namespace Retrocore.Hosting;

/// <summary>
///  The launch options for the UniDisk 3.5 drives on an Apple IIc's, IIc Plus's or IIgs's disk port: <c>uniDisks</c>, how many there are,
///  and <c>uniDiskImages</c>, the disks in them.
/// </summary>
internal static class LaunchUniDisks
{
    /// <summary>
    ///  Finds how many drives a launch asks for: as many as <c>uniDisks</c> says, or else as there are images for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The count.</returns>
    internal static int Count(JsonObject args) => args.Int("uniDisks") ?? Images(args).Length;

    /// <summary>
    ///  Connects a launch's drives, with their disks.
    /// </summary>
    /// <param name="port">The disk port.</param>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="most">The most drives that the machine has room for.</param>
    /// <exception cref="ArgumentException">There are too many, or more disks than drives.</exception>
    internal static void Connect(DiskPort port, JsonObject args, int most)
    {
        int count = Count(args);
        if (count < 0 || count > most) { throw new ArgumentException($"uniDisks must be 0 to {most}."); }
        string?[] images = Images(args);
        if (images.Length > count)
        {
            throw new ArgumentException($"uniDiskImages names {images.Length} disks for {count} drives.");
        }

        if (count == 0) { return; }
        port.AddUniDisks(count);
        for (int i = 0; i < images.Length; i++)
        {
            if (images[i] is { } path) { Apple2Loader.Insert(port.UniDisks[i], Path.GetFullPath(path)); }
        }
    }

    /// <summary>
    ///  Describes the drives, for the disk port's hardware row.
    /// </summary>
    /// <param name="port">The disk port.</param>
    /// <returns>The end of the row's value, which is empty without any.</returns>
    internal static string Describe(DiskPort port) => port.UniDisks.Count switch
    {
        0 => "",
        1 => ", and a UniDisk 3.5",
        int count => $", and {count} UniDisk 3.5 drives"
    };

    private static string?[] Images(JsonObject args) => args.ImagePaths("uniDiskImages", "System.2mg");
}
