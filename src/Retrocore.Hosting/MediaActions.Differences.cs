// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using Retrocore.Media.Altair;
using Retrocore.Media.NorthStar;
using Retrocore.Media.Sinclair;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// What a disk changed since its image: the sectors or blocks it differs from the file in, worked out on a drive's own
// request, as it encodes the disk and reads the file.
internal static partial class MediaActions
{
    // How many runs of changed units a summary names before it says how many more.
    private const int SummaryRuns = 4;

    /// <summary>
    ///  Works out what a drive's disk changed against its image, by the image's own unit: the sectors of a
    ///  <c>.dsk</c> or <c>.d13</c>, JV1, JVC or VDK on their tracks, those of a <c>.mdr</c>, or the blocks of a block image, 2MG or
    ///  <c>.ddp</c>.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>
    ///  <c>{ unit, count, summary }</c>, such as <c>sector</c>, 14 and <c>tracks 17-18</c>; or null for a disk with no
    ///  image, an image that cannot be read or has changed since the disk matched it, a format with no fixed units
    ///  (WOZ, DMK, JV3), or a JVC whose geometry (its header, or the sides an OS-9 disk gives) is not the disk's.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   The host keeps the revision the disk matched, not its bytes, so once the file has changed nothing tells the
    ///   machine's changes from the file's.
    ///  </para>
    /// </remarks>
    internal static JsonObject? Differences(IDevice device)
    {
        if (device is not IMediumSlot { Medium: { } disk } || Source(disk) is not { Codec: { } codec } source)
        {
            return null;
        }

        byte[] file;
        try
        {
            file = File.ReadAllBytes(source.Path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }

        if (!source.Baseline.SameAs(FileRevision.Of(source.Path, file))) { return null; }
        byte[] encoded = codec.Encode(disk.Snapshot()).Bytes;

        // A 2MG's blocks are compared, not its header or the comment and creator data after them.
        if (codec is BlockImageCodec { IsTwoImg: true })
        {
            if (Blocks(encoded) is not { } mine || Blocks(file) is not { } theirs) { return null; }
            encoded = mine;
            file = theirs;
        }

        return Layout(codec, encoded, file) is not { } layout ? null : Compare(layout, encoded, file);
    }

    // The unit an image's format writes the disk in: its size, how many make a track (0 for units without tracks), and where they
    // start in the disk's encoding and in the file.
    private static (string Unit, int Size, int PerTrack, int Encoded, int File)? Layout(IImageCodec codec, byte[] encoded, byte[] file)
    {
        if (codec is SectorImageCodec apple) { return ("sector", 256, apple.SectorsPerTrack, 0, 0); }
        if (codec is BlockImageCodec) { return ("block", 512, 0, 0, 0); }
        if (codec is AdamDataPackCodec) { return ("block", AdamDataPack.BlockSize, 0, 0, 0); }
        if (codec is MicrodriveCartridgeCodec) { return ("sector", MicrodriveCartridge.SectorSize, 0, 0, 0); }
        if (codec is AltairDiskCodec)
        {
            return AltairDiskLayout.Find(encoded.Length) is { } altair
                ? ("sector", AltairDisk.SectorBytes, altair.SectorsPerTrack, 0, 0)
                : null;
        }

        if (codec is NorthStarDiskCodec)
        {
            if (encoded.Length != file.Length) { return null; }
            return encoded.Length == NorthStarDisk.DoubleDensityImageBytes
                ? ("sector", NorthStarDisk.DoubleDensitySectorBytes, NorthStarDisk.SectorsPerTrack, 0, 0)
                : ("sector", NorthStarDisk.SectorBytes, NorthStarDisk.SectorsPerTrack, 0, 0);
        }

        if (codec is HeliosDiskCodec)
        {
            return null;
        }

        if (codec is DiabloPackCodec)
        {
            return ("sector", DiabloPack.ImageSectorWords * 2, DiabloPack.Sectors * DiabloPack.Heads, 0, 0);
        }

        if (codec is TridentPackCodec)
        {
            return TridentModel.ForImage(encoded.Length) is { } trident
                ? ("sector", TridentPack.ImageSectorWords * 2, TridentModel.Sectors * trident.Heads, 0, 0)
                : null;
        }

        if (codec.Format == "JV1") { return ("sector", Jv1Format.SectorSize, Jv1Format.SectorsPerTrack, 0, 0); }
        if (codec.Format == VdkFormat.Name && codec is FloppyImageCodec)
        {
            // The file's tracks are the disk's when their headers match, which give the tracks and sides.
            ReadOnlySpan<byte> vdk = VdkFormat.Header(encoded);
            return VdkFormat.IsVdk(file) && vdk.SequenceEqual(VdkFormat.Header(file))
                ? ("sector", JvcFormat.SectorSize, JvcFormat.SectorsPerTrack * VdkFormat.Sides(vdk), vdk.Length, vdk.Length)
                : null;
        }

        if (codec.Format != "JVC" || codec is not FloppyImageCodec) { return null; }
        // The header gives the geometry, or an OS-9 disk's first sector its sides, so a file whose geometry is not the
        // disk's has its sectors elsewhere.
        ReadOnlySpan<byte> header = JvcFormat.Header(encoded);
        if (!header.SequenceEqual(JvcFormat.Header(file))) { return null; }
        int sides = JvcFormat.Sides(encoded);
        if (sides != JvcFormat.Sides(file)) { return null; }
        int sectors = header.Length > 0 ? header[0] : JvcFormat.SectorsPerTrack;
        int size = 128 << (header.Length > 2 ? header[2] : 1);
        return ("sector", size, sectors * sides, header.Length, header.Length);
    }

    // A 2MG's blocks, or null for a file that is not a 2MG this reads.
    private static byte[]? Blocks(byte[] image)
    {
        if (!TwoImgContainer.IsTwoImg(image)) { return null; }
        try
        {
            TwoImgContainer.Read(image, out ReadOnlySpan<byte> blocks, out _);
            return blocks.ToArray();
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    // Compares the disk's units with the file's, a unit the file lacks counting as changed.
    private static JsonObject Compare((string Unit, int Size, int PerTrack, int Encoded, int File) layout, byte[] encoded, byte[] file)
    {
        int units = Math.Max(encoded.Length - layout.Encoded, file.Length - layout.File) / layout.Size;
        List<int> changed = [];
        for (int unit = 0; unit < units; unit++)
        {
            ReadOnlySpan<byte> mine = Unit(encoded, layout.Encoded + (unit * layout.Size), layout.Size);
            ReadOnlySpan<byte> theirs = Unit(file, layout.File + (unit * layout.Size), layout.Size);
            if (!mine.SequenceEqual(theirs)) { changed.Add(unit); }
        }

        // Units are summed up by their tracks, those without tracks by themselves.
        List<int> named = layout.PerTrack == 0 ? changed : [.. changed.Select(unit => unit / layout.PerTrack).Distinct()];
        string noun = layout.PerTrack == 0 ? layout.Unit : "track";
        return new JsonObject
        {
            ["unit"] = layout.Unit,
            ["count"] = changed.Count,
            ["summary"] = changed.Count == 0 ? "" : $"{noun}{(named.Count == 1 ? "" : "s")} {Runs(named)}",
        };
    }

    // A unit's bytes, empty past the end.
    private static ReadOnlySpan<byte> Unit(byte[] image, int offset, int size) =>
        offset >= image.Length ? [] : image.AsSpan(offset, Math.Min(size, image.Length - offset));

    // Numbers as runs, such as 3, 17-18, 40 and 2 more.
    private static string Runs(List<int> numbers)
    {
        List<(int First, int Last)> runs = [];
        foreach (int number in numbers)
        {
            if (runs.Count > 0 && runs[^1].Last == number - 1)
            {
                runs[^1] = (runs[^1].First, number);
            }
            else
            {
                runs.Add((number, number));
            }
        }

        string named = string.Join(", ", runs.Take(SummaryRuns).Select(run => run.First == run.Last ? $"{run.First}" : $"{run.First}-{run.Last}"));
        return runs.Count > SummaryRuns ? $"{named} and {runs.Count - SummaryRuns} more" : named;
    }
}
