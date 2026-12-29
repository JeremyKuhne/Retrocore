// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Acorn;
using Retrocore.Media.Atari;
using Retrocore.Media.Chd;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Writes a disk's or tape's image in another format that holds the same kind, and says what that format cannot hold.
/// </summary>
/// <remarks>
///  <para>
///   The disk is read as a drive would read it and written as a drive would save it, so a format's codec decides what is
///   lost. A TRS-80's or Color Computer's tape is written as the sound that the machine records, or as the bytes in it.
///   The image itself is never changed.
///  </para>
/// </remarks>
public static class ImageConverter
{
    /// <summary>
    ///  The name that DiskCopy gives a disk that is not a Macintosh's.
    /// </summary>
    internal const string NotMacintosh = "-not a Macintosh disk-";

    private const int AppleTrack = 16 * DosDisk.SectorSize;
    private const int BlockSize = 512;
    private const string CommentNote = "The image's comment is not kept.";
    private const string NameNote = "The VDK's name for the disk is not kept.";
    private const string MetaNote = "What the WOZ says of its disk, such as its title, is not kept.";
    private const string ExtraNote = "The 2MG's comment and creator data are not kept.";
    private const int Disk400K = DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize;

    /// <summary>
    ///  Writes an image in every other format that can hold some of it.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="extension">Its file's extension, with or without the dot, or null.</param>
    /// <param name="reading">How it reads, one of what <see cref="MediaRecognizer.Read"/> gives for it.</param>
    /// <returns>The images, without any that would be the same bytes; empty when there is no other format.</returns>
    /// <exception cref="InvalidDataException">The image cannot be read as a disk or tape.</exception>
    public static IReadOnlyList<ConvertedImage> All(byte[] image, string? extension, MediaReading reading)
    {
        List<ConvertedImage> images = [];
        foreach (ConversionTarget target in Writers(image, extension, reading))
        {
            try
            {
                EncodedImage encoded = target.Write();
                if (encoded.Bytes.AsSpan().SequenceEqual(image)) { continue; }
                images.Add(new(target.Format, target.Extension, encoded));
            }
            catch (Exception exception) when (IsRefusal(exception))
            {
                // The format has no place for a disk of this shape, or a tape of this length.
            }
        }

        return images;
    }

    /// <summary>
    ///  Writes an image in another format.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="extension">Its file's extension, with or without the dot, or null.</param>
    /// <param name="reading">How it reads, one of what <see cref="MediaRecognizer.Read"/> gives for it.</param>
    /// <param name="format">
    ///  The format's name or extension, with or without a dot, in any case. For a TRS-80's or Color Computer's disk
    ///  <c>dsk</c> is JVC, for an MSX's its sectors, and for an IPF of a Spectrum +3's or an Amstrad CPC's <c>EDSK</c>.
    /// </param>
    /// <returns>The image in that format.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image cannot be read as a disk or tape, or the format cannot hold it.
    /// </exception>
    public static ConvertedImage Convert(byte[] image, string? extension, MediaReading reading, string format)
    {
        ArgumentNullException.ThrowIfNull(format);
        IReadOnlyList<ConversionTarget> targets = Writers(image, extension, reading);

        // A floppy disk's .image is a DiskCopy image, and a ProFile's is not.
        string name = Normalize(format) is "IMAGE" && reading.Format is not (MediaRecognizer.ProFile or MediaRecognizer.ProFileDiskCopy)
            ? "DC42"
            : Normalize(format) is "IMA" ? PcDiskFormat.Name : Normalize(format);

        ConversionTarget target = targets.FirstOrDefault(target => string.Equals(target.Format, name, StringComparison.OrdinalIgnoreCase))
            ?? targets.FirstOrDefault(target => IsMeant(target) && string.Equals(target.Extension, name, StringComparison.OrdinalIgnoreCase))
            ?? throw new InvalidDataException(Refusal());

        try
        {
            return new(target.Format, target.Extension, target.Write());
        }
        catch (Exception exception) when (IsRefusal(exception))
        {
            throw new InvalidDataException($"{target.Format} cannot hold this image. {exception.Message}", exception);
        }

        // A dsk is an EDSK of a disk that is known to be a Spectrum's or a CPC's, which no other dsk is; for others an EDSK
        // must be named.
        bool IsMeant(ConversionTarget target) => target.Format == CpcDskFormat.Name
            ? reading.Format == IpfFormat.Name
            : target.Extension != "dsk" || reading.Format != CpcDskFormat.Name;

        string Refusal()
        {
            bool isSame = string.Equals(name, reading.Format, StringComparison.OrdinalIgnoreCase)
                || (name, reading.Format) is ("IMAGE", MediaRecognizer.ProFile) or ("DC42", MediaRecognizer.ProFileDiskCopy);

            if (isSame) { return $"The image is a {reading.Format} already."; }
            return targets.Count == 0
                ? "No other format holds this image."
                : $"The {reading.Format} image is not written as {name}. It is written as {string.Join(", ", targets.Select(target => target.Format))}.";
        }
    }

