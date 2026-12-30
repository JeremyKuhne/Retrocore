// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Atari;
using Retrocore.Media.Chd;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Partitions;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Finds what an image holds: its format, and the volumes on it.
/// </summary>
/// <remarks>
///  <para>
///   The contents decide first: a format's signature, then the size of an image that has none together with a directory
///   that reads as its file system's. The extension orders readings that all fit, such as a 140K image that has a
///   directory in both sector orders. An Acorn image needs it: <c>.dsd</c> says that it has two sides, which nothing in
///   it does, and without <c>.ssd</c> or <c>.dsd</c> its catalogue must be undamaged and of a usual size. A Lisa's
///   ProFile is known by <see cref="ProFileImage.IsRaw"/>, which can need its <c>.image</c>.
///  </para>
///  <para>
///   A TRS-80's or Color Computer's tape has no signature either: it is one when it starts with a leader and a program of
///   the machine's follows. A Model 100's is a recording of its sound, and other machines' can be. A
///   Commodore's TAP or T64 image has a signature, so it is a tape also when no file is on it.
///  </para>
/// </remarks>
public static class MediaRecognizer
{
    /// <summary>
    ///  The format of a Lisa's hard disk, a ProFile, of raw blocks: each one's 20 tag bytes and then its data.
    /// </summary>
    internal const string ProFile = "ProFile";

    /// <summary>
    ///  The format of a ProFile in a DiskCopy 4.2 image, as LisaEm writes it.
    /// </summary>
    internal const string ProFileDiskCopy = "ProFile in DiskCopy 4.2";

    /// <summary>
    ///  The size of a 3.5-inch disk that the Apple II's Pascal uses: 1,600 blocks.
    /// </summary>
    internal const int Pascal35Length = 1600 * DiskBlocks.BlockSize;

    private const int AppleTrack = 16 * DosDisk.SectorSize;
    private const int ThirteenSectorTrack = 13 * DosDisk.SectorSize;
    private const int ThirteenSectorDisk = DosDisk.TrackCount * ThirteenSectorTrack;

    // The formats that are a Commodore disk's sectors alone, each of its own size, and whether error codes can follow.
    private static readonly (string Format, CommodoreLayout Layout, bool HasCodes)[] s_commodore =
    [
        ("D64", GcrDiskLayout.Dos2, true),
        ("D71", GcrDiskLayout.Drive1571, true),
        ("D67", GcrDiskLayout.Dos1, false),
        (D81Format.Name, Drive1581Layout.Disk, true),
        ("D80", Drive8050Layout.Drive8050, false),
        ("D82", Drive8050Layout.Drive8250, false)
    ];

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image's bytes, which are not changed.</param>
    /// <param name="extension">The image's extension, with or without its dot, or null.</param>
    /// <returns>
    ///  Every way the image reads, the likeliest first. An image that holds no volume Retrocore reads has one reading,
    ///  with no volumes.
    /// </returns>
    public static IReadOnlyList<MediaReading> Read(byte[] image, string? extension = null)
    {
        ArgumentNullException.ThrowIfNull(image);
        string kind = (extension ?? "").TrimStart('.').ToUpperInvariant();
        if (Signed(image, kind) is { } signed) { return signed; }
        if (kind == "CAS" && Tape(image) is { } tape) { return [tape]; }

        // These have no signature, so their extension has to say what they are.
        if (kind == "CAS" && ((TapeFiles?)CocoTapeFiles.OpenBlank(image) ?? Trs80TapeFiles.OpenBlank(image)) is { } blank)
        {
            return [new("CAS", [blank], [])];
        }

        if (kind == "TAP" && AltairTapeFiles.Open(image) is { } altair) { return [new("TAP", [altair], [])]; }

        List<MediaReading> readings = [];
        if (image.Length % AppleTrack == 0 && image.Length / AppleTrack is >= 35 and <= 40)
        {
            // A .po or .hdv image is ProDOS's order, any other DOS's, unless the contents say otherwise.
            bool[] orders = kind is "PO" or "HDV" ? [true, false] : [false, true];
            readings.AddRange(AppleSectors(
                image,
                orders,
                [],
                order => order ? "ProDOS order" : "DOS order",
                changed => changed));
        }
        else if (image.Length % ThirteenSectorTrack == 0 && image.Length / ThirteenSectorTrack is >= DosDisk.TrackCount and <= 40 && IsThirteenSectorVtoc(image))
        {
            // DOS uses 35 tracks, whatever more the image has.
            byte[] rest = image[ThirteenSectorDisk..];
            readings.Add(new("D13", [AppleVolumes.Dos(image[..ThirteenSectorDisk], 13, changed => [.. changed, .. rest])], []));
        }
        else if (AppleBlocks(image, "ProDOS blocks", changed => changed) is { } blocks)
        {
            readings.Add(blocks);
        }

        if (FatVolumes.Sectors(image, kind) is { } fat) { readings.Add(fat); }

        // Only an Alto pack has its size and a directory's label on a file system's page 1.
        if (AltoVolume.Read(image) is { } alto) { readings.Add(new(alto.Pack, [alto], [])); }
        if (AltoVolume.ReadTrident(image) is [{ } first, ..] tridents) { readings.Add(new(first.Pack, tridents, [])); }

        foreach ((string format, CommodoreLayout layout, bool hasCodes) in s_commodore)
        {
            bool isCoded = hasCodes && image.Length == layout.Size + layout.Sectors;
            if ((image.Length == layout.Size || isCoded) && Commodore(image, layout) is { Count: not 0 } commodore)
            {
                readings.Add(new(format, commodore, DamagedSectors(image, layout)));
            }
        }

        if (EosVolumes.Read(image) is { } adam)
        {
            readings.Add(new(image.Length == EosVolumes.PackLength ? "DDP" : "ADAM", [adam], []));
        }

        // Atari's sectors alone, of a disk of 720 or 1,040.
        if (image.Length is 720 * 128 or 1040 * 128) { readings.AddRange(Atari(image, "XFD")); }

        if (TpddVolumes.IsImage(image.Length) && Attempt(() => TpddVolumes.Read(image)) is { } portable)
        {
            readings.Add(new(portable.Count == 1 ? "PDD1" : "PDD2", portable, []));
        }

        bool doubleSided = AcornDiskImage.IsDoubleSided(kind);
        bool named = doubleSided || kind == "SSD";
        List<IMediaVolume> sides =
        [
            .. AcornVolumes.Sides(image, doubleSided)
                .Select((sectors, side) => AcornVolumes.Read(
                    sectors,
                    named,
                    (changed, needed) => AcornVolumes.With(image, doubleSided, side, changed, needed)))
                .OfType<IMediaVolume>()
        ];

        if (sides.Count != 0) { readings.Add(new(doubleSided ? "DSD" : "SSD", sides, [])); }

        // The TRS-80's formats have no signature to trust, so each is one only when a directory reads through it.
        if (Attempt(() => JvcFormat.Read(image)) is { } jvc) { AddFloppy(readings, image, jvc, "JVC"); }
        if (Attempt(() => Jv3Format.IsJv3(image) ? Jv3Format.Read(image) : null) is { } jv3)
        {
            AddFloppy(readings, image, jv3, "JV3");
        }

        if (Attempt(() => DmkFormat.IsDmk(image) ? DmkFormat.Read(image) : null) is { } dmk)
        {
            AddFloppy(readings, image, dmk, "DMK");
        }

        if (Attempt(() => Jv1Format.Read(image)) is { } jv1) { AddFloppy(readings, image, jv1, "JV1"); }

        // An OS-9 disk of a floppy's size is read as one above.
        if (readings.Count == 0 && Os9Files.Read(image) is { } os9) { readings.Add(new("OS-9 sectors", [os9], [])); }

        if (readings.Count == 0 && ProFileImage.IsRaw(image, kind)) { return [ProFileDisk(image, ProFile)]; }

        if (readings.Count == 0 && Tape(image) is { } other) { readings.Add(other); }

        // CP/M's directory says nothing of itself, so a disk is CP/M's only when it reads as nothing else.
        if (readings.Count == 0 && CpmBySize(image) is { } cpm) { readings.Add(cpm); }

        if (readings.Count == 0)
        {
            string format = ImdFormat.IsImd(image) ? "IMD" : TelediskFormat.IsTeledisk(image) ? "TD0" : kind;
            return [new(format.Length == 0 ? "Unknown" : format, [], [])];
        }

        // The extension's own format first; the sort keeps the others in the order above.
        return [.. readings.OrderByDescending(reading => kind.Length != 0 && reading.Format == kind)];
    }

