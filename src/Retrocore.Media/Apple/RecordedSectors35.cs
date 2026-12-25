// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  The sectors that read from a <see cref="RecordedDisk35"/>'s tracks, and what writes changed ones back in their places.
/// </summary>
/// <remarks>
///  <para>
///   Only the data fields of changed sectors are written, over the old ones, so everything else on the disk stays as it
///   is: the address fields, the gaps and the other sectors.
///  </para>
/// </remarks>
public sealed class RecordedSectors35
{
    private const int SectorSize = DiskCopyImage.SectorSize;
    private const int TagSize = DiskCopyImage.TagSize;
    private const int MfmSectors = 18;
    private const int CellsPerSecond = 500_000;
    private const int SingleSidedCellsPerSecond = 489_600;

    private RecordedSectors35(RecordedDisk35 disk)
    {
        IsMfm = disk.IsMfm;
        Sides = disk.Sides;
        int sectors = Disk35Disk.BlocksOf(disk.Format);
        Found = new bool[sectors];
        Data = new byte[sectors * SectorSize];
        Tags = IsMfm ? [] : new byte[sectors * TagSize];
    }

    /// <summary>
    ///  Gets every sector's data in the order of their blocks, with zeros for one that did not read.
    /// </summary>
    public byte[] Data { get; private set; }

    /// <summary>
    ///  Gets every sector's tags, or nothing for an MFM disk, which has none.
    /// </summary>
    public byte[] Tags { get; private set; }

    /// <summary>
    ///  Gets whether each sector read.
    /// </summary>
    public bool[] Found { get; }

    /// <summary>
    ///  Gets how many sectors read.
    /// </summary>
    public int Count => Found.Count(found => found);

    /// <summary>
    ///  Gets the format byte that the sectors' address fields have, or the Macintosh's when none read.
    /// </summary>
    public byte FormatByte { get; private set; }

    private bool IsMfm { get; }

    private int Sides { get; }

    /// <summary>
    ///  Reads a disk's sectors.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The sectors.</returns>
    public static RecordedSectors35 Read(RecordedDisk35 disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        RecordedSectors35 sectors = new(disk);
        if (disk.IsMfm) { sectors.ReadMfm(disk); }
        else { sectors.ReadGcr(disk); }
        return sectors;
    }

    private void ReadMfm(RecordedDisk35 disk)
    {
        Disk35Disk blocks = Disk35Disk.Blank(disk.Format);
        for (int place = 0; place < DiskCopyImage.Tracks * 2; place++)
        {
            if (disk.Track(place / 2, place % 2)?.Bits(disk.CellTicks) is not { } bits) { continue; }
            Mark(place * MfmSectors, Mfm35Track.FindSectors(bits.Bits, bits.BitCount, blocks, place / 2, place % 2, places: null));
        }

        Data = blocks.ToImage();
    }

    private void ReadGcr(RecordedDisk35 disk)
    {
        FormatByte = DiskCopyImage.MacintoshFormat(Sides);
        DiskCopyImage image = DiskCopyImage.Create("", Data, [], FormatByte);
        bool isFormatKnown = false;
        List<GcrSectorPlace> places = [];
        for (int block = 0; block < Found.Length;)
        {
            (int track, int side, _) = Locate(block);
            int sectors = SectorsOn(track);
            if (disk.Track(track, side)?.Bits(disk.CellTicks) is { } bits)
            {
                places.Clear();
                Mark(block, SonyGcrTrack.FindSectors(bits.Bits, bits.BitCount, image, track, side, places));
                if (!isFormatKnown && places.Count != 0)
                {
                    FormatByte = places[0].Format;
                    isFormatKnown = true;
                }
            }

            block += sectors;
        }

        Data = image.Data.ToArray();
        Tags = image.Tags.ToArray();
    }

    private void Mark(int block, uint sectors)
    {
        for (; sectors != 0; sectors >>= 1, block++) { Found[block] |= (sectors & 1) != 0; }
    }

    private int SectorsOn(int track) => IsMfm ? MfmSectors : DiskCopyImage.SectorsOnTrack(track);

