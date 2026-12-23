// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Reads hard disks' images for the machines with hard disks.
/// </summary>
internal static class HardDiskMedia
{
    /// <summary>
    ///  Connects a hard disk, an image of its 512-byte blocks alone, or of an even number of 256-byte sectors, which
    ///  saves back to its file.
    /// </summary>
    /// <param name="place">The place for the disk.</param>
    /// <param name="path">The image's path.</param>
    /// <exception cref="InvalidDataException">The file is not whole blocks.</exception>
    internal static void Insert(IHardDiskSlot place, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        if (bytes.Length == 0 || bytes.Length % 512 != 0)
        {
            throw new InvalidDataException(
                $"{Path.GetFileName(full)} is not a hard disk's image, whole blocks of 512 bytes.");
        }

        MemoryBlockDevice disk = new(bytes, isReadOnly: false);
        BlockImageCodec? codec = BlockImageCodec.For(Path.GetExtension(full)) is { IsTwoImg: false } named
            ? named
            : BlockImageCodec.For("img");

        place.Insert(disk, full, codec?.Format ?? "IMG");
        MediaActions.Register(disk, full, codec, bytes);
    }

    /// <summary>
    ///  Does a <c>retro/media</c> action on a hard disk's place.
    /// </summary>
    /// <param name="place">The place.</param>
    /// <param name="action"><c>insert</c>, <c>eject</c> or <c>writeProtect</c>.</param>
    /// <param name="args">The action's arguments.</param>
    /// <returns>Whether the action is one of these.</returns>
    /// <exception cref="ArgumentException">An argument is missing.</exception>
    internal static bool Act(IHardDiskSlot place, string action, JsonObject args)
    {
        switch (action)
        {
            case "insert":
                Insert(place, args.String("path") ?? throw new ArgumentException("path is required."));
                return true;
            case "eject":
                place.Eject();
                return true;
            case "writeProtect":
                place.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

                return true;
            default:
                return false;
        }
    }

    /// <summary>
    ///  Says what is in the hard disks' places, for a <c>retro/media</c> answer.
    /// </summary>
    /// <param name="places">The places.</param>
    /// <returns>The state of each.</returns>
    internal static JsonArray State(IEnumerable<IDevice> places) =>
        places.Select((disk, number) => new JsonObject
        {
            ["drive"] = number,
            ["path"] = disk.Media?.Label,
            ["mounted"] = disk.Media is not null
        }).ToJsonArray();
}