    private static MediaReading? Tape(byte[] image)
    {
        IMediaVolume? tape = CocoTapeFiles.Open(image);
        tape ??= Trs80TapeFiles.Open(image);
        return tape is null ? null : new("CAS", [tape], []);
    }

    // An image whose format its first bytes give, or null.
    private static List<MediaReading>? Signed(byte[] image, string kind)
    {
        if (RecordedDisk35.IsImage(image))
        {
            string format = image[0] == (byte)'M' ? "MOOF" : "WOZ";
            return Attempt(() => RecordedDisk35.Load(image, writable: true)) is { } recorded
                ? Recorded(recorded, format, (before, changed, tags) => RecordedSectors35.Replace(image, before, changed, tags))
                : Or(format, []);
        }

        if (image.AsSpan().StartsWith("WOZ1"u8) || image.AsSpan().StartsWith("WOZ2"u8))
        {
            // A copy-protected disk has no sectors to read.
            return DiskII(
                "WOZ",
                () => WozDisk.Load(image),
                (before, changed, sectors) => WozSectors.Replace(image, before, changed, sectors),
                WozSectors.SetVolume);
        }

        if (NibImage.IsNib(image))
        {
            return DiskII(
                NibImage.Name,
                () => NibImage.Read(image),
                (_, _, sectors) => throw new InvalidDataException(
                    $"A NIB image is only read. Convert it to {(sectors == 13 ? "WOZ or D13" : "WOZ or DSK")} to change it."));
        }

        if (ChdImage.IsChd(image)) { return [Chd(image)]; }
        if (ShrinkItArchive.IsArchive(image)) { return ShrinkIt(image); }

        if (TwoImgContainer.IsTwoImg(image))
        {
            bool proDosOrder = false;
            byte[]? data = Attempt(() => TwoImgContainer.Data(image, out proDosOrder).ToArray());
            if (data is null) { return Or("2MG", []); }
            if (data.Length % AppleTrack == 0 && data.Length / AppleTrack is >= 35 and <= 40)
            {
                return Or("2MG", AppleSectors(data, [proDosOrder], [], _ => "2MG", Replace));
            }

            // A locked 2MG is a disk whose machine could not write it.
            byte[] Replace(byte[] changed) => TwoImgContainer.IsLocked(image)
                ? throw new IOException("The 2MG image is locked, so it is not changed.")
                : TwoImgContainer.Replace(image, changed);

            if (MacDisk(data, "2MG", Replace) is { } blocks) { return [blocks]; }
            return Or("2MG", AppleBlocks(data, "2MG", Replace) is { } own ? [own] : []);
        }

        if (ProFileImage.IsDiskCopy(image)) { return [ProFileDisk(image, ProFileDiskCopy)]; }

        if (image.Length > DiskCopyImage.HeaderSize && image[0x52] == 1 && image[0x53] == 0 && Attempt(() => DiskCopyImage.Load(image)) is { } copy)
        {
            byte[] data = copy.Data.ToArray();
            byte[] tags = copy.Tags.ToArray();
            if (MacDisk(data, "DiskCopy 4.2", ReplaceTagged, tags) is { } macintosh) { return [macintosh]; }
            if (Lisa(data, tags, "DiskCopy 4.2", ReplaceBoth) is { } lisa) { return [lisa]; }
            return Or("DiskCopy 4.2", AppleBlocks(data, "DiskCopy 4.2", Replace) is { } blocks ? [blocks] : []);

            byte[] Replace(byte[] changed) => DiskCopyImage.Replace(image, changed);
            byte[] ReplaceTagged(byte[] changed) => MacTags.Replace(image, changed);
            byte[] ReplaceBoth(byte[] changed, byte[] own) => DiskCopyImage.Replace(image, changed, own);
        }

        if (DiskCopyMfmImage.IsImage(image) && Attempt(() => DiskCopyMfmImage.Read(image).Disk) is not null)
        {
            byte[] data = image.AsSpan(DiskCopyImage.HeaderSize).ToArray();
            if (MacDisk(data, "DiskCopy 4.2", Replace) is { } macintosh) { return [macintosh]; }
            return Or("DiskCopy 4.2", AppleBlocks(data, "DiskCopy 4.2", Replace) is { } blocks ? [blocks] : []);

            byte[] Replace(byte[] changed) => DiskCopyImage.Replace(image, changed);
        }

        if (FluxImage.Find(image) is { } fluxFormat)
        {
            string onlyRead = $"A {fluxFormat} image is only read. Convert it to another format to change it.";
            (WozDisk? diskII, RecordedDisk35? disk35) = Attempt<(WozDisk?, RecordedDisk35?)>(() => AppleFlux.Read(image, fluxFormat));
            List<MediaReading>? apple = diskII is not null
                ? DiskII(fluxFormat, () => diskII, (_, _, _) => throw new InvalidDataException(onlyRead))
                : disk35 is not null
                    ? Recorded(disk35, fluxFormat, (_, _, _) => throw new InvalidDataException(onlyRead))
                    : null;

            if (apple is not null)
            {
                IReadOnlyList<string> notes = FluxImage.Notes(image, fluxFormat);
                return apple.ConvertAll(reading => new MediaReading(fluxFormat, reading.Volumes, [.. notes, .. reading.Notes]));
            }

            if (Attempt(() => CommodoreFlux.Read(image, fluxFormat)) is { } commodore)
            {
                GcrSectors sectors = GcrSectors.Read(commodore);
                IEnumerable<string> lost = sectors.Unreadable.Select(place => $"Did not read, so it is zeros: {place}.");
                return [new(fluxFormat, Gcr(image, sectors, isOnlyRead: true), [.. FluxImage.Notes(image, fluxFormat), .. lost])];
            }

            List<string> leftOut = [];
            if (Attempt(() => AtariFlux.Read(image, fluxFormat, leftOut: leftOut)) is { } atari)
            {
                List<MediaReading> readings = Atari(atari.Snapshot().Image.ToArray(), fluxFormat);
                FloppyDisk found = atari.Tracks ?? new();
                IEnumerable<string> unread =
                    from track in found.Tracks()
                    let sectors = track.Sectors.Where(sector => !sector.HasData).Select(sector => sector.Sector)
                    where sectors.Any()
                    select $"Track {track.Cylinder}, side {track.Side} has no data for sector {string.Join(", ", sectors)}.";

                string[] notes = [.. FluxImage.Notes(image, fluxFormat), .. unread, .. BadChecksums(found), .. leftOut.Select(part => $"Not read: {part}")];
                return Or(fluxFormat, readings.ConvertAll(reading => new MediaReading(fluxFormat, reading.Volumes, notes)), notes);
            }

            (FloppyDisk Disk, IReadOnlyList<FluxTrack> Tracks, IReadOnlyList<string> Notes)? flux =
                Attempt<(FloppyDisk, IReadOnlyList<FluxTrack>, IReadOnlyList<string>)?>(() => FluxImage.Decode(image, fluxFormat));

            return flux is { } read ? Floppy(image, read.Disk, fluxFormat, [.. read.Notes, .. LostSectors(read.Tracks)]) : Or(fluxFormat, []);
        }

        // These two start as an Acorn disk's title could, so one is its format only when it reads.
        if (ImdFormat.IsImd(image) && Attempt(() => ImdFormat.Read(image)) is { } imd)
        {
            return Floppy(image, imd, "IMD");
        }

        if (TelediskFormat.IsTeledisk(image) && Attempt(() => TelediskFormat.Read(image)) is { } teledisk)
        {
            return Floppy(image, teledisk, "TD0");
        }

        if (MsaFormat.IsMsa(image) && Attempt(() => MsaFormat.Read(image)) is { } msa)
        {
            return Floppy(image, msa, MsaFormat.Name);
        }

        if (StxFormat.IsStx(image) && Attempt(() => StxFormat.Read(image)) is { } stx)
        {
            // Its files are read from the sectors that a program would find: an ID field alone isn't one.
            return Floppy(image, StxFormat.Plain(stx).Disk, StxFormat.Name);
        }

        if (IpfFormat.IsIpf(image)) { return Ipf(image); }
        if (CpcDskFormat.IsImage(image) && Attempt(() => CpcDskFormat.Read(image)) is { } cpc)
        {
            return Floppy(image, StxFormat.Plain(cpc).Disk, CpcDskFormat.Name);
        }

        if (VdkFormat.IsVdk(image)) { return Floppy(image, VdkFormat.Read(image), VdkFormat.Name); }
        string? nib = NibFormat.FormatOf(image);
        if (nib is not null || G64Format.IsG64(image) || G64Format.IsG71(image))
        {
            string format = nib ?? (G64Format.IsG71(image) ? "G71" : "G64");
            IReadOnlyList<string> unclear = [];
            GcrSectors? read = Attempt(() => GcrSectors.Read(nib is null ? G64Format.Read(image) : NibFormat.Read(image, out unclear)));
            List<string> notes = [.. (read?.Unreadable ?? []).Select(place => $"Did not read, so it is zeros: {place}."), .. unclear];
            IReadOnlyList<IMediaVolume> volumes = read is null ? [] : Gcr(image, read, isOnlyRead: nib is not null);
            return Or(
                format,
                volumes.Count != 0 ? [new(format, volumes, notes)] : [],
                notes);
        }

        if (Attempt(() => AdfsVolumes.Read(image, kind)) is { } adfs) { return [adfs]; }
        if (AtariDisk.IsAtr(image)) { return Or("ATR", Atari(image, "ATR")); }
        if (AtariDisk.IsAtx(image)) { return Or("ATX", Atari(image, "ATX")); }
        if (T64Format.IsT64(image)) { return Tape("T64", () => T64Files.Open(image)); }
        if (TapFormat.IsTap(image)) { return Tape("TAP", () => CommodoreTapFiles.Open(image)); }
        if (image.AsSpan().StartsWith("FUJI"u8)) { return Tape("CAS", () => AtariTapeFiles.Open(image)); }
        if (UefFormat.IsUef(image)) { return Tape("UEF", () => AcornTapeFiles.Open(image)); }
        if (image.AsSpan().StartsWith("RIFF"u8))
        {
            TapeFiles? recording = Attempt(() => Model100TapeFiles.Open(image));
            recording ??= Attempt(() => CocoWaveFiles.OpenWave(image));
            recording ??= Attempt(() => Trs80WaveFiles.OpenWave(image));
            recording ??= Attempt(() => CommodoreWaveFiles.Open(image));
            recording ??= Attempt(() => AtariTapeFiles.OpenWave(image));
            recording ??= Attempt(() => Ti99TapeFiles.Open(image));
            recording ??= Attempt(() => Apple1TapeFiles.Open(image));
            return Or("WAV", recording is not null ? [new("WAV", [recording], [])] : []);
        }

        // A TI's disk has its name first, and then its size and its mark.
        if (Ti99Volumes.ReadAll(image, changed => changed) is { Count: > 0 } ti)
        {
            return [new(Ti99DiskFormat.Name, ti, [])];
        }

        if (Ti99HardVolume.Read(image) is { } hard) { return [new(Ti99HardVolume.FileSystemName, [hard], [])]; }

        // A Macintosh volume's signature is only two bytes, in block 2, so it counts when the volume opens.
        MediaReading? raw = MacDisk(image, "Macintosh blocks", container: null);
        if (raw is null || (raw.Volumes.Count == 0 && raw.Partitions is null)) { return null; }

        // An Apple II's hard disk has the Macintosh's partition map too.
        bool isProDos = raw.Volumes.Count != 0 && raw.Volumes.All(volume => volume is ProDosVolume);
        return [isProDos ? raw with { Format = "ProDOS blocks" } : raw];
    }

