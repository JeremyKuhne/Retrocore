// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Acorn;
using Retrocore.Media.Adam;
using Retrocore.Media.Altair;
using Retrocore.Media.Alto;
using Retrocore.Media.Atari;
using Retrocore.Media.Chd;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Reads the sectors of each format of disk image, for <see cref="RawDisk"/>.
/// </summary>
internal static class RawDisks
{
    private const int AppleSectors = 16;
    private const int BlockSize = 512;

    /// <summary>
    ///  Reads an image's sectors.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="kind">Its extension, in capitals and without its dot.</param>
    /// <param name="format">Its format, as <see cref="MediaReading.Format"/> gives it.</param>
    /// <returns>The disk, which can have no sectors.</returns>
    /// <exception cref="InvalidDataException">The image does not read, or is not of a disk.</exception>
    internal static RawDisk Read(byte[] image, string kind, string format)
    {
        switch (format)
        {
            case "DOS order" or "ProDOS order":
                return Apple(format, image, format == "ProDOS order", changed => changed);
            case "D13":
                return Flat(format, image, Tracks(image.Length / (13 * DosDisk.SectorSize), 13, DosDisk.SectorSize), changed => changed);
            case "WOZ" or "MOOF" when RecordedDisk35.IsImage(image):
                return Recorded(format, RecordedDisk35.Load(image, writable: true), (before, changed, _) => RecordedSectors35.Replace(image, before, changed));
            case "WOZ":
                return Woz(format, WozDisk.Load(image), image);
            case NibImage.Name:
                return Woz(format, NibImage.Read(image), image: null);
            case "2MG":
                return TwoMg(image);
            case ChdImage.Name:
                return Blocks(format, ChdImage.Read(image), save: null);
            case ShrinkItArchive.Name:
                byte[] archived = ShrinkItArchive.ReadDisk(image);
                return archived.Length == DiskBlocks.DiskSize
                    ? Apple(format, archived, proDosOrder: true, save: null)
                    : Blocks(format, archived, save: null);

            case "DiskCopy 4.2":
                return Blocks(format, image[DiskCopyImage.HeaderSize..(DiskCopyImage.HeaderSize + DataLength(image))], changed => DiskCopyImage.Replace(image, changed));
            case MediaRecognizer.ProFile or MediaRecognizer.ProFileDiskCopy:
                // The Lisa moves a block's tags and data as one, the tags first.
                byte[] blocks = ProFileImage.ToRawImage(ProFileImage.Load(image));
                return Blocks(format, blocks, changed => ProFileImage.Replace(image, ProFileImage.LoadRaw(changed)), ProFileImage.RawBlockSize);
            case "D64":
                return D64Format.IsD64(image) ? Commodore(format, image, GcrDiskLayout.Dos2) : throw Size(format);
            case "D71":
                return D71Format.IsD71(image) ? Commodore(format, image, GcrDiskLayout.Drive1571) : throw Size(format);
            case "D67":
                return D67Format.IsD67(image) ? Commodore(format, image, GcrDiskLayout.Dos1) : throw Size(format);
            case D81Format.Name:
                return D81Format.IsD81(image) ? Commodore(format, image, Drive1581Layout.Disk) : throw Size(format);
            case "D80":
                return image.Length == Drive8050Layout.Drive8050.Size ? Commodore(format, image, Drive8050Layout.Drive8050) : throw Size(format);
            case "D82":
                return image.Length == Drive8050Layout.Drive8250.Size ? Commodore(format, image, Drive8050Layout.Drive8250) : throw Size(format);
            case "G64" or "G71":
                return Gcr(format, G64Format.Read(image), image);
            case NibFormat.Name or NbzFormat.Name:
                return Gcr(format, NibFormat.Read(image, out _), image: null);
            case "ATR" or "ATX" or "XFD":
                return Atari(image, format);
            case "DDP":
                return Blocks(format, image, changed => changed, EosDirectory.BlockSize);
            case "ADAM":
                return Floppy(format, image, () => AdamDiskFormat.Read(image), disk => AdamDiskFormat.Encode(disk).Bytes);
            case "PDD1" or "PDD2":
                return Portable(format, image);
            case "SSD" or "DSD":
                return Acorn(format, image);
            case AdfsDiskFormat.Name or AdfsDiskFormat.InterleavedName:
                return Floppy(
                    format,
                    image,
                    () => AdfsDiskFormat.Read(image, format),
                    disk => Cut(AdfsDiskFormat.Encode(disk, format).Bytes, image, kind));

            case AdfsVolumes.HardDisk:
                return Blocks(format, image, changed => changed, AdfsDiskFormat.SectorSize);
            case "DMK" or "JV1" or "JV3" or "JVC" or "IMD" or VdkFormat.Name or MsaFormat.Name or CpcDskFormat.Name:
                return Floppy(format, FloppyChanges.Read(image, format), change => FloppyChanges.Make(image, format, change, mends: true));
            case HfeFormat.Name:
                return Flux(format, image, change => FloppyChanges.Make(image, format, change, mends: true));
            case "TD0":
                return Floppy(format, TelediskFormat.Read(image), make: null);
            case "A2R" or ScpImage.Name or KryoFluxImage.Name:
                (WozDisk? diskII, RecordedDisk35? disk35) = AppleFlux.Read(image, format);
                if (diskII is not null) { return Woz(format, diskII, image: null); }
                if (disk35 is not null) { return Recorded(format, disk35, save: null); }
                if (CommodoreFlux.Read(image, format) is { } commodore) { return Gcr(format, commodore, image: null); }
                List<string> leftOut = [];
                return AtariFlux.Read(image, format, leftOut: leftOut) is { Tracks: { } atari }
                    ? Floppy(format, atari, make: null, leavesOut: leftOut.Count != 0)
                    : Flux(format, image, make: null);

            case StxFormat.Name:
                return Floppy(format, StxFormat.Read(image), make: null);
            case IpfFormat.Name:
                return Floppy(format, IpfFormat.Read(image), make: null);
            case StDiskFormat.Name:
                StGeometry geometry = StGeometry.Find(image) ?? throw new InvalidDataException("The image has no Atari ST disk's size.");
                return Floppy(format, image, () => geometry.Read(image), disk => geometry.Write(disk, new()));
            case PcDiskFormat.Name:
                StGeometry pc = PcDiskFormat.Find(image) ?? throw new InvalidDataException("The image has no IBM PC disk's size.");
                return Floppy(format, image, () => pc.Read(image), disk => pc.Write(disk, new()));
            case Ti99DiskFormat.Name:
                return Floppy(format, image, () => Ti99DiskFormat.Read(image), disk => Ti99DiskFormat.Encode(disk).Bytes);
            case Ti99HardVolume.FileSystemName:
                return Blocks(format, image, changed => changed, Ti99HardDisk.SectorSize, "sector");
            case "Altair 8-inch" or "Altair Minidisk":
                AltairDiskLayout altair = AltairDiskLayout.Find(image.Length) ?? throw Size("disk for the Altair");
                return Flat(format, image, Tracks(altair.Tracks, altair.SectorsPerTrack, AltairDisk.SectorBytes), changed => changed);
            case MediaRecognizer.Ibm3740Sectors:
                return Floppy(format, image, () => Ibm3740Format.Read(image), disk => Ibm3740Format.Encode(disk).Bytes);
            case "Kaypro sectors":
                return Floppy(format, image, () => KayproFormat.Read(image), disk => KayproFormat.Encode(disk).Bytes);
            case "Diablo 31" or "Diablo 44":
                return Alto(format, image, bytes => new DiabloPages(bytes));
            case "Trident T-80" or "Trident T-300":
                return Alto(format, image, TridentPages.Whole);
            case "ProDOS blocks" or "Macintosh blocks" or "Sectors" or FatVolumes.HardDisk or FatVolumes.PcHardDisk:
                return Blocks(format, image, changed => changed);
            case "CAS" or "WAV" or "T64" or "TAP" or "UEF":
                throw new InvalidDataException("The image is of a tape, which has no sectors.");
            default:
                return Read(image, kind, Guess(image, kind));
        }
    }