    // A codec's ways to say that its format has no place for a disk.
    private static bool IsRefusal(Exception exception) => exception is ArgumentException or InvalidDataException or InvalidOperationException;

    private static string Normalize(string? extension) => (extension ?? "").TrimStart('.').ToUpperInvariant();

    private static IReadOnlyList<ConversionTarget> Writers(byte[] image, string? extension, MediaReading reading)
    {
        ArgumentNullException.ThrowIfNull(image);
        ArgumentNullException.ThrowIfNull(reading);
        IReadOnlyList<ConversionTarget> targets = reading.Format switch
        {
            "WOZ" or "MOOF" when RecordedDisk35.IsImage(image) => Recorded(RecordedDisk35.Load(image, writable: true)),
            "WOZ" => DiskII(WozDisk.Load(image, writable: true), HasMeta(image) ? MetaNote : null),
            NibImage.Name => DiskII(NibImage.Read(image)),
            "DOS order" => DiskII(Sectors(image, "DO")),
            "ProDOS order" => DiskII(Sectors(image, "PO")),
            "D13" => DiskII(Sectors(image, "D13")),
            "2MG" => TwoImg(image),
            "DiskCopy 4.2" => DiskCopy(image),
            ChdImage.Name => HardDisk(ChdImage.Read(image)),
            ShrinkItArchive.Name => TwoImg(Wrap(ShrinkItArchive.ReadDisk(image), locked: false)),
            "ProDOS blocks" => Blocks(Wrap(image, locked: false), locked: false),
            "Macintosh blocks" when image.Length % BlockSize == 0 => Blocks(Wrap(image, locked: false), locked: false),
            "JV1" or "JV3" or "JVC" or MsaFormat.Name => Floppy(Whole(image, reading.Format), []),
            VdkFormat.Name => Floppy(Whole(image, reading.Format), [], VdkFormat.HasName(image) ? NameNote : null),
            "DMK" => Floppy(Whole(image, reading.Format), [], RestNote(image, DmkFormat.ImageLength(image))),
            StxFormat.Name => Floppy(StxFormat.Read(image), []),
            IpfFormat.Name when IpfFormat.IsForSpectrum(image) || IpfFormat.IsForCpc(image) => ProtectedThreeInch(IpfFormat.Read(image)),
            IpfFormat.Name => Protected(IpfFormat.Read(image)),
            CpcDskFormat.Name => [.. Floppy(CpcDskFormat.Read(image), []).Where(target => target.Format != CpcDskFormat.Name)],
            "IMD" => Floppy(ImdFormat.Read(image), [], HasImdComment(image) ? CommentNote : null),
            "TD0" => Floppy(TelediskFormat.Read(image), [], TelediskFormat.HasComment(image) ? CommentNote : null),
            "A2R" or ScpImage.Name or KryoFluxImage.Name => Flux(image, reading.Format),
            HfeFormat.Name => Cells(image),
            "Kaypro sectors" => [.. Floppy(Trs80DiskImage.ReadKaypro(image, ".img").Disk, [], RestNote(image, KayproLength(image))).Where(target => target.Format != "IMG")],
            MediaRecognizer.Ibm3740Sectors => [.. Floppy(Ibm3740Format.Read(image), []).Where(target => target.Format != "IMG")],
            StDiskFormat.Name when StDiskFormat.IsImage(image) => Floppy(StDiskFormat.Read(image), []),
            PcDiskFormat.Name when PcDiskFormat.IsImage(image) => Floppy(PcDiskFormat.Read(image), []),
            AdfsDiskFormat.Name or AdfsDiskFormat.InterleavedName when reading.Volumes.Count != 0 =>
                Floppy(
                    AdfsDiskFormat.Read(image, reading.Format),
                    AdfsVolumes.Losses(reading),
                    RestNote(image, AdfsDiskFormat.Sectors(image) * AdfsDiskFormat.SectorSize)),
            "SSD" or "DSD" => Floppy(AcornDiskImage.Read(image, reading.Format == "DSD"), []),
            "D64" or "G64" or "G71" or NibFormat.Name or NbzFormat.Name => Commodore(image),
            D81Format.Name when D81Format.IsD81(image) => Floppy(D81Format.Read(image), []),
            "ATR" or "ATX" or "XFD" => Atari(image),
            "DC42" or "IMAGE" => DiskCopy(image),
            MediaRecognizer.ProFile or MediaRecognizer.ProFileDiskCopy => ProFile(image),
            "CAS" or "WAV" when reading.Volumes is [AtariTapeFiles tape] => AtariCassette(tape),
            "UEF" => [],

            // Nothing plays on a blank tape.
            "CAS" or "WAV" when reading.Volumes is [ITapeVolume { Parts.Count: 0 }] => [],
            "TAP" when reading.Volumes is [AltairTapeFiles] => [],
            "CAS" when reading.Volumes.Count != 0 => [new("WAV", "wav", () => Sound(image, reading))],
            "WAV" when reading.Volumes is [CommodoreTapeFiles tape] => CommodoreTapeConverter.Targets(tape, image),
            "TAP" or "T64" when reading.Volumes is [TapeFiles tape] => CommodoreTapeConverter.Targets(tape, image),
            "WAV" => Recording(image, reading),
            "Trident T-80" or "Trident T-300" => [],
            "Altair 8-inch" or "Altair Minidisk" or "Diablo 31" or "Diablo 44" or "PDD1" or "PDD2" or "ADAM" or "DDP" or "TI99" or "D80" or "D82" => [],
            Ti99HardVolume.FileSystemName or FatVolumes.HardDisk or FatVolumes.PcHardDisk or AdfsVolumes.HardDisk => [],
            _ => Unread(image, Normalize(extension), reading.Format)
        };

        // An MSX's .dsk is its sectors alone: its drives refuse a JVC image's header.
        if (reading.Volumes.Any(volume => volume.FileSystem == "MSX-DOS"))
        {
            targets =
            [
                .. targets
                    .Where(target => target.Format != "JVC")
                    .Select(target => target.Format == StDiskFormat.Name ? target with { Extension = "dsk" } : target)
            ];
        }

        return [.. targets.Where(target => target.Format != reading.Format)];
    }