    // An IPF's disk, by the sectors that a program would find, or why it does not read.
    private static List<MediaReading> Ipf(byte[] image)
    {
        try
        {
            return Floppy(image, StxFormat.Plain(IpfFormat.Read(image)).Disk, IpfFormat.Name);
        }
        catch (InvalidDataException exception)
        {
            return Or(IpfFormat.Name, [], [exception.Message]);
        }
    }

    // The readings of a 3.5-inch disk's tracks, by the sectors that read from them.
    private static List<MediaReading> Recorded(RecordedDisk35 disk, string format, Func<byte[], byte[], byte[], byte[]> replace)
    {
        RecordedSectors35 sectors = RecordedSectors35.Read(disk);
        IReadOnlyList<string> unread = sectors.Unread();
        MediaReading? reading = MacDisk(sectors.Data, format, disk.IsMfm ? Replace : ReplaceTagged, sectors.Tags);
        if (!disk.IsMfm) { reading ??= Lisa(sectors.Data, sectors.Tags, format, ReplaceBoth); }
        reading ??= AppleBlocks(sectors.Data, format, Replace);
        return [reading is null ? new(format, [], unread) : reading with { Notes = [.. unread, .. reading.Notes] }];

        byte[] Replace(byte[] changed)
        {
            CheckWhole();
            return replace(sectors.Data, changed, []);
        }

        byte[] ReplaceTagged(byte[] changed)
        {
            CheckWhole();
            DiskCopyImage tagged = DiskCopyImage.Load(MacTags.Replace(sectors.ToDiskCopy().ToImage(), changed));
            return replace(sectors.Data, changed, tagged.Tags.ToArray());
        }

        byte[] ReplaceBoth(byte[] changed, byte[] tags)
        {
            CheckWhole();
            return replace(sectors.Data, changed, tags);
        }

        // A sector that did not read is zeros here, which could say that a directory ends or a block is free.
        void CheckWhole()
        {
            if (unread is not [string lost, ..]) { return; }
            throw new InvalidDataException($"Not all of the {format} image reads, so it is not changed. {lost}");
        }
    }