    // The format of an image that no file system reads in: what its extension says when it fits, or else what its size does.
    // Only the sizes that one format alone has are known without an extension.
    private static string Guess(byte[] image, string kind)
    {
        int length = image.Length;
        switch (kind)
        {
            case "CAS" or "WAV" or "T64" or "TAP" or "UEF":
                return kind;
            case "JV3" when Jv3Format.IsJv3(image):
            case "JV1" when length % (Jv1Format.SectorsPerTrack * Jv1Format.SectorSize) == 0:
            case "JVC" or "XFD" or "D13" or "SSD" or "DSD" when length != 0 && length % 128 == 0:
                return kind;
            case D81Format.Name when D81Format.IsD81(image):
                return kind;
            case "ST" when StGeometry.Find(image) is not null:
                return StDiskFormat.Name;
            case "IMG" or "IMA" when PcDiskFormat.IsImage(image):
                return PcDiskFormat.Name;
            case AdfsDiskFormat.InterleavedName when length == AdfsDiskFormat.LargestSectors * AdfsDiskFormat.SectorSize:
                return kind;
            case "PO" or "HDV" when IsApple(length):
                return "ProDOS order";
            case "DO" when IsApple(length):
                return "DOS order";
        }

        if (IsDmk(image)) { return "DMK"; }
        if (D71Format.IsD71(image)) { return "D71"; }
        if (D67Format.IsD67(image)) { return "D67"; }
        if (D64Format.IsD64(image)) { return "D64"; }
        if (length == Drive8050Layout.Drive8050.Size) { return "D80"; }
        if (length == Drive8050Layout.Drive8250.Size) { return "D82"; }
        if (TpddVolumes.IsImage(length)) { return TpddDisk.Load(image).Model == TpddModel.Tpdd1 ? "PDD1" : "PDD2"; }
        if (AltairDiskLayout.EightInch.IsImage(length)) { return "Altair 8-inch"; }

        // With its trailer, a Minidisk's image is whole 256-byte sectors too, so it needs its extension.
        if (length == AltairDiskLayout.Minidisk.ImageBytes || (kind == "DSK" && AltairDiskLayout.Minidisk.IsImage(length)))
        {
            return "Altair Minidisk";
        }

        if (DiabloPages.IsPack(length)) { return new DiabloPages(image).Format; }
        if (TridentPages.IsPack(length)) { return TridentPages.Whole(image).Format; }
        if (length == DiskBlocks.DiskSize) { return "DOS order"; }
        if (kind != "XFD" && Ibm3740Format.IsImage(length)) { return MediaRecognizer.Ibm3740Sectors; }
        if (length == AdamDiskFormat.SingleSidedLength) { return "ADAM"; }
        if (length == JvcFormat.Tracks * JvcFormat.SectorsPerTrack * JvcFormat.SectorSize) { return "JVC"; }
        if (length == KayproFormat.SingleSidedLength) { return "Kaypro sectors"; }
        if (kind == "DSK" && length is 92160 or 184320) { return Ti99DiskFormat.Name; }
        return length != 0 && length % BlockSize == 0
            ? "Sectors"
            : throw new InvalidDataException("Retrocore does not know this image's format, and it is not whole sectors.");
    }