    // A tape as the machine records it.
    private static EncodedImage Sound(byte[] image, MediaReading reading)
    {
        bool isCoco = reading.Volumes[0] is CocoTapeFiles;
        byte[] wave = isCoco ? CocoSound.ToWave(image) : Trs80Sound.Write(image);
        byte[] heard = Tape(wave, isCoco);
        if (heard.AsSpan().SequenceEqual(image)) { return new(wave, []); }

        IReadOnlyList<string> lost = isCoco
            ? Lost(CocoTapeReader.Read(image), CocoTapeReader.Read(heard), "sound")
            : Lost(Trs80TapeReader.Read(image), Trs80TapeReader.Read(heard), "sound");

        return With(new(wave, lost), "What the image has beside its files can be other bytes when the sound is read.");
    }

    // The bytes in a recording. A file that is cut short there can take the next one's for its own when only the bytes
    // are left.
    private static EncodedImage Bytes(byte[] wave, bool isCoco)
    {
        const string Sound = "The recording itself: only the bytes that read from it are kept.";
        if (isCoco) { return new(Tape(wave, isCoco), [Sound]); }
        (byte[] tape, _, int[] starts) = Trs80Sound.Read(new(wave));
        return new(tape, [Sound, .. Lost(Trs80TapeReader.Read(tape, starts), Trs80TapeReader.Read(tape), "CAS")]);
    }

    // The files that do not read from the other image as they do from this one, whether they are whole here or not.
    private static List<string> Lost(IReadOnlyList<TapeRecording> files, IReadOnlyList<TapeRecording> others, string other)
    {
        List<string> lost = [];
        int next = 0;
        foreach (TapeRecording file in files)
        {
            int at = next;
            while (at < others.Count && !IsSame(file, others[at])) { at++; }
            if (at < others.Count) { next = at + 1; }
            else { lost.Add($"'{file.File.Path}' does not read from the {other} as it does here."); }
        }

        return lost;

        static bool IsSame(TapeRecording file, TapeRecording other) =>
            file.File == other.File && file.Contents is null == other.Contents is null && file.Contents.AsSpan().SequenceEqual(other.Contents);
    }

    private static List<ConversionTarget> Recording(byte[] image, MediaReading reading) => reading.Volumes switch
    {
        [] => throw new InvalidDataException("Retrocore finds no tape in this recording, so it is not converted."),
        [CocoTapeFiles or Trs80TapeFiles] =>
        [
            new("CAS", "cas", () => Bytes(image, reading.Volumes[0] is CocoTapeFiles))
        ],
        _ => []
    };

    private static byte[] Tape(byte[] wave, bool isCoco) => isCoco ? CocoSound.Read(new(wave)).Bytes : Trs80Sound.Read(new(wave)).Bytes;