    // A CHD's hard disk, or why it does not read. Its hunks are compressed, so no change goes back into it.
    private static MediaReading Chd(byte[] image)
    {
        byte[] disk;
        try
        {
            disk = ChdImage.Read(image);
        }
        catch (InvalidDataException exception)
        {
            return new(ChdImage.Name, [], [exception.Message]);
        }

        if (MacDisk(disk, ChdImage.Name, Refuse) is { } macintosh) { return macintosh; }
        if (AppleBlocks(disk, ChdImage.Name, Refuse) is { } apple) { return apple; }
        if (Attempt(() => AdfsVolumes.Contained(disk, ChdImage.Name, Refuse)) is { } adfs) { return adfs; }
        if (Ti99HardVolume.Read(disk, container: Refuse) is { } ti) { return new(ChdImage.Name, [ti], []); }
        return FatVolumes.Contained(disk, ChdImage.Name, Refuse) ?? new(ChdImage.Name, [], []);

        static byte[] Refuse(byte[] changed) => throw new InvalidDataException(ChdImage.OnlyRead);
    }

    // The disk that a ShrinkIt archive is, or the files or several disks in it, or why it does not read.
    private static List<MediaReading> ShrinkIt(byte[] image)
    {
        byte[] disk;
        string? problem;
        try
        {
            ShrinkItArchive archive = ShrinkItArchive.Open(image);
            problem = archive.Problem;
            if (archive.OnlyDisk is not { } only)
            {
                return Noted(archive.Records.Count == 0
                    ? [new(ShrinkItArchive.Name, [], ["The ShrinkIt archive has nothing in it that reads."])]
                    : [new(ShrinkItArchive.Name, [ShrinkItFiles.Open(archive)], [])]);
            }

            disk = only.ReadDisk();
        }
        catch (InvalidDataException exception)
        {
            return [new(ShrinkItArchive.Name, [], [exception.Message])];
        }

        if (disk.Length == DiskBlocks.DiskSize)
        {
            return Noted(Or(ShrinkItArchive.Name, AppleSectors(disk, [true], [], _ => ShrinkItArchive.Name, Refuse)));
        }

        return Noted([MacDisk(disk, ShrinkItArchive.Name, Refuse) ?? AppleBlocks(disk, ShrinkItArchive.Name, Refuse) ?? new(ShrinkItArchive.Name, [], [])]);

        // What is before the damage can be right.
        List<MediaReading> Noted(List<MediaReading> readings)
        {
            if (problem is null) { return readings; }
            return [.. readings.Select(reading => reading with { Notes = [.. reading.Notes, problem] })];
        }

        static byte[] Refuse(byte[] changed) => throw new InvalidDataException(ShrinkItArchive.OnlyRead);
    }

    // The reading of a tape whose format says what it is, or of its format alone when it is damaged.
    private static List<MediaReading> Tape(string format, Func<ITapeVolume?> open) =>
        Attempt(open) is { } tape ? [new(format, [tape], [])] : Or(format, []);