    // The header alone could be another disk's first sector, so a sector must read too.
    private static bool IsDmk(byte[] image) =>
        DmkFormat.IsDmk(image) && DmkFormat.ImageLength(image) == image.Length && DmkFormat.Read(image).Tracks().Any();

    private static bool IsApple(int length)
    {
        const int Track = AppleSectors * DosDisk.SectorSize;
        return length % Track == 0 && length / Track is >= DosDisk.TrackCount and <= 40;
    }

    private static InvalidDataException Size(string format) => new($"The image is not the size of a {format}.");

    // The sectors of tracks that follow one another in the image.
    private static IEnumerable<(RawSector Sector, int Offset)> Tracks(int tracks, int perTrack, int size) =>
        from index in Enumerable.Range(0, tracks * perTrack)
        select (new RawSector(index / perTrack, Side: null, index % perTrack, size), index * size);

    // A disk whose image, or what is unpacked from it, has each sector's bytes in one place.
    private static RawDisk Flat(
        string format,
        byte[] data,
        IEnumerable<(RawSector Sector, int Offset)> places,
        Func<byte[], byte[]>? save,
        string unit = "sector",
        bool leavesOut = false)
    {
        return Flat(format, data, places, save is null ? null : (_, changed, _) => save(changed), unit, leavesOut: leavesOut);
    }

