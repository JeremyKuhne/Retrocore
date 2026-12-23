// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Tpdd;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Tandy Portable Disk Drive's disk as volumes, one for each of its banks.
/// </summary>
internal static class TpddVolumes
{
    /// <summary>
    ///  Gets whether an image is the size of a disk of either drive.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsImage(int length) =>
        length == TpddDisk.SectorsFor(TpddModel.Tpdd1) * TpddDisk.RecordSize
            || length == TpddDisk.SectorsFor(TpddModel.Tpdd2) * TpddDisk.RecordSize;

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The volumes: one, or two for the Portable Disk Drive 2, whose banks share the disk's sectors.</returns>
    internal static IReadOnlyList<IMediaVolume> Read(ReadOnlySpan<byte> image)
    {
        byte[] disk = image.ToArray();
        TpddDirectory directory = new(TpddDisk.Load(disk));
        List<IMediaVolume> volumes = [];
        for (int bank = 0; bank < directory.Banks; bank++)
        {
            FlatVolume volume = new(
                "Portable Disk Drive",
                directory.Banks == 1 ? "" : $"Bank {bank}",
                directory.IsFormatted
                    ? new(directory.Room(), directory.Disk.SectorCount - directory.Banks, TpddDisk.SectorSize, "sectors")
                    : null)
            {
                Listing = TpddFiles.Padded
            };

            volumes.Add(new TpddFiles(volume, disk, bank));

            // What is in the directory's place on a disk written by sector, as some programs' own are, is no list of files.
            if (!directory.IsFormatted)
            {
                volume.Report("The disk has no directory. It was not formatted for files, or was written by sector.");
                continue;
            }

            foreach ((TpddEntry entry, byte[] contents) in directory.Files(bank))
            {
                bool whole = contents.Length == entry.Size;
                volume.Add(
                    new(
                        entry.Text,
                        entry.Text,
                        "",
                        entry.Size,
                        Sectors: (entry.Size + TpddDisk.SectorSize - 1) / TpddDisk.SectorSize,
                        TypeCode: entry.Attribute,
                        Problem: whole ? null : $"Only {contents.Length} of its {entry.Size} bytes have sectors on the disk."),
                    whole ? contents : null,
                    // The Model 100 pads a name to six characters before its extension.
                    Unpadded(entry.Text));
            }
        }

        return volumes;
    }

    /// <summary>
    ///  Makes a new disk.
    /// </summary>
    /// <param name="model">The drive it is for.</param>
    /// <returns>The image.</returns>
    internal static byte[] Create(TpddModel model) => TpddDisk.Create(model).ToImage();

    private static string Unpadded(string name)
    {
        int dot = name.LastIndexOf('.');
        return dot < 0 ? name : $"{name[..dot].TrimEnd(' ')}{name[dot..]}";
    }
}