    // The readings of a disk of a Disk II's bits, of 13 sectors a track or 16. A change gets the sectors as they are and as
    // they are to be, and how many a track has.
    private static List<MediaReading> DiskII(string format, Func<WozDisk> load, Func<byte[], byte[], int, byte[]> replace, Func<byte[], byte, int, byte[]>? renumber = null)
    {
        SectorImage? thirteen = Attempt(() => SectorDiskReader.DecodeThirteenSector(load()));
        if (thirteen is not null && IsThirteenSectorVtoc(thirteen.Bytes))
        {
            IMediaVolume volume = AppleVolumes.Dos(
                thirteen.Bytes[..ThirteenSectorDisk],
                13,
                changed => Replace(thirteen, [.. changed, .. thirteen.Bytes[ThirteenSectorDisk..]], sectorsPerTrack: 13),
                Renumber(sectorsPerTrack: 13));

            return [new(format, [volume], thirteen.Unreadable)];
        }

        SectorImage? sectors = Attempt(() => SectorDiskReader.Decode(load(), proDosOrder: false));
        if (sectors is null) { return Or(format, []); }
        List<MediaReading> found = AppleSectors(sectors.Bytes, [false], sectors.Unreadable, _ => format, changed => Replace(sectors, changed, sectorsPerTrack: 16), Renumber(sectorsPerTrack: 16));
        return Or(format, found, sectors.Unreadable);

        Func<byte[], byte, byte[]>? Renumber(int sectorsPerTrack) =>
            renumber is null ? null : (file, number) => renumber(file, number, sectorsPerTrack);

        // A sector that did not read is zeros here, which could say that a directory ends or a block is free.
        byte[] Replace(SectorImage read, byte[] changed, int sectorsPerTrack) => read.Unreadable is [string lost, ..]
            ? throw new InvalidDataException($"Not all of the {format} image reads, so it is not changed. {lost}")
            : replace(read.Bytes, changed, sectorsPerTrack);
    }

    // The reading of an Atari's disk, when it is one of its DOS.
    private static List<MediaReading> Atari(byte[] image, string format) =>
        Attempt(() => AtariVolumes.Read(image)) is { } volume ? [new(format, [volume], [])] : [];

    // The volumes of a Commodore disk's sectors. Error codes after them, one for each, are kept, and one over 1 marks its sector damaged.
    private static IReadOnlyList<IMediaVolume> Commodore(byte[] image, CommodoreLayout layout)
    {
        byte[] codes = image[layout.Size..];
        return CommodoreVolumes.Read(
            image,
            layout,
            index => index < codes.Length && codes[index] > 1,
            changed => [.. changed, .. codes]);
    }

    // The volume of a G64 or G71, whose sectors change where they are on its tracks, or of a NIB, which is only read.
    private static IReadOnlyList<IMediaVolume> Gcr(byte[] image, GcrSectors read, bool isOnlyRead)
    {
        bool[] bad = read.Lost();
        return CommodoreVolumes.Read(
            read.Sectors,
            read.Layout,
            index => bad[index],
            isOnlyRead ? null : changed => read.Replace(image, read.Sectors, changed));
    }

    // The Lisa's volume in a 3.5-inch disk's blocks, which its tags tell from others, or null when it has none.
    private static MediaReading? Lisa(byte[] blocks, byte[] tags, string format, Func<byte[], byte[], byte[]> container) => tags.Length == 0
        ? null
        : LisaFiles.Read(
            new(blocks, tags, DiskCopyImage.TagSize),
            format,
            changed => container(changed.Data.ToArray(), changed.Tags.ToArray()));

    // A Lisa's hard disk, whose format is known without a file system that reads.
    private static MediaReading ProFileDisk(byte[] image, string format) =>
        LisaFiles.Read(ProFileImage.Load(image), format, changed => ProFileImage.Replace(image, changed)) ?? new(format, [], []);

    // The volumes of a disk that has a Macintosh one or Apple's partition map, or null for another disk.
    // The container is null when the blocks are the image.
    private static MediaReading? MacDisk(
        byte[] blocks,
        string format,
        Func<byte[], byte[]>? container,
        ReadOnlyMemory<byte> tags = default)
    {
        List<string> notes = [];
        if (Macintosh.MacDisk.Read(blocks, notes, container ?? (changed => changed), tags) is { } volume)
        {
            return volume.Count + notes.Count != 0 ? new(format, volume, notes) : null;
        }

        // What only starts as a disk with a map does is read as what it is.
        PartitionedDisk? disk = PartitionedDisk.ReadApple(blocks, container);
        if (disk is null || (disk.Volumes.Count == 0 && ProDosVolume.IsVolume(blocks))) { return null; }
        return new(format, disk.Volumes, disk.Notes)
        {
            Partitions = disk
        };
    }

    private static List<MediaReading> Or(string format, List<MediaReading> readings, IReadOnlyList<string>? notes = null) =>
        readings.Count != 0 ? readings : [new(format, [], notes ?? [])];

    // A disk whose format is known, so its notes stand though no volume reads.
    private static List<MediaReading> Floppy(byte[] image, FloppyDisk disk, string format, params IReadOnlyList<string> lost)
    {
        List<string> notes = [.. lost, .. disk.SectorsWithoutData(unread: true), .. BadChecksums(disk)];
        return Or(format, FloppyReadings(image, disk, format, notes), notes);
    }

    private static void AddFloppy(List<MediaReading> readings, byte[] image, FloppyDisk disk, string format)
    {
        List<string> notes = [.. disk.SectorsWithoutData(unread: true), .. BadChecksums(disk)];
        readings.AddRange(FloppyReadings(image, disk, format, notes));
    }

    // Each volume is another way to read the disk, but for the two that an Acorn or CPC disk has on its sides, a 1581's partitions,
    // and the p-System's and TI's own on a TI-99/4A's disk.
    private static List<MediaReading> FloppyReadings(byte[] image, FloppyDisk disk, string format, List<string> notes)
    {
        if (D81Format.IsDisk(disk) && Commodore1581(image, disk, format) is { Count: not 0 } partitions)
        {
            return [new(format, partitions, notes)];
        }

        List<IMediaVolume> volumes = FloppyVolumes(image, disk, format, notes);
        bool isTi = volumes.Exists(volume => volume.FileSystem == PascalFiles.PSystem);
        return isTi || (volumes.Count > 1 && volumes.TrueForAll(volume => volume.FileSystem == "Acorn DFS" || CpcVolumes.Is(volume)))
            ? [new(format, volumes, [.. notes, .. volumes.SelectMany(volume => AcornGaps(volume, disk)).Distinct()])]
            : volumes.ConvertAll(volume => new MediaReading(
                format,
                [volume],
                [.. notes, .. AcornGaps(volume, disk), .. MacGaps(volume, disk)]));
    }