    // An image in which no file system reads, such as a game's own disk, by its size and extension.
    private static IReadOnlyList<ConversionTarget> Unread(byte[] image, string kind, string format)
    {
        if (PcDiskFormat.IsPcExtension(kind) && PcDiskFormat.IsImage(image))
        {
            return Floppy(PcDiskFormat.Read(image), []);
        }

        // An Adam's .dsk has 160K too, with nothing to tell the two apart.
        bool adam = kind == "DSK" && image.Length == AdamDiskFormat.SingleSidedLength;
        bool diskII = !adam && image.Length % AppleTrack == 0 && image.Length / AppleTrack is >= 35 and <= 40;
        if (diskII && kind is "DSK" or "DO" or "PO") { return DiskII(Sectors(image, kind)); }
        if (kind is "PO" or "HDV" && image.Length != 0 && image.Length % BlockSize == 0)
        {
            return Blocks(Wrap(image, locked: false), locked: false);
        }

        return D67Format.IsD67(image) || D71Format.IsD71(image)
            ? Commodore(image)
            : throw new InvalidDataException(
                format switch
                {
                    "Unknown" or "DSK" or "IMG" => "Retrocore cannot tell what kind of disk this is, so it is not converted.",
                    "DO" or "PO" or "HDV" or "D13" or "D64" or "D67" or "D71" or D81Format.Name =>
                        $"This does not read as a {format} image, because of its size or damage, so it is not converted.",
                    StDiskFormat.Name => "This does not read as an Atari ST image, because of its size, so it is not converted.",
                    _ => $"Retrocore does not convert {format} images."
                });
    }

    // A floppy disk's image, whose format may only be its extension's word for one that is cut short or damaged.
    private static FloppyDisk Whole(byte[] image, string format)
    {
        try
        {
            return FloppyChanges.Read(image, format);
        }
        catch (InvalidDataException exception)
        {
            throw new InvalidDataException($"This does not read as a {format} image, so it is not converted. {exception.Message}", exception);
        }
    }

    private static WozDisk Sectors(byte[] image, string format) => DiskIIImage.Load(image, format, writable: true).Disk;

    private static IReadOnlyList<ConversionTarget> DiskII(WozDisk disk, string? extra = null)
    {
        MediumSnapshot snapshot = disk.Snapshot();
        SectorImage thirteen = SectorDiskReader.DecodeThirteenSector(disk);
        if (thirteen.SectorsRead > SectorDiskReader.Decode(disk, proDosOrder: false).SectorsRead)
        {
            return
            [
                new("WOZ", "woz", () => new WozCodec().Encode(snapshot)),
                new("D13", "d13", () => With(new(thirteen.Bytes, thirteen.Losses), [.. thirteen.Notes, extra, LockNote("D13", snapshot.WriteProtected)]))
            ];
        }

        return
        [
            new("WOZ", "woz", () => With(new WozCodec().Encode(snapshot), extra)),
            new("DSK", "dsk", () => Bare("DSK", proDosOrder: false)),
            new("DO", "do", () => Bare("DO", proDosOrder: false)),
            new("PO", "po", () => Bare("PO", proDosOrder: true)),
            new("2MG", "2mg", Contained)
        ];

        EncodedImage Bare(string name, bool proDosOrder) =>
            With(new SectorImageCodec(name, proDosOrder).Encode(snapshot), extra, LockNote(name, snapshot.WriteProtected));

        EncodedImage Contained()
        {
            EncodedImage sectors = new SectorImageCodec("PO", proDosOrder: true).Encode(snapshot);
            return With(sectors with { Bytes = Wrap(sectors.Bytes, snapshot.WriteProtected) }, extra);
        }
    }

    private static IReadOnlyList<ConversionTarget> TwoImg(byte[] image)
    {
        ReadOnlySpan<byte> data = TwoImgContainer.Data(image, out bool proDosOrder);
        bool locked = TwoImgContainer.IsLocked(image);
        if (data.Length % AppleTrack == 0 && data.Length / AppleTrack is >= 35 and <= 40)
        {
            WozDisk disk = SectorDiskConverter.Convert(data, proDosOrder, TwoImgContainer.DiskVolume(image) ?? 254);
            disk.IsWriteProtected = locked;
            return DiskII(disk, TwoImgContainer.HasExtraData(image) ? ExtraNote : null);
        }

        return proDosOrder ? Blocks(image, locked) : throw new InvalidDataException("A 2MG block image must hold its blocks in ProDOS order.");
    }

    // A hard disk whose machine may be any, as its sectors alone.
    private static List<ConversionTarget> HardDisk(byte[] sectors)
    {
        return [Bare("HDA"), Bare("IMG"), Bare("HDV")];

        ConversionTarget Bare(string name) => new(name, name.ToLowerInvariant(), () => new(sectors, []));
    }

    // A 3.5-inch or hard disk, from a 2MG of its blocks.
    private static List<ConversionTarget> Blocks(byte[] twoImg, bool locked)
    {
        _ = TwoImgContainer.Read(twoImg, out ReadOnlySpan<byte> data, out _);
        byte[] blocks = data.ToArray();
        string? extra = TwoImgContainer.HasExtraData(twoImg) ? ExtraNote : null;
        List<ConversionTarget> targets =
        [
            new("PO", "po", () => Bare("PO", blocks)),
            new("HDV", "hdv", () => Bare("HDV", blocks)),
            new("2MG", "2mg", () => new(twoImg, []))
        ];

        AddRecorded(targets, blocks.Length, () => WithLock(blocks, locked), extra);
        if (blocks.Length is Disk400K or Disk400K * 2)
        {
            (string name, byte kind) = DiskCopyLabel(blocks);
            targets.Add(new("DC42", "dc42", () => Bare("DC42", DiskCopyImage.Create(name, blocks, [], kind).ToImage())));
        }
        else if (DiskCopyMfmImage.IsSize(blocks.Length))
        {
            targets.Add(new("DC42", "dc42", () => Bare("DC42", DiskCopyMfmImage.Write(blocks, DiskCopyLabel(blocks).Name))));
        }

        return targets;

        EncodedImage Bare(string name, byte[] file) => With(new(file, []), extra, LockNote(name, locked));
    }

