// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Makes the image of a floppy disk whose sectors change, from the image it was read from.
/// </summary>
internal static class FloppyChanges
{
    /// <summary>
    ///  Gets whether Retrocore changes images of a format. A Teledisk, flux, STX or IPF image is only read.
    /// </summary>
    /// <param name="format">The format, as <see cref="MediaReading.Format"/> gives it.</param>
    /// <returns>Whether it does.</returns>
    internal static bool Takes(string format) =>
        format is "DMK" or "JV1" or "JV3" or "JVC" or "IMD" or VdkFormat.Name or MsaFormat.Name or HfeFormat.Name or CpcDskFormat.Name;

    /// <summary>
    ///  Changes a disk's sectors, keeping everything else in its image.
    /// </summary>
    /// <param name="image">The image, which is not changed.</param>
    /// <param name="format">Its format, one that <see cref="Takes"/> has.</param>
    /// <param name="change">Writes the sectors.</param>
    /// <param name="mends">
    ///  Whether a sector with a bad checksum may be written, which makes it a good one: only when all of its bytes are given.
    /// </param>
    /// <returns>The new image.</returns>
    /// <exception cref="IOException">The image says that its disk is locked.</exception>
    /// <exception cref="InvalidDataException">The image cannot be written with only the change.</exception>
    internal static byte[] Make(byte[] image, string format, Action<FloppyDisk> change, bool mends = false)
    {
        FloppyDisk disk = Read(image, format);
        if (disk.IsWriteProtected) { throw new IOException($"The {format} image is locked, so it is not changed."); }

        // These have no way to write a sector in place, so the whole image is made again, and must come out the same.
        // An MSA is made again too, but its tracks can be packed in other ways than here, so its sectors alone are compared.
        bool whole = format is "JV1" or "JVC" or "IMD" or VdkFormat.Name;
        if (whole && !Encode(disk, image, format).AsSpan().SequenceEqual(image))
        {
            throw new InvalidDataException($"The {format} image has something that Retrocore would not write back, so it is not changed.");
        }

        // A write would mark a sector with a bad checksum good, though what was read from it, such as a table, may not be.
        List<(int Cylinder, int Side, FloppySector Sector)> bad = mends ? [] : [.. Sectors(disk).Where(sector => sector.Sector.CrcError)];
        change(disk);
        foreach ((int cylinder, int side, FloppySector sector) in bad.Where(sector => !sector.Sector.CrcError))
        {
            throw new InvalidDataException($"The change needs sector {sector.Sector} of track {cylinder}, side {side}, which has a bad checksum, so it is not made.");
        }

        // It reads what it wrote itself.
        if (format == HfeFormat.Name) { return HfeFormat.Patch(disk, image); }

        byte[] changed = format switch
        {
            "DMK" => DmkFormat.Patch(disk, image, mends),
            "JV3" => Jv3Format.Patch(disk, image, mends),
            CpcDskFormat.Name => CpcDskFormat.Patch(disk, image),
            _ => Encode(disk, image, format)
        };

        return Same(disk, Read(changed, format))
            ? changed
            : throw new InvalidDataException($"The change does not read back from the {format} image, so it is not made.");
    }

    /// <summary>
    ///  Reads an image whose format <see cref="Takes"/> has.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="format">Its format.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not in the format.</exception>
    internal static FloppyDisk Read(byte[] image, string format) => format switch
    {
        "DMK" => DmkFormat.Read(image),
        "JV1" => Jv1Format.Read(image),
        "JV3" => Jv3Format.Read(image),
        "JVC" => JvcFormat.Read(image),
        "IMD" => ImdFormat.Read(image),
        VdkFormat.Name => VdkFormat.Read(image),
        HfeFormat.Name => HfeFormat.Read(image),
        MsaFormat.Name => MsaFormat.Read(image),
        CpcDskFormat.Name => CpcDskFormat.Read(image),
        _ => throw new ArgumentException($"Retrocore does not change {format} images.", nameof(format))
    };

    private static byte[] Encode(FloppyDisk disk, byte[] image, string format)
    {
        EncodedImage encoded = format switch
        {
            "JV1" => Jv1Format.Encode(disk),
            "JVC" => JvcFormat.Encode(disk, JvcFormat.Header(image)),
            VdkFormat.Name => VdkFormat.Encode(disk, VdkFormat.Header(image)),
            MsaFormat.Name => MsaFormat.Encode(disk),
            _ => ImdFormat.Encode(disk, ImdFormat.Layout(image))
        };

        return encoded.IsLossless
            ? encoded.Bytes
            : throw new InvalidDataException($"The {format} image does not hold all of its disk, so it is not changed. {encoded.Losses[0]}");
    }

    private static IEnumerable<(int Cylinder, int Side, FloppySector Sector)> Sectors(FloppyDisk disk) =>
        disk.Tracks().SelectMany(track => track.Sectors.Select(sector => (track.Cylinder, track.Side, sector)));

    private static bool Same(FloppyDisk left, FloppyDisk right) => Sectors(left)
        .SequenceEqual(
            Sectors(right),
            EqualityComparer<(int Cylinder, int Side, FloppySector Sector)>.Create(
                (one, other) => one.Cylinder == other.Cylinder
                    && one.Side == other.Side
                    && one.Sector.Sector == other.Sector.Sector
                    && one.Sector.DataAddressMark == other.Sector.DataAddressMark
                    && one.Sector.CrcError == other.Sector.CrcError
                    && one.Sector.Data.SequenceEqual(other.Sector.Data)));
}