    // The volumes of a 1581's disk whose image has its physical sectors.
    private static IReadOnlyList<IMediaVolume> Commodore1581(byte[] image, FloppyDisk disk, string format)
    {
        (byte[] sectors, bool[] lost) = D81Format.SectorsOf(disk);
        return CommodoreVolumes.Read(
            sectors,
            Drive1581Layout.Disk,
            index => lost[index],
            FloppyChanges.Takes(format)
                ? changed => FloppyChanges.Make(image, format, written => D81Format.Write(written, sectors, changed))
                : null);
    }

    // The tracks an Acorn volume has, by its catalogue, without all ten of DFS's sectors, which files read as zeros. The other systems' volumes
    // say so of each file.
    private static IEnumerable<string> AcornGaps(IMediaVolume volume, FloppyDisk disk) => volume.FileSystem != "Acorn DFS"
        ? []
        : from cylinder in Enumerable.Range(0, ((volume.Space?.Total ?? 0) + 9) / 10)
          from side in Enumerable.Range(0, disk.Sides)
          where disk.Track(cylinder, side).Where(IsAcorn).DistinctBy(sector => sector.Sector).Count() < 10
          select $"Track {cylinder}, side {side} is missing sectors, which read as zeros.";

    // The tracks of a Macintosh's disk of a PC's tracks without all their sectors.
    private static IEnumerable<string> MacGaps(IMediaVolume volume, FloppyDisk disk) => volume.FileSystem is not ("HFS" or "MFS")
        ? []
        : from track in MacGeometry(disk).Missing(disk).Select(index => index / MacGeometry(disk).SectorsPerTrack).Distinct()
          select $"Track {track / 2}, side {track % 2} is missing sectors, which read as zeros. The disk is only read.";

    // A Macintosh's 720K or 1.4 MB disk has a PC's tracks: 80 of 9 or 18 sectors, on two sides.
    private static StGeometry MacGeometry(FloppyDisk disk) =>
        new(StGeometry.UsualCylinders, Sides: 2, StGeometry.Of(disk).SectorsPerTrack);

    private static bool IsAcorn(FloppySector sector) => sector.Sector < 10 && !sector.DoubleDensity && sector.Data.Length == 256;

    // Writes the sectors of a DFS disk's side that differ.
    private static void WriteAcorn(FloppyDisk disk, int side, byte[] before, byte[] changed)
    {
        for (int offset = 0; offset < changed.Length; offset += AcornDiskImage.SectorSize)
        {
            // The catalogue can count more sectors than the image has.
            ReadOnlySpan<byte> data = changed.AsSpan(offset, AcornDiskImage.SectorSize);
            bool same = offset < before.Length
                ? data.SequenceEqual(before.AsSpan(offset, AcornDiskImage.SectorSize))
                : !data.ContainsAnyExcept((byte)0);

            if (same) { continue; }
            int index = offset / AcornDiskImage.SectorSize;
            FloppySector sector = AcornSector(disk, side, index)
                ?? throw new InvalidDataException($"The change needs sector {index % AcornDiskImage.SectorsPerTrack} of track {index / AcornDiskImage.SectorsPerTrack}, which the image lacks, so it is not made.");

            disk.Write(sector, data, sector.DataAddressMark);
        }
    }

    // The sector of a DFS disk's side by its place, or null when the disk lacks it.
    private static FloppySector? AcornSector(FloppyDisk disk, int side, int index)
    {
        (int track, int number) = Math.DivRem(index, AcornDiskImage.SectorsPerTrack);
        return disk.Track(track, side).FirstOrDefault(sector => sector.Sector == number && IsAcorn(sector));
    }

    // The volume of a Macintosh's 720K or 1.4 MB disk. One with missing sectors is only read: the zeros in their place
    // could say that a block is free.
    private static IMediaVolume? MacFloppy(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make, List<string> notes)
    {
        StGeometry geometry = MacGeometry(disk);
        if (geometry.SectorsPerTrack is not (StGeometry.HighDensitySectors or StGeometry.HighDensitySectors / 2))
        {
            return null;
        }

        return Macintosh.MacDisk.Read(geometry.Write(disk, new()), notes, Replace)?.FirstOrDefault();

        byte[] Replace(byte[] changed)
        {
            if (make is null)
            {
                throw new InvalidDataException("The image's format is only read. Convert it to another to change it.");
            }

            return geometry.Missing(disk).Count != 0
                ? throw new InvalidDataException("The disk is missing sectors, so it is only read.")
                : make(target => geometry.Change(target, changed));
        }
    }

    private static List<IMediaVolume> FloppyVolumes(byte[] image, FloppyDisk disk, string format, List<string> notes)
    {
        Func<Action<FloppyDisk>, byte[]>? make = FloppyChanges.Takes(format)
            ? change => FloppyChanges.Make(image, format, change)
            : null;

        // An ADFS disk says what it is in several places, and a CPC's in its sectors' numbers.
        if (AdfsVolumes.Read(disk, make) is { } adfs) { return [adfs]; }
        HashSet<(int Cylinder, int Side, int Sector)> fixedSectors = format == CpcDskFormat.Name ? CpcDskFormat.ProtectedSectors(image) : [];
        List<IMediaVolume> found = [.. CpcVolumes.Read(disk, make, fixedSectors)];
        if (found.Count != 0) { return found; }

        // OS-9's, DragonDOS's and the Model II's disks say what they are, and what is on one can look like another's.
        IMediaVolume?[] volumes = (Os9Files.Read(disk, make) ?? DragonDosFiles.Read(disk, make) ?? Model2Files.Read(disk, make)) is { } own
            ? [own]
            : [Trs80Volumes.Ldos(disk, make), Trs80Volumes.Trsdos13(disk, make), Trs80Volumes.RsDos(disk, make)];

        found.AddRange(volumes.OfType<IMediaVolume>());
        if (found.Count == 0 && FatVolumes.Floppy(disk, make) is { } fat) { found.Add(fat); }
        if (found.Count == 0 && MacFloppy(disk, make, notes) is { } macintosh) { found.Add(macintosh); }

        // The formats that are bare sectors are read as the TI's own already, and below as Acorn's.
        if (found.Count == 0 && format is not ("JV1" or "JVC" or VdkFormat.Name))
        {
            found.AddRange(Ti99Volumes.ReadAll(disk, make));
        }

        if (found.Count == 0 && format is not ("JV1" or "JVC" or VdkFormat.Name) && disk.Track(0, 0).Any(sector => !sector.DoubleDensity))
        {
            bool doubleSided = disk.Sides > 1;
            found.AddRange(AcornVolumes.Sides(AcornDiskImage.Encode(disk, doubleSided).Bytes, doubleSided)
                .Select((sectors, side) => AcornVolumes.Read(
                    sectors,
                    named: false,
                    make is null ? null : (changed, _) => make(written => WriteAcorn(written, side, sectors, changed)),
                    index => AcornSector(disk, side, index) is null or { CrcError: true }))
                .OfType<IMediaVolume>());
        }

        if (found.Count == 0
            && Attempt(() => Kaypro(
                CpmSectorOrder.Kaypro(disk),
                make is null ? null : records => make(changed => CpmSectorOrder.Kaypro(changed, records)))) is { } kaypro)
        {
            found.Add(kaypro);
        }

        if (found.Count == 0
            && Attempt(() => CpmVolumes.Read(
                "8-inch",
                CpmSectorOrder.Ibm3740(disk),
                CpmGeometry.Ibm3740,
                make is null ? null : records => make(changed => CpmSectorOrder.Ibm3740(changed, records)))) is { } eightInch)
        {
            found.Add(eightInch);
        }

        if (found.Count == 0
            && Attempt(() => CpmVolumes.Read(
                "Model 4",
                CpmSectorOrder.Model4(disk),
                CpmGeometry.Model4,
                make is null ? null : records => make(changed => CpmSectorOrder.Model4(changed, records)))) is { } cpm)
        {
            found.Add(cpm);
        }

        // PC DOS's disks of 160K have the same sectors, and are read as its own above.
        if (found.Count == 0 && CpcVolumes.ReadIbm(disk, make, fixedSectors) is { } cpc) { found.Add(cpc); }
        return found;
    }