    // A Lisa's hard disk. No other format has a place for its tags, and it is of no use without them.
    private static IReadOnlyList<ConversionTarget> ProFile(byte[] image)
    {
        (TaggedBlockDevice blocks, ProFileImageCodec codec) = ProFileImageCodec.Load(image);
        string? named = codec.Name is "" or ProFileImageCodec.DefaultName ? null : $"DiskCopy's name for the disk, \"{codec.Name}\", is not kept.";
        return
        [
            new(MediaRecognizer.ProFile, "image", () => With(new(ProFileImage.ToRawImage(blocks), []), named)),
            new(MediaRecognizer.ProFileDiskCopy, "dc42", () => new(ProFileImage.ToDiskCopyImage(blocks, codec.Name), []))
        ];
    }

    private static MediumSnapshot WithLock(byte[] blocks, bool locked)
    {
        Disk35Disk disk = Disk35Disk.Load(blocks);
        disk.IsWriteProtected = locked;
        return disk.Snapshot();
    }

    // The images of tracks that can be of a disk of some size.
    private static void AddRecorded(List<ConversionTarget> targets, int size, Func<MediumSnapshot> snapshot, string? extra)
    {
        if (size is not (Disk400K or Disk400K * 2) && size != Disk35Disk.BlocksOf(Disk35Format.Mfm1440) * BlockSize)
        {
            return;
        }

        if (size <= Disk400K * 2)
        {
            targets.Add(new("WOZ", "woz", () => With(new RecordedDisk35Codec(isMoof: false).Encode(snapshot()), extra)));
        }

        targets.Add(new("MOOF", "moof", () => With(new RecordedDisk35Codec(isMoof: true).Encode(snapshot()), extra)));
    }

    // A 3.5-inch disk's tracks, whose sectors alone the other formats have.
    private static List<ConversionTarget> Recorded(RecordedDisk35 disk)
    {
        MediumSnapshot snapshot = disk.Snapshot();
        List<ConversionTarget> targets =
        [
            new("PO", "po", () => Blocks("PO")),
            new("HDV", "hdv", () => Blocks("HDV")),
            new("2MG", "2mg", () => Blocks("2MG")),
            new("DC42", "dc42", DiskCopy)
        ];

        AddRecorded(targets, Disk35Disk.BlocksOf(disk.Format) * BlockSize, () => snapshot, extra: null);
        return targets;

        EncodedImage DiskCopy()
        {
            string name = DiskCopyLabel(RecordedSectors35.Read(disk).Data).Name;
            return Encode(new DiskCopyCodec("DC42") { Name = name }, "DC42");
        }

        EncodedImage Blocks(string format)
        {
            IImageCodec codec = BlockImageCodec.For(format) ?? throw new ArgumentException($"{format} holds no blocks.", nameof(format));
            EncodedImage encoded = codec.Encode(snapshot);

            // The codec only notes the tags that it leaves out. They are a loss here, so its notes are made again.
            encoded = new(encoded.Bytes, [.. encoded.Losses, .. LostTags(RecordedSectors35.Read(disk).Tags)])
            {
                Notes = disk.OtherChunksNotes
            };

            return With(encoded, LockNote(format, snapshot.WriteProtected && !codec.KeepsLock));
        }

        EncodedImage Encode(IImageCodec codec, string format) =>
            With(codec.Encode(snapshot), LockNote(format, snapshot.WriteProtected && !codec.KeepsLock));
    }

    // A DiskCopy disk, whose tags no other format here has a place for.
    private static List<ConversionTarget> DiskCopy(byte[] image)
    {
        if (DiskCopyMfmImage.IsImage(image))
        {
            (Disk35Disk mfm, string name) = DiskCopyMfmImage.Read(image);
            return DiskCopy(mfm.ToImage(), name, [], mfm.Snapshot);
        }

        DiskCopyImage disk = DiskCopyImage.Load(image);
        return DiskCopy(disk.Data.ToArray(), disk.Name, LostTags(disk.Tags), disk.Snapshot);
    }

    private static IReadOnlyList<string> LostTags(ReadOnlySpan<byte> tags)
    {
        int tagged = 0;
        for (int sector = 0; sector < tags.Length / DiskCopyImage.TagSize; sector++)
        {
            ReadOnlySpan<byte> own = tags.Slice(sector * DiskCopyImage.TagSize, DiskCopyImage.TagSize);
            if (own.ContainsAnyExcept((byte)0)) { tagged++; }
        }

        return tagged == 0
            ? []
            : [$"The tags of {tagged} sector{(tagged == 1 ? "" : "s")}, which a Macintosh or Lisa keeps beside the data."];
    }

