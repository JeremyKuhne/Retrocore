// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  A disk that MS-DOS's FORMAT makes: its sectors, and how its file system lies in them.
/// </summary>
/// <param name="Disk">The disk's cylinders, sides and sectors to a track.</param>
/// <param name="Media">The byte that its file allocation table starts with, which says the kind of disk.</param>
/// <param name="ClusterSectors">The sectors in a cluster.</param>
/// <param name="RootEntries">The entries in the root directory.</param>
/// <param name="TableSectors">The sectors of one of its two tables.</param>
/// <remarks>
///  <para>
///   From Microsoft's article Q75131, "Standard Floppy Disk Formats Supported by MS-DOS".
///  </para>
/// </remarks>
internal sealed record PcDiskShape(StGeometry Disk, byte Media, int ClusterSectors, int RootEntries, int TableSectors)
{
    /// <summary>
    ///  Gets the disks, the smallest first, without the 2.88 MB one, which needs a drive of another recording density.
    /// </summary>
    internal static IReadOnlyList<PcDiskShape> All { get; } =
    [
        new(new(40, Sides: 1, 8), 0xFE, 1, 64, 1),
        new(new(40, Sides: 1, 9), 0xFC, 1, 64, 2),
        new(new(40, Sides: 2, 8), 0xFF, 2, 112, 1),
        new(new(40, Sides: 2, 9), 0xFD, 2, 112, 2),
        new(new(80, Sides: 2, 9), 0xF9, 2, 112, 3),
        new(new(80, Sides: 2, 15), 0xF9, 1, 224, 7),
        new(new(80, Sides: 2, 18), 0xF0, 1, 224, 9)
    ];

    /// <summary>
    ///  Finds the shape of a 40-track disk whose boot sector doesn't give one, as MS-DOS 1's doesn't: by the first byte
    ///  of its tables and its length.
    /// </summary>
    /// <param name="image">The disk's sectors.</param>
    /// <returns>The shape, or null when the disk has no such tables.</returns>
    internal static PcDiskShape? OfTables(ReadOnlySpan<byte> image)
    {
        foreach (PcDiskShape shape in All)
        {
            if (shape.Disk.Cylinders != 40 || shape.Disk.Length != image.Length) { continue; }
            ReadOnlySpan<byte> start = [shape.Media, 0xFF, 0xFF];
            return image[StGeometry.SectorSize..].StartsWith(start)
                && image[((1 + shape.TableSectors) * StGeometry.SectorSize)..].StartsWith(start) ? shape : null;
        }

        return null;
    }
}