    // The CP/M disk of a Kaypro II, or by its length of a Kaypro 4, or null.
    private static IMediaVolume? Kaypro(byte[] records, Func<byte[], byte[]>? image) => records.Length < KayproFormat.DoubleSidedLength
        ? CpmVolumes.Read("Kaypro II", records, CpmGeometry.KayproII, image)
        : CpmVolumes.Read("Kaypro 4", records, CpmGeometry.Kaypro4, image);

    /// <summary>
    ///  The format of a raw image of an 8-inch disk's sectors (<see cref="Ibm3740Format"/>), as a reading names it.
    /// </summary>
    internal const string Ibm3740Sectors = "8-inch sectors";

    // The CP/M disk of a machine whose image is known by its size, or null.
    private static MediaReading? CpmBySize(byte[] image)
    {
        IMediaVolume? volume = null;
        string format = "";
        if (AltairDiskLayout.Find(image.Length) is { } altair)
        {
            format = $"Altair {altair.Name}";
            (string machine, CpmGeometry geometry) = CpmVolumes.Altair(altair);
            volume = CpmVolumes.Read(machine, CpmSectorOrder.Altair(image), geometry, records =>
            {
                byte[] changed = [.. image];
                CpmSectorOrder.Altair(changed, records);
                return changed;
            });
        }
        else if (Ibm3740Format.IsImage(image.Length))
        {
            format = Ibm3740Sectors;
            volume = CpmVolumes.Read("8-inch", CpmSectorOrder.Ibm3740(image), CpmGeometry.Ibm3740, records =>
            {
                byte[] changed = [.. image];
                CpmSectorOrder.Ibm3740(changed, records);
                return changed;
            });
        }
        else if (image.Length is AdamDiskFormat.SingleSidedLength or EosVolumes.PackLength)
        {
            bool isDisk = image.Length != EosVolumes.PackLength;
            format = isDisk ? "ADAM" : "DDP";
            volume = CpmVolumes.Read(
                "Adam",
                isDisk ? EosVolumes.Blocks(image, toImage: false) : image,
                isDisk ? CpmGeometry.Adam : CpmGeometry.AdamDataPack,
                records => isDisk ? EosVolumes.Blocks(records, toImage: true) : records);
        }
        else if (KayproFormat.IsImage(image.Length))
        {
            format = "Kaypro sectors";
            volume = Kaypro(image, changed => changed);
        }

        return volume is null ? null : new(format, [volume], []);
    }

    /// <summary>
    ///  Lists the sectors of a flux image that its disk leaves out.
    /// </summary>
    /// <param name="tracks">What read from each track.</param>
    /// <returns>A sentence for each track and kind of damage.</returns>
    internal static List<string> LostSectors(IReadOnlyList<FluxTrack> tracks)
    {
        List<string> notes = [];
        foreach (FluxTrack track in tracks)
        {
            string place = $"Track {track.Cylinder}, side {track.Side}, sectors";
            if (track.IdCrcErrors != 0)
            {
                notes.Add($"{place}: {track.IdCrcErrors} with a bad checksum in the ID did not read.");
            }

            if (track.MissingData != 0) { notes.Add($"{place}: {track.MissingData} with no data did not read."); }
        }

        return notes;
    }

    private static List<string> BadChecksums(FloppyDisk disk)
    {
        List<string> notes = [];
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            foreach (FloppySector sector in sectors.Where(sector => sector.CrcError))
            {
                notes.Add($"Track {cylinder}, side {side}, sector {sector.Sector} has a bad checksum, and reads as it is.");
            }
        }