    private static List<ConversionTarget> DiskCopy(byte[] blocks, string name, IReadOnlyList<string> losses, Func<MediumSnapshot> snapshot)
    {
        string? named = name is "" or NotMacintosh || name == DiskCopyLabel(blocks).Name
            ? null
            : $"DiskCopy's name for the disk, \"{name}\", is not kept.";

        List<ConversionTarget> targets =
        [
            new("PO", "po", () => With(new(blocks, losses), named)),
            new("HDV", "hdv", () => With(new(blocks, losses), named)),
            new("2MG", "2mg", () => With(new(Wrap(blocks, locked: false), losses), named))
        ];

        // A disk of tracks has the tags too. The codec itself notes that a 400K or 800K disk loses DiskCopy's name. It
        // can't for a 1.4 MB one, whose snapshot is without it.
        AddRecorded(targets, blocks.Length, snapshot, DiskCopyMfmImage.IsSize(blocks.Length) ? named : null);
        return targets;
    }

    // The name and format byte DiskCopy gives a disk. A Macintosh's master directory, in the third block, starts with
    // its file system's signature and has the volume's name at 36; Inside Macintosh, volumes II and IV.
    private static (string Name, byte Format) DiskCopyLabel(ReadOnlySpan<byte> blocks)
    {
        bool single = blocks.Length == Disk400K;
        ReadOnlySpan<byte> directory = blocks.Slice(2 * BlockSize, BlockSize);
        return directory[36] is > 0 and < 28 && BinaryPrimitives.ReadUInt16BigEndian(directory) is 0xD2D7 or 0x4244
            ? (System.Text.Encoding.Latin1.GetString(directory.Slice(37, directory[36])), single ? (byte)0x02 : (byte)0x22)
            : (NotMacintosh, single ? (byte)0x02 : (byte)0x24);
    }

    private static List<ConversionTarget> Flux(byte[] image, string format)
    {
        List<string> leftOut = [];
        (WozDisk? diskII, RecordedDisk35? disk35) = AppleFlux.Read(image, format, leftOut);
        IReadOnlyList<ConversionTarget>? recorded = diskII is not null
            ? DiskII(diskII)
            : disk35 is not null
                ? Recorded(disk35)
                : CommodoreFlux.Read(image, format, leftOut) is { } commodore ? Commodore(commodore) : null;

        AtariDisk? sectors = recorded is null ? AtariFlux.Read(image, format, leftOut: leftOut) : null;
        if (sectors is not null) { recorded = Atari(sectors); }
        if (recorded is not null)
        {
            string[] lost =
            [
                sectors is null
                    ? "The recording itself: only one turn of each track is kept, as the bits that read from it."
                    : "The recording itself: only the sectors that read from it are kept.",
                .. FluxImage.Notes(image, format),
                .. leftOut
            ];

            return [.. recorded.Select(target => new ConversionTarget(target.Format, target.Extension, () => Turn(target.Write())))];

            EncodedImage Turn(EncodedImage encoded) => new(encoded.Bytes, [.. lost, .. encoded.Losses])
            {
                Notes = encoded.Notes
            };
        }

        (FloppyDisk disk, IReadOnlyList<FluxTrack> tracks, IReadOnlyList<string> notes) = FluxImage.Decode(image, format);
        return disk.Tracks().Any(track => track.Sectors.Count != 0)
            ? Floppy(disk, ["The recording itself: only the sectors that read from it are kept.", .. notes, .. MediaRecognizer.LostSectors(tracks)])
            : throw new InvalidDataException($"No sectors read from the {format} recording, so it is not converted.");
    }

    // An image of a track's cells can have sectors that don't read, and weak bits.
    private static List<ConversionTarget> Cells(byte[] image)
    {
        (FloppyDisk disk, IReadOnlyList<FluxTrack> tracks, IReadOnlyList<string> notes) = HfeFormat.Decode(image);
        string[] none = disk.Tracks().Any() ? [] : ["No FM or MFM sectors read from the image."];
        return Floppy(disk, [.. none, .. notes, .. MediaRecognizer.LostSectors(tracks)]);
    }

    // A copy-protected disk's, which an STX holds as it was read.
    private static List<ConversionTarget> Protected(FloppyDisk disk) =>
        [new(StxFormat.Name, "stx", () => StxFormat.Encode(disk)), .. Floppy(disk, [])];

    // A copy-protected Spectrum +3's or CPC's disk's, whose dsk is an EDSK: it comes before JVC.
    private static List<ConversionTarget> ProtectedThreeInch(FloppyDisk disk) =>
    [
        new(CpcDskFormat.Name, "dsk", () => CpcDskFormat.Encode(disk)),
        .. Protected(disk).Where(target => target.Format != CpcDskFormat.Name)
    ];