    // As above, where the image is patched from the bytes before and after, with the changed sector's place in them.
    private static RawDisk Flat(
        string format,
        byte[] data,
        IEnumerable<(RawSector Sector, int Offset)> places,
        Func<byte[], byte[], int, byte[]>? save,
        string unit = "sector",
        long full = 0,
        bool leavesOut = false)
    {
        (RawSector Sector, int Offset)[] all = [.. places.Where(place => place.Offset + place.Sector.Size <= data.Length)];
        return new(
            format,
            unit,
            [.. all.Select(place => place.Sector)],
            index => data.AsSpan(all[index].Offset, all[index].Sector.Size).ToArray(),
            save is null ? null : Write)
        {
            FullCapacity = full,
            LeavesOut = leavesOut
        };

        byte[] Write(int index, byte[] contents)
        {
            int offset = all[index].Offset;
            byte[] changed = [.. data];
            contents.CopyTo(changed, offset);

            // The sector is written even when it seems to have these bytes: what stands for one that did not read, or that
            // DOS 1 never wrote, is not on the disk.
            byte[] before = [.. data];
            for (int at = 0; at < contents.Length; at++) { before[offset + at] = (byte)~contents[at]; }

            return save(before, changed, offset);
        }
    }

    private static RawDisk Blocks(
        string format,
        byte[] data,
        Func<byte[], byte[]>? save,
        int size = BlockSize,
        string unit = "block") => Flat(
        format,
        data,
        Enumerable.Range(0, data.Length / size).Select(block => (new RawSector(Track: null, Side: null, block, size), block * size)),
        save,
        unit);

    // Sixteen sectors a track, by DOS's numbers in either order.
    private static RawDisk Apple(string format, byte[] data, bool proDosOrder, Func<byte[], byte[]>? save) => Flat(
        format,
        proDosOrder ? DosDisk.FromProDosOrder(data) : data,
        Tracks(data.Length / (AppleSectors * DosDisk.SectorSize), AppleSectors, DosDisk.SectorSize),
        save is null ? null : changed => save(proDosOrder ? DosDisk.ToProDosOrder(changed) : changed));

    private static RawDisk TwoMg(byte[] image)
    {
        byte[] data = TwoImgContainer.Data(image, out bool proDosOrder).ToArray();
        return IsApple(data.Length) ? Apple("2MG", data, proDosOrder, Replace) : Blocks("2MG", data, Replace);

        byte[] Replace(byte[] changed) => TwoImgContainer.IsLocked(image)
            ? throw new IOException("The 2MG image is locked, so it is not changed.")
            : TwoImgContainer.Replace(image, changed);
    }

