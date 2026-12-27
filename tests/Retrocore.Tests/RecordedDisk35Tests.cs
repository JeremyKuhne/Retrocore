// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  WOZ images of 3.5-inch disks and MOOF images: the files, their sectors, and the machines that use them.
/// </summary>
[TestClass]
public class RecordedDisk35Tests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The run's context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-recorded35-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    private static byte[] Bytes(int count, int seed)
    {
        byte[] bytes = new byte[count];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    private static DiskCopyImage Sectors(int sides) => DiskCopyImage.Create(
        "",
        Bytes(sides * 800 * 512, seed: 1),
        Bytes(sides * 800 * 12, seed: 2),
        DiskCopyImage.MacintoshFormat(sides));

    /// <summary>
    ///  The files have what the references lay out, at their places.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    /// <param name="isMoof">Whether the image is a MOOF.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr400, false)]
    [DataRow(Disk35Format.Gcr800, false)]
    [DataRow(Disk35Format.Gcr400, true)]
    [DataRow(Disk35Format.Gcr800, true)]
    [DataRow(Disk35Format.Mfm1440, true)]
    public void FilesAreAsTheReferencesHaveThem(Disk35Format format, bool isMoof)
    {
        bool isMfm = format == Disk35Format.Mfm1440;
        int sides = format == Disk35Format.Gcr400 ? 1 : 2;
        RecordedDisk35 disk = isMfm
            ? RecordedSectors35.Record(Disk35Disk.Load(Bytes(2880 * 512, seed: 1)), isMoof)
            : RecordedSectors35.Record(Sectors(sides), isMoof);

        disk.IsDirty.Should().BeFalse();
        byte[] image = disk.ToImage();
        RecordedDisk35.IsImage(image).Should().BeTrue();
        byte[] signature = [.. isMoof ? "MOOF"u8 : "WOZ2"u8, 0xFF, 0x0A, 0x0D, 0x0A];
        image.AsSpan(0, 8).SequenceEqual(signature).Should().BeTrue();
        BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(8)).Should().Be(WozCrc.Compute(image.AsSpan(12)));
        image.AsSpan(12, 4).SequenceEqual("INFO"u8).Should().BeTrue();
        image[20].Should().Be(isMoof ? (byte)1 : (byte)2);
        image[21].Should().Be(!isMoof || format == Disk35Format.Gcr800 ? (byte)2 : isMfm ? (byte)3 : (byte)1);
        image[isMoof ? 24 : 59].Should().Be(isMfm ? (byte)8 : (byte)16);
        if (!isMoof) { image[57].Should().Be((byte)sides); }
        image.AsSpan(80, 4).SequenceEqual("TMAP"u8).Should().BeTrue();
        for (int place = 0; place < 160; place++)
        {
            byte entry = image[88 + place];
            entry.Should().Be(sides == 1 && place % 2 == 1 ? (byte)0xFF : (byte)(place * sides / 2));
        }

        image.AsSpan(248, 4).SequenceEqual("TRKS"u8).Should().BeTrue();
        image[256].Should().Be(3, "the first track is at the fourth block");
        int bits = BinaryPrimitives.ReadInt32LittleEndian(image.AsSpan(260));
        bits.Should().Be(isMfm ? 200_000 : (sides == 1 ? 489_600 : 500_000) * 60 / 394);
        image[258].Should().Be((byte)((((bits + 7) / 8) + 511) / 512));

        RecordedDisk35 again = RecordedDisk35.Load(image, writable: true);
        again.Format.Should().Be(format);
        again.IsMoof.Should().Be(isMoof);
        again.ToImage().Should().Equal(image);
        RecordedSectors35 sectors = RecordedSectors35.Read(again);
        sectors.Unread().Should().BeEmpty();
        sectors.Data.Should().Equal(Bytes(sides * (isMfm ? 1440 : 800) * 512, seed: 1));
        if (!isMfm) { sectors.Tags.Should().Equal(Bytes(sides * 800 * 12, seed: 2)); }

        // The lock goes in the file's flag.
        again.IsWriteProtected = true;
        byte[] locked = again.ToImage();
        locked[22].Should().Be(1);
        RecordedDisk35.Load(locked, writable: true).IsWriteProtected.Should().BeTrue();
        Action write = () => again.SetTrack(0, 0, [0xFF], 8);
        write.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Tracks of times keep them, and chunks that are not used here stay.
    /// </summary>
    /// <param name="isMoof">Whether the image is a MOOF.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FluxAndOtherChunksStay(bool isMoof)
    {
        byte[] flux = [.. Bytes(9000, seed: 3).Select(value => Math.Max(value, (byte)20))];
        byte[] image = SonyDriveTests.WithFlux(flux, isMoof).ToImage();
        byte[] chunk = [.. "META"u8, 13, 0, 0, 0, .. "title\tA disk\n"u8];
        byte[] whole = [.. image, .. chunk];
        whole.AsSpan(8, 4).Clear();
        RecordedDisk35 disk = RecordedDisk35.Load(whole, writable: true);
        (disk.Track(0, 0)?.Flux.SequenceEqual(flux)).Should().BeTrue();
        byte[] again = disk.ToImage();
        again.AsSpan(12).SequenceEqual(whole.AsSpan(12)).Should().BeTrue();

        int place = BinaryPrimitives.ReadUInt16LittleEndian(again.AsSpan(20 + (isMoof ? 40 : 46))) * 512;
        again.AsSpan(place, 4).SequenceEqual("FLUX"u8).Should().BeTrue();
        BinaryPrimitives.ReadUInt16LittleEndian(again.AsSpan(20 + (isMoof ? 42 : 48))).Should().Be(18);
        (ImageMetadata.Read(isMoof ? ".moof" : ".woz", again)["title"]?.GetValue<string>()).Should().Be("A disk");

        // The other image has the times too, but not what the file says of the disk.
        MediaReading reading = MediaRecognizer.Read(again).Should().ContainSingle().Subject;
        EncodedImage other = ImageConverter.Convert(again, extension: null, reading, isMoof ? "woz" : "moof").Image;
        RecordedDisk35 converted = RecordedDisk35.Load(other.Bytes);
        converted.IsMoof.Should().Be(!isMoof);
        (converted.Track(0, 0)?.Flux.SequenceEqual(flux)).Should().BeTrue();
        other.Notes.Should().ContainSingle().Which.Should().Contain("title");
        BlockImageCodec.For("PO")?.Encode(disk.Snapshot()).Notes.Should().ContainSingle().Which.Should().Contain("title");
        DiskCopyCodec.For(".dc42")?.Encode(disk.Snapshot()).Notes.Should().ContainSingle().Which.Should().Contain("title");
        ImageConverter.Convert(again, extension: null, reading, "po").Image.Notes.Should().ContainSingle();
        ImageConverter.Convert(again, extension: null, reading, "dc42").Image.Notes.Should().ContainSingle();
    }

    /// <summary>
    ///  Files that are damaged, or of other disks, are refused with what is wrong.
    /// </summary>
    [TestMethod]
    public void DamagedFilesAreRefused()
    {
        byte[] moof = RecordedSectors35.Record(Sectors(sides: 1), isMoof: true).ToImage();
        Refused(image => image[2000] ^= 1, "*checksum*");
        Refused(image => Zeroed(image)[21] = 4, "*Twiggy*");
        Refused(image => Zeroed(image)[21] = 9, "*3.5-inch disk*");
        Refused(image => Zeroed(image)[88] = 200, "*past its last*");
        Refused(image => Zeroed(image)[257] = 0xFF, "*not in the file*");
        Refused(image => Zeroed(image)[24] = 0, "*shorter than*");
        Refused(image => Zeroed(image)[80] = 0, "*lacks*");
        Action cut = () => RecordedDisk35.Load(Zeroed([.. moof])[..200_000]);
        cut.Should().Throw<InvalidDataException>();
        Action old = () => RecordedDisk35.Load([.. "WOZ1"u8, .. new byte[2000]]);
        old.Should().Throw<InvalidDataException>().WithMessage("*WOZ 1*");
        // A turn of flux that no disk takes, and tracks that share one so long that they could not be written apart.
        Action slow = () => SonyDriveTests.WithFlux([.. Enumerable.Repeat((byte)255, 12_600), 1], isMoof: true);
        slow.Should().Throw<InvalidDataException>().WithMessage("*longer than a turn*");
        Refused(Overlap, "*longer than any disk's*");

        // Without the chunk's place in INFO the map of bits is the one to use.
        byte[] unnamed = SonyDriveTests.WithFlux([.. Enumerable.Repeat((byte)32, 1000)], isMoof: true).ToImage();
        Zeroed(unnamed)[20 + 40] = 0;
        RecordedDisk35.Load(unnamed).Track(0, 0).Should().BeNull();
        byte[] older = SonyDriveTests.WithFlux([.. Enumerable.Repeat((byte)32, 1000)], isMoof: false).ToImage();
        Zeroed(older)[20] = 2;
        RecordedDisk35.Load(older).Track(0, 0).Should().BeNull();
        MediaRecognizer.Read(Zeroed([.. moof])[..200_000]).Should().ContainSingle().Which.Volumes.Should().BeEmpty();

        void Refused(Action<byte[]> damage, string message)
        {
            byte[] image = [.. moof];
            damage(image);
            Action load = () => RecordedDisk35.Load(image);
            load.Should().Throw<InvalidDataException>().WithMessage(message);
        }

        static void Overlap(byte[] image)
        {
            Zeroed(image).AsSpan(88, 160).Clear();
            BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(258), 201);
            BinaryPrimitives.WriteInt32LittleEndian(image.AsSpan(260), 201 * 4096);
        }

        static byte[] Zeroed(byte[] image)
        {
            image.AsSpan(8, 4).Clear();
            return image;
        }
    }

    /// <summary>
    ///  A volume's change goes into the tracks, over the sectors that it changes alone, with their tags on a Macintosh's
    ///  disk; a locked image, and one that lacks a sector, are not changed.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="kilobytes">What it holds, or 0 for its own size.</param>
    [TestMethod]
    [DataRow("prodos", ".woz", 800)]
    [DataRow("prodos", ".woz", 400)]
    [DataRow("mac400", ".moof", 0)]
    [DataRow("mac800", ".moof", 0)]
    [DataRow("mac1440", ".moof", 0)]
    public void FilesChangeInPlace(string kind, string extension, int kilobytes)
    {
        NewImageKind disk = NewImage.Kinds.Single(candidate => candidate.Id == kind);
        byte[] image = NewImage.Create(disk, extension, "WORK", kilobytes == 0 ? null : kilobytes);
        byte[] contents = Bytes(20_000, seed: 5);
        byte[] changed = Volume(image).Write("NEW.FILE", contents, new(kind == "prodos" ? "$04" : null, Address: null));
        IMediaVolume volume = Volume(changed);
        volume.Read(volume.List().Single(file => file.Name == "NEW.FILE").Path).Should().StartWith(contents);

        RecordedDisk35 before = RecordedDisk35.Load(image);
        RecordedDisk35 after = RecordedDisk35.Load(changed);
        int same = Enumerable.Range(0, 160).Count(place => before.Track(place / 2, place % 2)?.Matches(after.Track(place / 2, place % 2)) == true);
        same.Should().BeGreaterThan(before.Sides * 60, "only the tracks with the changes are other ones");
        if (kind is "mac400" or "mac800")
        {
            // As the same change gives them to a DiskCopy image that has tags.
            DiskCopyImage copy = RecordedSectors35.Read(before).ToDiskCopy();
            RecordedSectors35.Read(after).Tags.Should().NotEqual(copy.Tags.ToArray());
        }

        byte[] locked = [.. image];
        locked[22] = 1;
        locked.AsSpan(8, 4).Clear();
        Action write = () => Volume(locked).Write("NEW.FILE", contents, new(Type: null, Address: null));
        write.Should().Throw<IOException>().WithMessage("*write-protected*");

        // A side of a track with nothing on it.
        byte[] lacking = [.. image];
        lacking[88 + 158] = 0xFF;
        lacking.AsSpan(8, 4).Clear();
        MediaRecognizer.Read(lacking, extension)[0].Notes.Should().Contain(note => note.StartsWith("Track 79", StringComparison.Ordinal));
        write = () => Volume(lacking).Write("NEW.FILE", contents, new(Type: null, Address: null));
        write.Should().Throw<InvalidDataException>().WithMessage("Not all of the*");

        IEditableVolume Volume(byte[] from) =>
            MediaRecognizer.Read(from, extension)[0].Volumes[0] as IEditableVolume ?? throw new AssertFailedException("It has no volume to change.");
    }

    /// <summary>
    ///  The sectors read and write by their places, one that a track starts in the middle of among them.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    [TestMethod]
    [DataRow(Disk35Format.Gcr800)]
    [DataRow(Disk35Format.Mfm1440)]
    public void SectorsAreWrittenOver(Disk35Format format)
    {
        bool isMfm = format == Disk35Format.Mfm1440;
        byte[] data = Bytes(Disk35Disk.BlocksOf(format) * 512, seed: 6);
        RecordedDisk35 disk = RecordedSectors35.Record(Disk35Disk.Load(data), isMoof: true);

        // The first track starts a third of the way into a sector.
        DiskTrack track = disk.Track(0, 0)?.Cells ?? throw new AssertFailedException("No track.");
        int turned = track.BitCount - 3000;
        byte[] rotated = new byte[track.Bits.Length];
        for (int bit = 0; bit < track.BitCount; bit++)
        {
            int from = (bit + turned) % track.BitCount;
            if ((track.Bits[from >> 3] & (0x80 >> (from & 7))) != 0) { rotated[bit >> 3] |= (byte)(0x80 >> (bit & 7)); }
        }

        disk.SetTrack(0, 0, rotated, track.BitCount);
        byte[] image = disk.ToImage();
        int perTrack = isMfm ? 18 : 12;
        for (int sector = 0; sector < perTrack; sector++)
        {
            byte[] contents = Bytes(512, seed: 100 + sector);
            contents.CopyTo(data, sector * 512);
            RawDisk raw = RawDisk.Open(image, ".moof");
            raw.Sectors.Should().HaveCount(data.Length / 512);
            raw.Sectors[sector].Number.Should().Be(isMfm ? sector + 1 : sector);
            image = raw.WriteSector(sector, contents);
        }

        RecordedSectors35 read = RecordedSectors35.Read(RecordedDisk35.Load(image));
        read.Unread().Should().BeEmpty();
        read.Data.Should().Equal(data);
    }

    /// <summary>
    ///  A disk of sectors goes to tracks and back, tags and all where the other format has them, and what a format lacks
    ///  is listed.
    /// </summary>
    [TestMethod]
    public void DisksConvertBothWays()
    {
        DiskCopyImage copy = Sectors(sides: 2);
        byte[] dc42 = copy.ToImage();
        EncodedImage moof = Convert(dc42, "dc42", "moof");
        moof.Losses.Should().BeEmpty();
        Convert(moof.Bytes, "moof", "dc42").Bytes.AsSpan(0x54).SequenceEqual(dc42.AsSpan(0x54)).Should().BeTrue();
        EncodedImage po = Convert(moof.Bytes, "moof", "po");
        po.Bytes.Should().Equal(copy.Data.ToArray());
        po.Losses.Should().ContainSingle().Which.Should().Contain("tags of 1600 sectors");
        byte[] woz = Convert(moof.Bytes, "moof", "woz").Bytes;
        RecordedSectors35.Read(RecordedDisk35.Load(woz)).Tags.Should().Equal(copy.Tags.ToArray());

        // A 2MG's lock is the image's.
        byte[] twoImg = TwoImgContainer.Create(1600).Wrap(copy.Data, locked: true);
        byte[] fromTwoImg = Convert(twoImg, "2mg", "woz").Bytes;
        fromTwoImg[22].Should().Be(1);
        TwoImgContainer.IsLocked(Convert(fromTwoImg, "woz", "2mg").Bytes).Should().BeTrue();

        // A protected disk's own tracks have no sectors to keep.
        RecordedDisk35 protection = RecordedDisk35.Load(woz, writable: true);
        protection.SetTrack(5, 1, Bytes(9000, seed: 7), 72_000);
        Convert(protection.ToImage(), "woz", "po").Losses.Should().HaveCount(2).And.HaveElementAt(0, "Track 5, side 1 has no sectors that read.");

        // An MFM disk has a MOOF's kind alone.
        byte[] pc = Bytes(2880 * 512, seed: 8);
        MediaReading reading = MediaRecognizer.Read(pc, ".po")[0];
        ImageConverter.All(pc, ".po", reading).Select(converted => converted.Format).Should().Contain("MOOF").And.NotContain("WOZ");
        byte[] mfm = ImageConverter.Convert(pc, ".po", reading, "moof").Image.Bytes;
        Convert(mfm, "moof", "hdv").Bytes.Should().Equal(pc);

        static EncodedImage Convert(byte[] image, string extension, string format) =>
            ImageConverter.Convert(image, extension, MediaRecognizer.Read(image, extension)[0], format).Image;
    }

    /// <summary>
    ///  A new disk with nothing on it is of the size its kind says, and is formatted as a disk of that size.
    /// </summary>
    [TestMethod]
    public void BlankDisksAreFormatted()
    {
        byte[] woz = New("blank-35", ".woz");
        RecordedDisk35.Load(woz).Track(0, 0).Should().BeNull();
        ImageFormatter.Kinds(woz, ".woz").Select(kind => kind.Id).Should().Equal("prodos", "pascal-35");
        byte[] formatted = ImageFormatter.Format(woz, ".woz", NewImage.Kinds.Single(kind => kind.Id == "prodos"), "EMPTY");
        MediaRecognizer.Read(formatted, ".woz")[0].Volumes[0].Space?.Total.Should().Be(1600);

        // Again, to its own size, and as what it is.
        formatted = ImageFormatter.Format(formatted, ".woz");
        RecordedDisk35.Load(formatted).Format.Should().Be(Disk35Format.Gcr800);

        foreach ((string blank, string system) in ((string, string)[])[("blank-35-400", "mac400"), ("blank-35", "mac800"), ("blank-35-1440", "mac1440")])
        {
            byte[] moof = New(blank, ".moof");
            ImageFormatter.Kinds(moof, ".moof").Select(kind => kind.Id).Should().Equal(system);
        }

        static byte[] New(string id, string extension) =>
            NewImage.Create(NewImage.Unformatted.Single(kind => kind.Id == id), extension);
    }

    /// <summary>
    ///  An Apple IIgs starts a WOZ in the 3.5-inch drive that <c>diskImage</c> goes in, saves what is written to it in
    ///  the WOZ and in the formats of its blocks, and keeps it when it stops.
    /// </summary>
    [TestMethod]
    public void AnAppleIIgsSavesAWoz()
    {
        string path = Path.Join(s_root, "iigs.woz");
        byte[] file = RecordedSectors35.Record(Sectors(sides: 2), isMoof: false).ToImage();
        File.WriteAllBytes(path, file);
        using Apple2gsDebugTarget target = Launch(path);
        DiskPort35Drive drive = (DiskPort35Drive)target.Devices.Installed[0];
        drive.Media.Should().Be(new Machines.Devices.MediaState(path, "WOZ", WriteProtected: false, Changed: false));
        RecordedDisk35 disk = drive.Medium as RecordedDisk35 ?? throw new AssertFailedException("No disk of tracks.");
        disk.WriteBit(40, 1, 12345, transition: true);
        disk.WriteBit(40, 1, 12346, transition: true);
        drive.Media?.Changed.Should().BeTrue();

        // What changed is told by its side, in the disk's history.
        HistoryComparison comparison = HistoryDifferences.Compare(RecordedDisk35.WozSnapshotKind, file, disk.ToImage());
        comparison.Changed.Should().Equal("40 side 1");
        byte[] changed = disk.ToImage();

        // The journal keeps it for the next machine.
        string id = $"recorded-{Guid.NewGuid():N}";
        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal([drive], journal), close: true);
        using Apple2gsDebugTarget next = Launch(path);
        journal = Open(id);
        MediaActions.Recover([next.Devices.Installed[0]], journal).Should().BeEmpty();
        drive = (DiskPort35Drive)next.Devices.Installed[0];
        (drive.Medium as RecordedDisk35)?.ToImage().Should().Equal(changed);

        MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
        File.ReadAllBytes(path).Should().Equal(changed);
        journal.Commit(MediaActions.Journal([drive], journal), close: true);

        string blocks = Path.Join(s_root, "iigs.po");
        JsonObject lossy = new() { ["path"] = blocks, ["acceptLosses"] = true };
        MediaActions.Save(drive, lossy).String("outcome").Should().Be("saved");
        new FileInfo(blocks).Length.Should().Be(1600 * 512);

        // A disk of blocks saves as a WOZ too.
        next.Devices.DeviceAction(drive, "insert", new JsonObject { ["path"] = blocks });
        string again = Path.Join(s_root, "again.woz");
        MediaActions.Save(drive, new JsonObject { ["path"] = again }).String("outcome").Should().Be("saved");
        RecordedSectors35.Read(RecordedDisk35.Load(File.ReadAllBytes(again))).Data.Should().Equal(File.ReadAllBytes(blocks));

        static Apple2gsDebugTarget Launch(string image)
        {
            JsonObject args = new() { ["diskImage"] = image, ["controllers"] = false };
            Apple2gsRoms.GiveOrSkip(args, Apple2gsRomVersion.Rom01);
            return Apple2gsDebugTarget.Launch(args);
        }

        static RecoveryJournal Open(string id)
        {
            List<string> problems = [];
            return RecoveryJournal.Open(id, problems) ?? throw new AssertFailedException(string.Join(" ", problems));
        }
    }

    /// <summary>
    ///  Each ROM starts a WOZ of a 3.5-inch disk, and Apple's firmware formats one with nothing on its tracks but
    ///  block 0's, writes a block and reads it back.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void IIgsFirmwareFormatsAWoz(Apple2gsRomVersion version)
    {
        byte[] program = Apple2gsDiskTests.FormattingProgram();
        RecordedDisk35 disk = RecordedSectors35.Record(Disk35Disk.Load(program), isMoof: false);
        RecordedDisk35 bare = RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: false);
        RecordedTrack35 first = disk.Track(0, 0) ?? throw new AssertFailedException("No track.");
        bare.SetTrack(0, 0, first.Cells.Bits, first.Cells.BitCount);

        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.Bus.MegaII.Disks.Drive35(drive: 1).Insert(bare);
        machine.RunUntil(new string('G', 40), seconds: 120);
        RecordedDisk35 formatted = machine.Bus.MegaII.Disks.Drive35(drive: 1).Medium as RecordedDisk35 ?? throw new AssertFailedException("No disk.");
        RecordedSectors35 sectors = RecordedSectors35.Read(formatted);
        sectors.Unread().Should().BeEmpty();
        sectors.Data.AsSpan(5 * 512, 256).SequenceEqual(program.AsSpan(256, 256)).Should().BeTrue();
        sectors.Data.AsSpan(6 * 512).ContainsAnyExcept((byte)0).Should().BeFalse();
    }

    /// <summary>
    ///  Macintoshes start MOOFs of the disks that their drives read.
    /// </summary>
    /// <param name="id">The model.</param>
    /// <param name="format">The kind of disk.</param>
    [TestMethod]
    [DataRow("mac512k", Disk35Format.Gcr400)]
    [DataRow("macplus", Disk35Format.Gcr800)]
    [DataRow("macsefdhd", Disk35Format.Mfm1440)]
    public void MacintoshesStartAMoof(string id, Disk35Format format)
    {
        // Boot blocks whose program goes round in a loop.
        byte[] data = new byte[Disk35Disk.BlocksOf(format) * 512];
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE, 0, 0, 0x44]).CopyTo(data, 0);
        MacintoshMachine machine = MacRoms.LoadMachine(id switch
        {
            "mac512k" => MacModel.Mac512K,
            "macplus" => MacModel.MacPlus,
            _ => MacModel.MacSEFdhd
        });

        RecordedDisk35 disk = RecordedSectors35.Record(Disk35Disk.Load(data), isMoof: true);
        machine.Bus.Drives.Internal.Insert(disk, "loop.moof", "MOOF");
        const uint RomStart = 0x40_0000;
        for (int second = 0; second < 60 && machine.Processor.Registers.ProgramCounter >= RomStart; second++)
        {
            machine.Run(MacintoshMachine.ClocksPerSecond);
        }

        // To the end of an instruction of the loop's, out of any interrupt.
        for (int i = 0; i == 0 || (i < 10_000 && machine.Processor.Registers.ProgramCounter >= RomStart); i++)
        {
            machine.StepInstruction();
        }

        machine.Processor.Registers.ProgramCounter.Should().BeLessThan(RomStart);
        int address = (int)machine.Processor.Registers.ProgramCounter;
        machine.Bus.Ram.Slice(address, 2).ToArray().Should().Equal([0x60, 0xFE], "it is the disk's loop");
    }

    /// <summary>
    ///  Apple's System 6.0.8 starts a Macintosh SE from a MOOF, and what the Finder writes goes in its tracks.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void TheFinderWritesAMoof()
    {
        DiskCopyImage source = MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img");
        source.IsWriteProtected = false;
        RecordedDisk35 disk = RecordedSectors35.Record(source, isMoof: true);
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacSE);
        machine.Bus.Drives.Internal.Insert(disk);
        machine.Run(60 * MacintoshMachine.ClocksPerSecond);
        foreach (char command in "ON")
        {
            machine.Bus.Keyboard.Type(MacKeyboard.CommandA + command - 'A').Should().BeTrue();
            machine.Run(10 * MacintoshMachine.ClocksPerSecond);
        }

        machine.Bus.Keyboard.Type(MacKeyboard.CommandA + 'E' - 'A').Should().BeTrue();
        machine.Run(20 * MacintoshMachine.ClocksPerSecond);
        machine.Bus.Drives.Internal.Medium.Should().BeNull();
        RecordedSectors35 sectors = RecordedSectors35.Read(disk);
        sectors.Unread().Should().BeEmpty();
        MediaReading reading = MediaRecognizer.Read(disk.ToImage(), ".moof").Should().ContainSingle().Subject;
        reading.Volumes[0].List().Should().Contain(file => file.Name == "Empty Folder");
        sectors.Tags.Should().NotEqual(source.Tags.ToArray());
    }
}