    // A disk of sectors. JVC comes before JV1, so it is what the extension dsk makes.
    private static List<ConversionTarget> Floppy(FloppyDisk disk, IReadOnlyList<string> lost, string? extra = null)
    {
        lost = [.. lost, .. disk.SectorsWithoutData(unread: false)];
        MediumSnapshot snapshot = disk.Snapshot();
        List<ConversionTarget> targets =
        [
            new("DMK", "dmk", () => Encode("DMK")),
            new("IMD", "imd", () => Encode("IMD")),
            new(HfeFormat.Name, "hfe", () => Encode(HfeFormat.Name))
        ];

        // A 1581's sectors would be out of order in the formats that have the sides as other computers do.
        if (D81Format.IsDisk(disk))
        {
            targets.Add(new(D81Format.Name, "d81", () => Lose(D81Format.Encode(disk), D81Format.Name, keepsLock: false)));
            return targets;
        }

        targets.AddRange(
        [
            new("JV3", "jv3", () => Encode("JV3")),
            new("JVC", "dsk", () => Encode("JVC"))
        ]);

        // These have one shape of track each, so a disk with none of it would come out empty.
        List<FloppySector> sectors = [.. disk.Tracks().SelectMany(track => track.Sectors)];
        if (sectors.Any(sector => !sector.DoubleDensity && sector.Data.Length == 256 && sector.Sector < 10))
        {
            targets.Add(new("JV1", "jv1", () => Encode("JV1")));
        }

        if (sectors.Count != 0 && sectors.All(sector => !sector.DoubleDensity && sector.Data.Length == 256 && sector.Sector < 10))
        {
            targets.Add(new("SSD", "ssd", () => Acorn("SSD")));
            if (disk.Sides > 1) { targets.Add(new("DSD", "dsd", () => Acorn("DSD"))); }
        }

        if (AdfsVolumes.Read(disk, make: null) is { Space.Total: int total })
        {
            string name = total == AdfsDiskFormat.LargestSectors ? AdfsDiskFormat.InterleavedName : AdfsDiskFormat.Name;
            targets.Add(new(name, name.ToLowerInvariant(), () => Lose(AdfsDiskFormat.Encode(disk, name), name, keepsLock: false)));
        }

        if (sectors.Any(sector => sector.DoubleDensity && sector.Data.Length == JvcFormat.SectorSize))
        {
            targets.Add(new(VdkFormat.Name, "vdk", () => Encode(VdkFormat.Name)));
        }

        if (sectors.Any(sector => sector.DoubleDensity && sector.Data.Length == 512))
        {
            // A Kaypro's image has the extension too, whose sectors have other numbers.
            targets.Add(PcDiskFormat.HasTracks(disk)
                ? new(PcDiskFormat.Name, "img", () => Encode(PcDiskFormat.Name))
                : new("IMG", "img", () => Encode("IMG")));

            targets.Add(new(StDiskFormat.Name, "st", () => Encode(StDiskFormat.Name)));
            targets.Add(new(MsaFormat.Name, "msa", () => Encode(MsaFormat.Name)));
            targets.Add(new(CpcDskFormat.Name, "dsk", () => Encode(CpcDskFormat.Name)));
        }

        if (sectors.Count != 0
            && disk.Sides == 1
            && disk.Cylinders <= Ibm3740Format.Tracks
            && sectors.All(sector => !sector.DoubleDensity && sector.Data.Length == Ibm3740Format.SectorSize))
        {
            targets.Add(new("IMG", "img", () => Encode(Ibm3740Format.Name)));
        }

        return targets;

        EncodedImage Encode(string name)
        {
            FloppyImageCodec codec = FloppyImageCodec.For(name, [])
                ?? throw new ArgumentException($"{name} holds no floppy disk.", nameof(name));

            return Lose(codec.Encode(snapshot), name, codec.KeepsLock);
        }

        EncodedImage Acorn(string name)
        {
            EncodedImage encoded = new AcornDiskCodec(name).Encode(snapshot);

            // The catalogue's count of sectors, which says how many tracks the disk should have.
            int tracks = ((((encoded.Bytes[256 + 6] & 3) << 8) | encoded.Bytes[256 + 7]) + 9) / 10;
            string[] unmade = disk.Cylinders >= tracks ? [] : [$"The tracks from {disk.Cylinders} have no sectors, and are written as zeros."];
            return Lose(new(encoded.Bytes, [.. encoded.Losses, .. unmade]), name, keepsLock: false);
        }

        EncodedImage Lose(EncodedImage encoded, string name, bool keepsLock) => With(
            encoded with { Losses = [.. lost, .. encoded.Losses] },
            extra,
            LockNote(name, snapshot.WriteProtected && !keepsLock));
    }

    private static IReadOnlyList<ConversionTarget> Commodore(byte[] image)
    {
        (CommodoreDisk disk, CommodoreDiskCodec? codec, _) = CommodoreDiskCodec.LoadAny(image);
        return Commodore(disk, codec);
    }