    private static int DataLength(byte[] image) =>
        (int)Math.Min(BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x40)), (uint)(image.Length - DiskCopyImage.HeaderSize));

    // A WOZ's or NIB's sectors are read from its tracks. A track with none is not formatted, or a protected disk's own.
    // Its sectors are written in the WOZ image, or are only read when that is null.
    private static RawDisk Woz(string format, WozDisk disk, byte[]? image)
    {
        SectorImage sixteen = SectorDiskReader.Decode(disk, proDosOrder: false);
        SectorImage thirteen = SectorDiskReader.DecodeThirteenSector(disk);
        bool isThirteen = thirteen.SectorsRead > sixteen.SectorsRead;
        SectorImage read = isThirteen ? thirteen : sixteen;

        // A disk with 13 sectors a track is the same kind of disk as one with 16, and can be formatted as one.
        // A track past the usual 35 counts only when it has sectors: a drive leaves noise there.
        int tracks = Math.Max(DosDisk.TrackCount, read.Found.Index().LastOrDefault(track => track.Item != 0).Index + 1);
        int perTrack = isThirteen ? 13 : AppleSectors;
        return Flat(
            format,
            read.Bytes,
            Tracks(read.Tracks, perTrack, DosDisk.SectorSize)
                .Where(place => read.Found[place.Sector.Track ?? 0] != 0)
                .Select(place => (Marked(place.Sector, (read.Found[place.Sector.Track ?? 0] & (1 << place.Sector.Number)) != 0), place.Offset)),
            image is null ? null : (before, changed, _) => WozSectors.Replace(image, before, changed, perTrack),
            full: tracks * AppleSectors * DosDisk.SectorSize,
            leavesOut: read.HasStrays || read.Found.Take(tracks).Contains(0));
    }

    // A 3.5-inch disk's sectors, read from its tracks. A track with none is not formatted, or a protected disk's own.
    private static RawDisk Recorded(string format, RecordedDisk35 disk, Func<byte[], byte[], int, byte[]>? save)
    {
        RecordedSectors35 read = RecordedSectors35.Read(disk);
        return Flat(
            format,
            read.Data,
            from block in Enumerable.Range(0, read.Found.Length)
            let place = read.Locate(block)
            group (Block: block, place.Sector) by (place.Track, place.Side) into track
            where track.Any(place => read.Found[place.Block])
            from place in track
            let number = place.Sector + (disk.IsMfm ? 1 : 0)
            let sector = new RawSector(track.Key.Track, disk.Sides == 1 ? null : track.Key.Side, number, BlockSize)
            select (Marked(sector, read.Found[place.Block]), place.Block * BlockSize),
            save,
            full: read.Data.Length,
            leavesOut: read.Found.Contains(value: false));
    }

    // Notes a sector that did not read.
    private static RawSector Marked(RawSector sector, bool read) =>
        read ? sector : sector with { Problem = "It does not read.", HasData = false };

    // A Commodore drive numbers its tracks from 1, and a 1571's second side after the first.
    private static IEnumerable<(RawSector Sector, int Offset)> CommodoreSectors(CommodoreLayout layout) =>
        from track in Enumerable.Range(1, layout.Tracks)
        from sector in Enumerable.Range(0, layout.SectorsOn(track))
        select (new RawSector(track, Side: null, sector, GcrLayout.SectorSize), layout.IndexOf(track, sector) * GcrLayout.SectorSize);

    // An image can end with a code for each sector, and one over 1 marks its sector damaged.
    private static RawDisk Commodore(string format, byte[] image, CommodoreLayout layout)
    {
        int length = layout.Size;
        byte[] codes = image[length..];
        return Flat(
            format,
            image,
            CommodoreSectors(layout).Select(place => (Coded(place.Sector, place.Offset / GcrLayout.SectorSize), place.Offset)),
            Mend);

        // A sector that is written is good, whatever its code said.
        byte[] Mend(byte[] _, byte[] changed, int offset)
        {
            int index = offset / GcrLayout.SectorSize;
            if (index < codes.Length && codes[index] > 1) { changed[length + index] = 1; }
            return changed;
        }

        RawSector Coded(RawSector sector, int index)
        {
            if (index >= codes.Length || codes[index] <= 1) { return sector; }
            return sector with { Problem = $"The image marks it damaged (code ${codes[index]:X2})." };
        }
    }

    // The sectors of the tracks that have any that reads, and the G64 or G71 image to write them in, or none for a NIB.
    private static RawDisk Gcr(string format, CommodoreDisk disk, byte[]? image)
    {
        GcrSectors read = GcrSectors.Read(disk);
        bool[] lost = read.Lost();
        return Flat(
            format,
            read.Sectors,
            CommodoreSectors(read.Layout)
                .Select(place => (Sector: Marked(place.Sector, !lost[place.Offset / GcrLayout.SectorSize]), place.Offset))
                .GroupBy(place => place.Sector.Track)
                .Where(track => track.Any(place => place.Sector.HasData))
                .SelectMany(track => track),
            image is null ? null : (before, changed, _) => read.Replace(image, before, changed),

            // DOS 2's size, though DOS 1 has seven sectors more, so that a disk of either can be formatted as the other's.
            full: GcrLayout.Sectors * GcrLayout.SectorSize * (format == "G71" ? 2 : 1),
            leavesOut: lost.Contains(value: true) || read.Omits(disk));
    }

    // Atari's sectors are numbered over the disk, from 1. The first three have 128 bytes on every disk.
    private static RawDisk Atari(byte[] image, string format)
    {
        AtariDisk disk = AtariDisk.Load(image);
        if (disk.Tracks is { } tracks) { return Floppy(format, tracks, make: null); }
        int start = AtariDisk.IsAtr(image) ? AtariDisk.HeaderSize : 0;
        bool padded = disk.SectorSize == 256 && AtariDisk.IsPadded(image);
        return Flat(
            format,
            image,
            Enumerable.Range(1, disk.SectorCount).Select(sector => (
                new RawSector(Track: null, Side: null, sector, disk.SizeOf(sector)),
                start + AtariDisk.OffsetOf(sector, disk.SectorSize, padded))),
            changed => disk.IsWriteProtected
                ? throw new IOException("The ATR image is locked, so it is not changed.")
                : changed,
            leavesOut: AtariDisk.IsCutShort(image));
    }

    private static RawDisk Portable(string format, byte[] image) => Flat(
        format,
        image,
        Enumerable.Range(0, image.Length / TpddDisk.RecordSize).Select(sector => (
            new RawSector(Track: null, Side: null, sector, TpddDisk.SectorSize),
            ((sector + 1) * TpddDisk.RecordSize) - TpddDisk.SectorSize)),
        changed => changed);

    // A DSD has its sides' tracks in turn.
    private static RawDisk Acorn(string format, byte[] image)
    {
        int sides = format == "DSD" ? 2 : 1;
        return Flat(
            format,
            image,
            Enumerable.Range(0, image.Length / AcornDiskImage.SectorSize).Select(index =>
            {
                (int track, int sector) = Math.DivRem(index, AcornDiskImage.SectorsPerTrack);
                int? side = sides == 2 ? track % sides : null;
                return (new RawSector(track / sides, side, sector, AcornDiskImage.SectorSize), index * AcornDiskImage.SectorSize);
            }),
            changed => changed);
    }

    // A pack's pages have their data, with the bytes of each word as the Alto counts them.
    private static RawDisk Alto(string format, byte[] image, Func<byte[], AltoPages> read)
    {
        AltoPages pages = read(image);
        return new(
            format,
            "page",
            [.. Enumerable.Range(0, pages.Count).Select(page => new RawSector(Track: null, Side: null, page, pages.PageBytes))],
            Read,
            Write);

        byte[] Read(int page)
        {
            byte[] data = new byte[pages.PageBytes];
            pages.Read(page, data);
            return data;
        }

        byte[] Write(int page, byte[] contents)
        {
            AltoPages changed = read([.. image]);
            changed.Write(page, contents);
            return changed.Image;
        }
    }

    // An ADFS image that ends before its disk does still ends there, unless something was written past it. A file that it
    // cuts short would then seem whole.
    private static byte[] Cut(byte[] disk, byte[] image, string kind)
    {
        if (disk.Length <= image.Length) { return disk; }
        if (!disk.AsSpan(image.Length).ContainsAnyExcept((byte)0)) { return disk[..image.Length]; }
        return AdfsVolumes.Read(image, kind) is { } reading && AdfsVolumes.Losses(reading) is [string cut, ..]
            ? throw new InvalidDataException($"The sector is past the image's end. {cut}")
            : disk;
    }

    // A floppy disk whose image has nothing but sectors, so it is made again with one of them changed.
    private static RawDisk Floppy(string format, byte[] image, Func<FloppyDisk> read, Func<FloppyDisk, byte[]> encode)
    {
        return Floppy(format, read(), Make);

        byte[] Make(Action<FloppyDisk> change)
        {
            FloppyDisk disk = read();
            change(disk);

            // What an image has after its sectors stays.
            byte[] sectors = encode(disk);
            return sectors.Length >= image.Length ? sectors : [.. sectors, .. image.AsSpan(sectors.Length)];
        }
    }

    // A floppy disk that is read from its recording, which says what of it did not read.
    private static RawDisk Flux(string format, byte[] image, Func<Action<FloppyDisk>, byte[]>? make)
    {
        (FloppyDisk disk, IReadOnlyList<FluxTrack> tracks, IReadOnlyList<string> notes) = FluxImage.Decode(image, format);
        return Floppy(format, disk, make, leavesOut: notes.Count != 0 || MediaRecognizer.LostSectors(tracks).Count != 0);
    }

    // Whether a floppy disk has a track without a sector that the others have, or no sector on one that is among them. Its
    // tracks of another density, sector size or side can have another number of sectors, as the first one often does.
    private static bool IsUneven(FloppyDisk disk)
    {
        int tracks = 0;
        Dictionary<(int Side, bool DoubleDensity, int Size), int> counts = [];
        foreach ((_, int side, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            tracks++;
            int first = sectors.Min(sector => sector.Sector);
            int last = sectors.Max(sector => sector.Sector);
            if (last - first + 1 != sectors.Count) { return true; }
            (int, bool, int) kind = (side, sectors[0].DoubleDensity, sectors[0].Data.Length);
            if (!counts.TryAdd(kind, sectors.Count) && counts[kind] != sectors.Count) { return true; }
        }

        return tracks != disk.Cylinders * disk.Sides;
    }

    // A floppy disk's sectors in the order of their numbers. The disk has them in the order that the head passes them.
    private static RawDisk Floppy(string format, FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make, bool leavesOut = false)
    {
        List<RawSector> sectors = [];
        List<(int Cylinder, int Side, int Place)> places = [];
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> track) in disk.Tracks())
        {
            Dictionary<byte, int> copies = [];
            foreach (int place in Enumerable.Range(0, track.Count).OrderBy(place => track[place].Sector))
            {
                FloppySector sector = track[place];
                int copy = copies[sector.Sector] = copies.GetValueOrDefault(sector.Sector) + 1;
                sectors.Add(new(cylinder, disk.Sides > 1 ? side : null, sector.Sector, sector.Data.Length)
                {
                    Copy = copy,
                    Problem = ProblemOf(sector),
                    HasData = sector.HasData && !sector.Data.IsEmpty,
                    IsWeak = sector.WeakOffset is not null || !sector.RandomBits.IsEmpty
                });

                places.Add((cylinder, side, place));
            }
        }

        long fullest = sectors.GroupBy(sector => (sector.Track, sector.Side)).Select(track => track.Sum(sector => (long)sector.Size)).DefaultIfEmpty().Max();
        return new(format, "sector", sectors, index => Sector(disk, index).Data.ToArray(), make is null ? null : Write)
        {
            FullCapacity = Cylinders(disk.Cylinders) * disk.Sides * fullest,
            LeavesOut = leavesOut || disk.SectorsWithoutData(unread: true).Count != 0 || IsUneven(disk)
        };

        // The disk has as many as its kind of drive steps to, though its last ones have no sector that reads.
        static int Cylinders(int read) => ((int[])[35, 40, 77, 80]).FirstOrDefault(count => count >= read, read);

        static string? ProblemOf(FloppySector sector)
        {
            if (!sector.HasData) { return "It has no data."; }
            if (sector.IdCrcError) { return "Its ID field has a bad checksum."; }
            return sector.CrcError ? "Its checksum is bad." : null;
        }

        FloppySector Sector(FloppyDisk from, int index)
        {
            (int cylinder, int side, int place) = places[index];
            return from.Track(cylinder, side)[place];
        }

        byte[] Write(int index, byte[] contents) => make(changed =>
        {
            FloppySector sector = Sector(changed, index);
            changed.Write(sector, contents, sector.DataAddressMark);
        });
    }
}