        return notes;
    }

    // The sectors that a D64, D71 or D81 image's error codes, when it has them, mark damaged.
    private static List<string> DamagedSectors(ReadOnlySpan<byte> image, CommodoreLayout layout)
    {
        List<string> notes = [];
        ReadOnlySpan<byte> codes = image[layout.Size..];
        for (int track = 1; codes.Length != 0 && track <= layout.Tracks; track++)
        {
            for (int sector = 0; sector < layout.SectorsOn(track); sector++)
            {
                byte code = codes[layout.IndexOf(track, sector)];
                if (code <= 1) { continue; }
                notes.Add($"Track {track}, sector {sector} is marked damaged (code ${code:X2}), and reads as it is.");
            }
        }

        return notes;
    }

    // The readings of a disk of 16 sectors a track, one for each sector order a directory reads in. A disk made for two
    // systems has both in one order, so in one reading. The container makes the whole file of changed sectors, in the
    // order the image has.
    private static List<MediaReading> AppleSectors(
        byte[] image,
        bool[] orders,
        IReadOnlyList<string> notes,
        Func<bool, string> format,
        Func<byte[], byte[]> container,
        Func<byte[], byte, byte[]>? renumber = null)
    {
        bool? dos = Best(orders, order => DiskIIImage.DosScore(image, order));
        bool? proDos = Best(orders, order => DiskIIImage.ProDosScore(image, order));
        bool? pascal = image.Length == DiskBlocks.DiskSize ? Best(orders, order => DiskIIImage.PascalScore(image, order)) : null;
        List<MediaReading> readings = [];
        foreach (bool order in orders)
        {
            List<IMediaVolume> volumes = [];
            List<string> found = [.. notes];
            byte[] sectors = order ? DosDisk.FromProDosOrder(image) : image;
            if (dos == order)
            {
                volumes.Add(AppleVolumes.Dos(sectors, 16, changed => container(order ? DosDisk.ToProDosOrder(changed) : changed), renumber));
            }

            if (proDos == order)
            {
                MediaReading blocks = BlockReading(
                    Blocks(image, order),
                    "",
                    changed => container(order ? changed : Sectors(changed)));

                volumes.AddRange(blocks.Volumes);
                found.AddRange(blocks.Notes);
            }

            if (pascal == order && Attempt(() => AppleVolumes.Pascal(image, order, container)) is { } disk)
            {
                volumes.Add(disk);
            }

            if (volumes.Count != 0 || found.Count != notes.Count) { readings.Add(new(format(order), volumes, found)); }
        }

        // The Apple's CP/M, the SoftCard's. Its directory is on the same six sectors in either order, so both read, but
        // the wrong one can leave a gap in it.
        if (readings.Count == 0 && image.Length == CpmSectorOrder.SoftCardBytes)
        {
            List<(bool Gap, MediaReading Reading)> disks = [];
            foreach (bool order in orders)
            {
                byte[] sectors = order ? DosDisk.FromProDosOrder(image) : image;
                byte[] records = CpmSectorOrder.SoftCard(sectors);
                if (CpmVolumes.Read("SoftCard", records, CpmGeometry.SoftCard, Replace) is { } disk)
                {
                    disks.Add((CpmVolumes.HasGap(records, CpmGeometry.SoftCard), new(format(order), [disk], notes)));
                }

                byte[] Replace(byte[] changed)
                {
                    byte[] result = [.. sectors];
                    CpmSectorOrder.SoftCard(result, changed);
                    return container(order ? DosDisk.ToProDosOrder(result) : result);
                }
            }

            // Two readings of a disk with no files say the same.
            bool gaps = disks.TrueForAll(disk => disk.Gap);
            readings.AddRange(disks.Where(disk => gaps || !disk.Gap).Select(disk => disk.Reading));
            if (readings.Count == 2 && readings[0].Volumes[0].List().Count == 0) { readings.RemoveAt(1); }
        }

        return readings;
    }

    // The order a directory reads best in, the first when it reads as well in both, or null when it reads in neither.
    private static bool? Best(bool[] orders, Func<bool, int> score)
    {
        bool? best = null;
        int most = 0;
        foreach (bool order in orders)
        {
            int found = score(order);
            if (found > most) { (best, most) = (order, found); }
        }

        return best;
    }

    // A sector image as ProDOS's blocks: its own order, or each track's 16 sectors moved to it.
    private static byte[] Blocks(byte[] image, bool proDosOrder)
    {
        if (proDosOrder) { return image; }
        byte[] blocks = new byte[image.Length];
        for (int track = 0; track < image.Length / AppleTrack; track++)
        {
            // Each track is eight blocks, laid out as the disk's first is.
            byte[] first = image.AsSpan(track * AppleTrack, AppleTrack).ToArray();
            for (int block = 0; block < 8; block++)
            {
                DiskBlocks.Read(first, proDosOrder: false, block).CopyTo(blocks, (track * AppleTrack) + (block * DiskBlocks.BlockSize));
            }
        }

        return blocks;
    }

    // ProDOS's blocks as sectors in DOS's order, as Blocks reads them.
    private static byte[] Sectors(byte[] blocks)
    {
        byte[] image = new byte[blocks.Length];
        for (int track = 0; track < image.Length / AppleTrack; track++)
        {
            byte[] first = new byte[AppleTrack];
            for (int block = 0; block < 8; block++)
            {
                DiskBlocks.Write(first, proDosOrder: false, block, blocks.AsSpan((track * AppleTrack) + (block * DiskBlocks.BlockSize), DiskBlocks.BlockSize));
            }

            first.CopyTo(image, track * AppleTrack);
        }

        return image;
    }

    // An Apple's disk of blocks in order, of ProDOS or, on an 800K one, Pascal 1.3, or null when it is neither's.
    private static MediaReading? AppleBlocks(byte[] blocks, string format, Func<byte[], byte[]> container) =>
        ProDosVolume.IsVolume(blocks)
            ? BlockReading(blocks, format, container)
            : blocks.Length == Pascal35Length && AppleVolumes.PascalBlocks(blocks, PascalFiles.Apple, container) is { } pascal
                ? new(format, [pascal], [])
                : null;

    // Blocks with a ProDOS volume directory: its volume, or a note of why that does not open.
    private static MediaReading BlockReading(byte[] blocks, string format, Func<byte[], byte[]> container)
    {
        try
        {
            ProDosVolume volume = ProDosVolume.Read(blocks, container);
            List<string> notes = [];
            return new(format, [volume, .. volume.PascalVolumes(notes)], notes);
        }
        catch (InvalidDataException exception)
        {
            return new(format, [], [$"The ProDOS volume does not open: {exception.Message}"]);
        }
    }

    // Whether a 13-sector disk's track 17, sector 0 is a VTOC: its catalog's place, 122 pairs a list, and the disk's shape.
    private static bool IsThirteenSectorVtoc(byte[] image)
    {
        ReadOnlySpan<byte> vtoc = DosDisk.Sector(image, 13, DosDisk.CatalogTrack, 0);
        return vtoc[1] is > 0 and < DosDisk.TrackCount && vtoc[2] < 13 && vtoc[0x27] == 122 && vtoc[0x34] == DosDisk.TrackCount && vtoc[0x35] == 13;
    }

    // What a reader makes of the image, or the default when the image is not what the reader takes.
    private static T? Attempt<T>(Func<T> read)
    {
        try
        {
            return read();
        }
        catch (Exception exception) when (exception is InvalidDataException or ArgumentException or NotSupportedException or IndexOutOfRangeException or IOException)
        {
            return default;
        }
    }
}