    private static IReadOnlyList<ConversionTarget> Commodore(CommodoreDisk disk, CommodoreDiskCodec? codec = null)
    {
        MediumSnapshot snapshot = disk.Snapshot();

        // A D67 is DOS 1's layout, of 20 sectors on tracks 18 to 24, where a D64's DOS 2 has 19; the disk was one's.
        string[] formats = disk.Back is not null
            ? ["G71", "D71", "G64", "D64"]
            : codec is not null && codec.Format != "G64" ? ["G64"] : ["G64", Lost("D67") < Lost("D64") ? "D67" : "D64"];

        return [.. formats.Select(name => new ConversionTarget(name, name.ToLowerInvariant(), () => new CommodoreDiskCodec(name).Encode(snapshot)))];

        int Lost(string name) => new CommodoreDiskCodec(name).Encode(snapshot).Losses.Count;
    }

    private static IReadOnlyList<ConversionTarget> AtariCassette(AtariTapeFiles tape)
    {
        return [new("CAS", "cas", () => Encode("CAS")), new("WAV", "wav", () => Encode("WAV"))];

        EncodedImage Encode(string format)
        {
            AtariTape recorded = tape.Recorded;
            const int Longest = 45 * 60;
            if (format == "WAV" && recorded.Duration > Longest)
            {
                throw new InvalidDataException("The tape plays for more than 45 minutes.");
            }

            EncodedImage encoded = new AtariTapeCodec(format).Encode(recorded.Snapshot());
            return tape.HasSound
                ? encoded with { Losses = [.. encoded.Losses, "The sound that the recording has beside the files."] }
                : encoded;
        }
    }

    private static List<ConversionTarget> Atari(byte[] image)
    {
        // An ATR's 16-byte header counts its data in 16s.
        string? rest = AtariDisk.IsAtr(image)
            ? RestNote(image, 16 + (((image[6] << 16) | BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(2))) * 16))
            : null;

        return Atari(AtariDisk.Load(image), rest);
    }

    // An ATX has the tracks of a disk that has them.
    private static List<ConversionTarget> Atari(AtariDisk disk, string? rest = null)
    {
        MediumSnapshot snapshot = disk.Snapshot();
        string[] lost = disk.Tracks is { } tracks ? [.. AtxFormat.Losses(tracks)] : [];
        List<ConversionTarget> targets = [new("ATR", "atr", () => Encode("ATR")), new("XFD", "xfd", () => Encode("XFD"))];
        if (disk.Tracks is not null)
        {
            targets.Insert(0, new("ATX", "atx", () => With(new(snapshot.Image.ToArray(), lost), rest, LockNote("ATX", snapshot.WriteProtected))));
        }

        return targets;

        EncodedImage Encode(string name)
        {
            AtariDiskCodec codec = AtariDiskCodec.For(name) ?? throw new ArgumentException($"{name} holds no Atari disk.", nameof(name));
            return With(codec.Encode(snapshot), rest, LockNote(name, snapshot.WriteProtected && !codec.KeepsLock));
        }
    }

    // An IMD's first line is its version and date, and anything after it, up to $1A, is a comment.
    private static bool HasImdComment(ReadOnlySpan<byte> image)
    {
        int end = image.IndexOf((byte)0x1A);
        int line = image[..Math.Max(end, 0)].IndexOf((byte)'\n');
        return line >= 0 && image[line..end].ContainsAnyExcept("\r\n "u8);
    }

    // A WOZ's chunks follow its 12-byte header, each a name, a length and that many bytes.
    private static bool HasMeta(ReadOnlySpan<byte> image)
    {
        for (long offset = 12; offset + 8 <= image.Length;)
        {
            ReadOnlySpan<byte> chunk = image[(int)offset..];
            if (chunk.StartsWith("META"u8)) { return true; }
            offset += 8 + BinaryPrimitives.ReadUInt32LittleEndian(chunk[4..]);
        }

        return false;
    }

    // A new 2MG of blocks in ProDOS's order.
    private static byte[] Wrap(ReadOnlySpan<byte> blocks, bool locked) =>
        TwoImgContainer.Create((uint)(blocks.Length / BlockSize)).Wrap(blocks, locked);

    // What follows a disk in its image, as some tools leave.
    private static string? RestNote(byte[] image, int length) =>
        image.Length > length ? $"The {image.Length - length} bytes after the disk's own are not kept." : null;

    private static int KayproLength(byte[] image) =>
        image.Length >= KayproFormat.DoubleSidedLength ? KayproFormat.DoubleSidedLength : KayproFormat.SingleSidedLength;

    private static string? LockNote(string format, bool locked) => locked ? $"{format} does not keep the disk's lock." : null;

    private static EncodedImage With(EncodedImage encoded, params string?[] notes) =>
        encoded with { Notes = [.. encoded.Notes, .. notes.OfType<string>()] };
}