    /// <summary>
    ///  Gets where a block is on the disk.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <returns>
    ///  Its track, side and sector. An MFM disk's sectors are counted from 0 here, and from 1 on the disk.
    /// </returns>
    public (int Track, int Side, int Sector) Locate(int block)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(block);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(block, Found.Length);
        for (int track = 0; ; track++)
        {
            int sectors = SectorsOn(track);
            if (block < sectors * Sides) { return (track, block / sectors, block % sectors); }
            block -= sectors * Sides;
        }
    }

    /// <summary>
    ///  Says which sectors did not read.
    /// </summary>
    /// <returns>A sentence for each side of a track that lacks any.</returns>
    public IReadOnlyList<string> Unread()
    {
        List<string> unread = [];
        for (int block = 0; block < Found.Length;)
        {
            (int track, int side, _) = Locate(block);
            int sectors = SectorsOn(track);
            int[] lost = [.. Enumerable.Range(0, sectors).Where(sector => !Found[block + sector])];
            block += sectors;
            if (lost.Length == 0) { continue; }
            string place = $"Track {track}{(Sides == 2 ? $", side {side}" : "")}";
            int first = IsMfm ? 1 : 0;
            unread.Add(lost.Length == sectors
                ? $"{place} has no sectors that read."
                : $"{place}, sector{(lost.Length == 1 ? "" : "s")} {string.Join(", ", lost.Select(sector => sector + first))} did not read.");
        }

        return unread;
    }

    /// <summary>
    ///  Says what an image of the sectors lacks of the disk.
    /// </summary>
    /// <param name="format">The image's format.</param>
    /// <param name="keepsTags">Whether it holds the sectors' tags.</param>
    /// <returns>What was lost, and what the image never holds.</returns>
    internal (IReadOnlyList<string> Losses, IReadOnlyList<string> Notes) Lacks(string format, bool keepsTags) => (
        Unread(),
        keepsTags || !Tags.AsSpan().ContainsAnyExcept((byte)0) ? [] : [$"{format} does not keep the sectors' tags."]);

    /// <summary>
    ///  Gets a 400K or 800K disk's sectors with their tags.
    /// </summary>
    /// <param name="name">The disk's name.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="ArgumentException">The disk is an MFM one, which has no tags.</exception>
    public DiskCopyImage ToDiskCopy(string name = "") => DiskCopyImage.Create(name, Data, Tags, FormatByte);

    /// <summary>
    ///  Writes changed sectors into a WOZ or MOOF image.
    /// </summary>
    /// <param name="image">The image, which <see cref="RecordedDisk35.Load"/> reads.</param>
    /// <param name="before">The disk's blocks, as <see cref="Data"/> gives them.</param>
    /// <param name="after">The changed blocks.</param>
    /// <param name="tags">The changed tags, or nothing to leave them all as they are.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">A changed sector is not one that can be written over.</exception>
    /// <exception cref="IOException">The image is write-protected.</exception>
    internal static byte[] Replace(byte[] image, ReadOnlySpan<byte> before, ReadOnlySpan<byte> after, ReadOnlySpan<byte> tags = default)
    {
        RecordedDisk35 disk = RecordedDisk35.Load(image, writable: true);
        string name = disk.IsMoof ? "MOOF" : "WOZ";
        if (disk.IsWriteProtected)
        {
            throw new IOException($"The {name} image is write-protected, so it is not changed.");
        }

        RecordedSectors35 old = Read(disk);
        if (tags.IsEmpty) { tags = old.Tags; }
        for (int block = 0; block < old.Found.Length;)
        {
            (int track, int side, _) = old.Locate(block);
            int sectors = old.SectorsOn(track);
            uint changed = 0;
            for (int sector = 0; sector < sectors; sector++)
            {
                int at = block + sector;
                Range data = (at * SectorSize)..((at + 1) * SectorSize);
                bool isSame = before[data].SequenceEqual(after[data])
                    && (disk.IsMfm || old.Tags.AsSpan(at * TagSize, TagSize).SequenceEqual(tags.Slice(at * TagSize, TagSize)));

                if (isSame) { continue; }
                changed |= 1u << sector;
                if (old.Found[at]) { continue; }
                throw new InvalidDataException(
                    $"Track {track}, side {side}, sector {sector + (disk.IsMfm ? 1 : 0)} does not read, so it cannot be written, and the {name} image is not changed.");
            }

            if (changed != 0) { old.WriteTrack(disk, block, changed, after, tags); }
            block += sectors;
        }

        RecordedSectors35 written = Read(disk);
        return written.Data.AsSpan().SequenceEqual(after) && written.Tags.AsSpan().SequenceEqual(tags)
            ? disk.ToImage()
            : throw new InvalidDataException($"The {name} image's tracks do not read back as they were written, so it is not changed.");
    }

    // Writes over the changed sectors of the side of the track that a block starts.
    private void WriteTrack(RecordedDisk35 disk, int block, uint changed, ReadOnlySpan<byte> data, ReadOnlySpan<byte> tags)
    {
        (int track, int side, _) = Locate(block);
        if (disk.Track(track, side) is not { IsFlux: false } recorded)
        {
            throw new InvalidDataException($"Track {track}, side {side} is kept as the times of its transitions, not bits, so its sectors are not written over.");
        }

        int bitCount = recorded.Cells.BitCount;
        byte[] bits = recorded.Cells.Bits.ToArray();
        if (IsMfm)
        {
            List<(int Sector, int Start)> fields = [];
            Mfm35Track.FindSectors(bits, bitCount, Disk35Disk.Blank(disk.Format), track, side, fields);
            foreach ((int sector, int start) in fields)
            {
                if ((changed & (1u << sector)) == 0) { continue; }
                Mfm35Track.WriteData(bits, bitCount, start, data.Slice((block + sector) * SectorSize, SectorSize));
            }
        }
        else
        {
            List<GcrSectorPlace> places = [];
            SonyGcrTrack.FindSectors(bits, bitCount, DiskCopyImage.Create("", Data, [], FormatByte), track, side, places);
            Span<byte> nibbles = stackalloc byte[SonyGcrTrack.DataNibbles];
            foreach (GcrSectorPlace place in places)
            {
                if ((changed & (1u << place.Sector)) == 0) { continue; }
                if (!place.IsWhole)
                {
                    throw new InvalidDataException($"The data of track {track}, side {side}, sector {place.Sector} has bits between its nibbles, so it cannot be written over, and the image is not changed.");
                }

                int at = block + place.Sector;
                SonyGcrTrack.EncodeData(tags.Slice(at * TagSize, TagSize), data.Slice(at * SectorSize, SectorSize), nibbles);
                for (int bit = 0; bit < nibbles.Length * 8; bit++)
                {
                    int to = (place.Start + bit) % bitCount;
                    byte mask = (byte)(0x80 >> (to & 7));
                    bool isSet = (nibbles[bit >> 3] & (0x80 >> (bit & 7))) != 0;
                    bits[to >> 3] = isSet ? (byte)(bits[to >> 3] | mask) : (byte)(bits[to >> 3] & ~mask);
                }
            }
        }

        disk.SetTrack(track, side, bits, bitCount);
    }

    /// <summary>
    ///  Records a 400K or 800K disk's sectors on tracks, as a formatted disk has them.
    /// </summary>
    /// <param name="sectors">The sectors, with their tags.</param>
    /// <param name="isMoof">Whether to make a MOOF's disk, rather than a WOZ's.</param>
    /// <returns>The disk, with the sectors' lock.</returns>
    public static RecordedDisk35 Record(DiskCopyImage sectors, bool isMoof)
    {
        ArgumentNullException.ThrowIfNull(sectors);
        RecordedDisk35 disk = RecordedDisk35.Blank(sectors.Sides == 1 ? Disk35Format.Gcr400 : Disk35Format.Gcr800, isMoof);
        for (int track = 0; track < DiskCopyImage.Tracks; track++)
        {
            // The 400K drive's bits are a little longer than the 800K's (SonyDrive).
            int bits = (sectors.Sides == 1 ? SingleSidedCellsPerSecond : CellsPerSecond) * 60 / SonyGcrTrack.SpeedOn(track);
            for (int side = 0; side < sectors.Sides; side++)
            {
                disk.SetTrack(track, side, SonyGcrTrack.Build(sectors, track, side, bits, spread: true), bits);
            }
        }

        return Finished(disk, sectors.IsWriteProtected);
    }

    /// <summary>
    ///  Records a disk's blocks on tracks, as a formatted disk has them.
    /// </summary>
    /// <param name="blocks">The disk.</param>
    /// <param name="isMoof">Whether to make a MOOF's disk, rather than a WOZ's.</param>
    /// <returns>The disk, with the blocks' lock.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk is a 720K one, which neither image has a kind for, or a 1440K one that is to be a WOZ's.
    /// </exception>
    public static RecordedDisk35 Record(Disk35Disk blocks, bool isMoof)
    {
        ArgumentNullException.ThrowIfNull(blocks);
        if (!blocks.IsMfm)
        {
            // The byte says the interleave, 2:1 here, and the sides, whichever machine the disk is for.
            DiskCopyImage sectors = DiskCopyImage.Create("", blocks.ToImage(), [], DiskCopyImage.MacintoshFormat(blocks.Sides));
            sectors.IsWriteProtected = blocks.IsWriteProtected;
            return Record(sectors, isMoof);
        }

        RecordedDisk35 disk = RecordedDisk35.Blank(blocks.Format, isMoof);
        int bits = Mfm35Track.BitsOn(blocks.Format);
        for (int place = 0; place < DiskCopyImage.Tracks * 2; place++)
        {
            disk.SetTrack(place / 2, place % 2, Mfm35Track.Build(blocks, place / 2, place % 2), bits);
        }

        return Finished(disk, blocks.IsWriteProtected);
    }

    private static RecordedDisk35 Finished(RecordedDisk35 disk, bool isWriteProtected)
    {
        disk.IsWriteProtected = isWriteProtected;
        disk.MarkSaved();
        return disk;
    }
}
