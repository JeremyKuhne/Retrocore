// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A floppy as an array of its sectors, each track's numbered from 1 on one side, or on each of two.
/// </summary>
internal static class NumberedSectors
{
    /// <summary>
    ///  Reads a disk's sectors.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="tracks">The tracks to read.</param>
    /// <param name="perTrack">The sectors on each.</param>
    /// <param name="size">A sector's bytes.</param>
    /// <param name="sides">The sides that a track's sectors are on, one side's after the other's.</param>
    /// <returns>The bytes, and the places of the sectors that the disk lacks, which are zeros.</returns>
    internal static (byte[] Image, IReadOnlyList<int> Missing) Read(FloppyDisk disk, int tracks, int perTrack, int size, int sides = 1)
    {
        byte[] image = new byte[tracks * perTrack * size];
        List<int> missing = [];
        for (int index = 0; index < tracks * perTrack; index++)
        {
            if (Find(disk, index, perTrack, size, sides) is { } sector)
            {
                sector.Data.CopyTo(image.AsSpan(index * size));
            }
            else
            {
                missing.Add(index);
            }
        }

        return (image, missing);
    }

    /// <summary>
    ///  Writes a sector, with the mark it has.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="index">The sector's place.</param>
    /// <param name="perTrack">The sectors on each track.</param>
    /// <param name="contents">Its new bytes.</param>
    /// <param name="sides">The sides that a track's sectors are on.</param>
    /// <exception cref="InvalidDataException">The disk lacks the sector.</exception>
    internal static void Write(FloppyDisk disk, int index, int perTrack, ReadOnlySpan<byte> contents, int sides = 1)
    {
        FloppySector sector = Require(disk, index, perTrack, contents.Length, sides);
        disk.Write(sector, contents, sector.DataAddressMark);
    }

    /// <summary>
    ///  Changes the sectors as one array, and writes those that differ.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="image">The sectors as they are.</param>
    /// <param name="perTrack">The sectors on each track.</param>
    /// <param name="size">A sector's bytes.</param>
    /// <param name="change">Changes them. It is given what says whether a sector's checksum was bad.</param>
    /// <param name="sides">The sides that a track's sectors are on.</param>
    /// <exception cref="InvalidDataException">The disk lacks a sector.</exception>
    internal static void Change(
        FloppyDisk disk,
        byte[] image,
        int perTrack,
        int size,
        Action<byte[], Func<int, bool>> change,
        int sides = 1)
    {
        FloppySector[] all = [.. Enumerable.Range(0, image.Length / size).Select(index => Require(disk, index, perTrack, size, sides))];
        byte[] changed = [.. image];
        change(changed, index => all[index].CrcError);
        for (int index = 0; index < all.Length; index++)
        {
            ReadOnlySpan<byte> data = changed.AsSpan(index * size, size);
            if (!all[index].Data.SequenceEqual(data))
            {
                disk.Write(all[index], data, all[index].DataAddressMark);
            }
        }
    }

    private static FloppySector Require(FloppyDisk disk, int index, int perTrack, int size, int sides) =>
        Find(disk, index, perTrack, size, sides)
            ?? throw new InvalidDataException($"The disk has no sector {(index % perTrack) + 1} on track {index / perTrack}.");

    private static FloppySector? Find(FloppyDisk disk, int index, int perTrack, int size, int sides)
    {
        (int track, int sector) = Math.DivRem(index, perTrack);
        (int side, int number) = Math.DivRem(sector, perTrack / sides);
        return track < disk.Cylinders
            ? disk.Track(track, side).FirstOrDefault(found => found.Sector == number + 1 && found.Data.Length == size)
            : null;
    }
}
