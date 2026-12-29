// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  An Apple II NIB image, made here as a program that reads the Disk II's latch makes one, reads as the disk it is of.
/// </summary>
[TestClass]
public sealed class NibImageTests
{
    private const ushort Marker = 0x07;
    private const byte MarkerValue = 0x5A;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  A capture that starts anywhere on each track, and so goes on past one turn, gives back every sector, and tracks as
    ///  long as the disk's, but for one cut in a gap.
    /// </summary>
    /// <param name="sectors">13 or 16.</param>
    [TestMethod]
    [DataRow(16)]
    [DataRow(13)]
    public void CapturedTracksAreOneTurn(int sectors)
    {
        byte[] image = new byte[35 * sectors * 256];
        new Random(sectors).NextBytes(image);

        // Sectors whose bytes make long runs of $FF in their fields, which are not self-sync.
        for (int index = 0; index < 256; index++)
        {
            image[(sectors * 256) + index] = (byte)((index & 1) == 0 ? 0xFF : 0);
        }

        WozDisk disk = Disk(image);
        WozDisk read = NibImage.Read(Capture(disk));

        SectorImage found = sectors == 13 ? SectorDiskReader.DecodeThirteenSector(read) : SectorDiskReader.Decode(read, proDosOrder: false);
        found.Bytes.Should().Equal(image);
        found.Losses.Should().BeEmpty();
        found.Notes.Should().BeEmpty();
        read.IsDirty.Should().BeFalse();
        int whole = 0;
        for (int track = 0; track < 35; track++)
        {
            // Only the bits left over at the end of a track that is not whole bytes differ, unless all that repeats is the
            // gap, which is longer then.
            int longer = (read.Track(track * 4)?.BitCount ?? 0) - (disk.Track(track * 4)?.BitCount ?? 0);
            longer.Should().BeGreaterThan(-10);
            if (longer < 10) { whole++; }
        }

        whole.Should().BeGreaterThan(25);
    }

    /// <summary>
    ///  Wherever in a sector a capture starts, every sector reads, and the sectors' nibbles have no bits between them, so
    ///  they can be written over.
    /// </summary>
    /// <param name="sectors">13 or 16.</param>
    [TestMethod]
    [DataRow(16)]
    [DataRow(13)]
    public void CapturesStartAnywhereInASector(int sectors)
    {
        // Sectors full of runs of $FF.
        byte[] image = new byte[35 * sectors * 256];
        for (int index = 0; index < image.Length; index += 2) { image[index] = 0xFF; }
        byte[] changed = [.. image.Select(value => (byte)~value)];
        WozDisk disk = Disk(image);

        // A sector takes no more than 490 bytes on a track, and each of an image's 35 tracks starts at its own.
        for (int first = 0; first < 490; first += 35)
        {
            WozDisk read = NibImage.Read(Capture(disk, track => first + track));
            SectorImage found = sectors == 13 ? SectorDiskReader.DecodeThirteenSector(read) : SectorDiskReader.Decode(read, proDosOrder: false);
            found.Unreadable.Should().BeEmpty();
            found.Bytes.Should().Equal(image);
            if (sectors == 16) { WozSectors.Replace(read.Export(), image, changed).Should().NotBeEmpty(); }
        }
    }

    /// <summary>
    ///  Self-sync bytes get back the 0 bits that the latch drops: two, or one on a 13-sector disk, and none in a field.
    /// </summary>
    [TestMethod]
    public void SelfSyncBytesAreWider()
    {
        byte[] image = Repeated([0xFF, 0xFF, 0xFF, 0xFF, 0xD5, 0xAA, 0x96, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xDE, 0xAA, 0xEB, 0xFF, 0xFF, 0xB5, 0x96]);
        DiskTrack track = NibImage.Read(image).Track(0) ?? throw new AssertFailedException("No track.");

        // FF FF FF FF of ten bits, D5 AA 96, eight FFs and DE AA EB of eight, two FFs, too few to be self-sync, B5 96.
        track.Bits[..14].ToArray().Should().Equal(0xFF, 0x3F, 0xCF, 0xF3, 0xFC, 0xD5, 0xAA, 0x96, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF);
        track.Bits.Slice(14, 9).ToArray().Should().Equal(0xFF, 0xFF, 0xDE, 0xAA, 0xEB, 0xFF, 0xFF, 0xB5, 0x96);

        image = Repeated([0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xD5, 0xAA, 0xB5, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA, 0xAA]);
        track = NibImage.Read(image).Track(0) ?? throw new AssertFailedException("No track.");
        track.Bits[..12].ToArray().Should().Equal(0xFF, 0x7F, 0xBF, 0xDF, 0xEF, 0xF7, 0xFB, 0xFD, 0xFE, 0xD5, 0xAA, 0xB5);
    }

    /// <summary>
    ///  Bytes that no disk gives are left out: a track of zeros is unformatted, and an image of nothing else is refused, as
    ///  one of another length is.
    /// </summary>
    [TestMethod]
    public void OtherBytesAreNotTheDisks()
    {
        byte[] image = Capture(Disk(new byte[35 * 16 * 256]));
        image.AsSpan(34 * NibImage.TrackLength).Clear();
        image.AsSpan(33 * NibImage.TrackLength + 6400, 256).Clear();
        NibImage.IsNib(image).Should().BeTrue();
        WozDisk disk = NibImage.Read(image);
        disk.Track(34 * 4).Should().BeNull();
        SectorDiskReader.Decode(disk, proDosOrder: false).Unreadable.Should().Equal("Track 34 is not formatted.");

        NibImage.IsNib(new byte[NibImage.Length]).Should().BeFalse();
        FluentActions.Invoking(() => NibImage.Read(new byte[NibImage.Length])).Should().Throw<InvalidDataException>().WithMessage("*no disk bytes*");
        // A track with a few bytes is as it is.
        image.AsSpan(34 * NibImage.TrackLength, 100).Fill(0x96);
        (NibImage.Read(image).Track(34 * 4)?.BitCount).Should().Be(100 * 8);
        FluentActions.Invoking(() => NibImage.Read(new byte[143_360])).Should().Throw<InvalidDataException>().WithMessage("*143,360*");
    }

    /// <summary>
    ///  Its files list and its sectors read, whatever its extension; it is changed only after it is converted.
    /// </summary>
    /// <param name="sectors">13 or 16.</param>
    [TestMethod]
    [DataRow(16)]
    [DataRow(13)]
    public void FilesReadAndConvert(int sectors)
    {
        byte[] image = DosDisk.Create(new byte[3 * sectors * 256], [DosFile.Binary("MAZE", 0x2000, [1, 2, 3])], sectors);
        byte[] nib = Capture(Disk(image));
        MediaReading reading = MediaRecognizer.Read(nib, ".nib").Should().ContainSingle().Subject;
        reading.Format.Should().Be("NIB");
        MediaRecognizer.Read(nib, extension: null)[0].Format.Should().Be("NIB");
        IEditableVolume volume = reading.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<IEditableVolume>().Subject;
        volume.Read("MAZE").Should().Equal(1, 2, 3);
        volume.Invoking(disk => disk.Delete("MAZE")).Should().Throw<InvalidDataException>().WithMessage($"A NIB image is only read. Convert it to {(sectors == 13 ? "WOZ or D13" : "WOZ or DSK")} to change it.");

        (ImageMetadata.Read(".nib", nib)["fileSystem"]?.GetValue<string>()).Should().Be(sectors == 13 ? "DOS 3.2" : "DOS 3.3");

        RawDisk raw = RawDisk.Open(nib, ".nib");
        raw.CanWrite.Should().BeFalse();
        raw.Invoking(disk => disk.WriteSector(0, new byte[256])).Should().Throw<InvalidDataException>().WithMessage("*only reads NIB*");
        raw.Sectors.Should().HaveCount(35 * sectors);

        string format = sectors == 13 ? "d13" : "dsk";
        ImageConverter.Convert(nib, ".nib", reading, format).Image.Bytes.Should().Equal(image);
        byte[] woz = ImageConverter.Convert(nib, ".nib", reading, "woz").Image.Bytes;
        ImageConverter.Convert(woz, ".woz", MediaRecognizer.Read(woz, ".woz")[0], format).Image.Bytes.Should().Equal(image);
        if (sectors == 13) { return; }

        // The converted disk's sectors change in place, so its fields have no bits between their nibbles.
        IEditableVolume changed = (IEditableVolume)MediaRecognizer.Read(woz, ".woz")[0].Volumes[0];
        MediaRecognizer.Read(changed.Write("NEW", [4, 5]), ".woz")[0].Volumes[0].List().Should().HaveCount(2);
    }

    /// <summary>
    ///  An Apple IIe starts DOS from one, and a drive takes one that saves as a WOZ, not back to the NIB.
    /// </summary>
    /// <param name="sectors">13 for DOS 3.2, or 16 for DOS 3.3.</param>
    [TestMethod]
    [DataRow(16)]
    [DataRow(13)]
    public void DosStarts(int sectors)
    {
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath(sectors == 13 ? "Dos32.asm" : "Dos33.asm", s_inputs), master: false)
            .Sections[0]
            .Bytes
            .ToArray();

        BasicProgram hello = BasicProgram.Parse($"10 POKE {Marker},{MarkerValue}\n", BasicDialect.AppleSoft).Program
            ?? throw new AssertFailedException("The greeting program doesn't parse.");

        byte[] image = DosDisk.Create(
            sectors == 13 ? DosDisk.Dos32Tracks(dos) : DosDisk.Dos33Tracks(dos),
            [DosFile.AppleSoft("HELLO", hello.ToImage(address: 0x0801))],
            sectors);

        LoadedDisk loaded = DiskIIImage.Load(Capture(Disk(image)), ".nib", writable: true);
        loaded.Codec.Should().BeNull();
        loaded.Format.Should().Be("NIB");
        loaded.Disk.IsWriteProtected.Should().BeFalse();

        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        machine.Bus.DiskII.SetFirmware(SdkModules.BuildDiskII(sectors, s_inputs));
        machine.Drives[0].Info.Formats.Should().Contain("nib");
        machine.Drives[0].Info.SaveFormats.Should().NotContain("nib");
        machine.Drives[0].Insert(loaded.Disk, "captured", loaded.Format);
        for (int second = 0; second < 15 && machine.Bus.Peek(Marker) != MarkerValue; second++)
        {
            machine.Run(BasicMachines.IIeClock);
        }

        machine.Bus.Peek(Marker).Should().Be(MarkerValue, "HELLO ran");
    }

    /// <summary>
    ///  A disk that was recorded from a real one, its gaps as DOS's own formatter left them, gives the same sectors by
    ///  way of a NIB image.
    /// </summary>
    /// <param name="folder">Its folder with the external test data.</param>
    /// <param name="name">Its name.</param>
    [TestMethod]
    [DataRow("iie-disks", "DOS 3.2 System Master.woz")]
    [DataRow("wizardry-disks", "Wizardry1 v2.1 - boot.woz")]
    public void RecordedDisksReadTheSame(string folder, string name)
    {
        string path = TestMedia.PathOf(folder, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"No {path}."); }
        WozDisk disk = WozDisk.Load(File.ReadAllBytes(path));
        WozDisk read = NibImage.Read(Capture(disk));
        SectorImage expected = Sectors(disk);
        SectorImage found = Sectors(read);
        found.Bytes.Should().Equal(expected.Bytes);
        found.Unreadable.Should().Equal(expected.Unreadable);
    }

    private static SectorImage Sectors(WozDisk disk)
    {
        SectorImage sectors = SectorDiskReader.Decode(disk, proDosOrder: false);
        SectorImage thirteen = SectorDiskReader.DecodeThirteenSector(disk);
        return thirteen.Unreadable.Count < sectors.Unreadable.Count ? thirteen : sectors;
    }

    private static WozDisk Disk(byte[] image) => image.Length == 35 * 13 * 256
        ? SectorDiskConverter.ConvertThirteenSector(image)
        : SectorDiskConverter.Convert(image, proDosOrder: false);

    /// <summary>
    ///  Captures a disk as a NIB image: each track's bytes as they come from the latch, from a place of its own.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image.</returns>
    internal static byte[] Capture(WozDisk disk) => Capture(disk, track => track * 1300);

    private static byte[] Capture(WozDisk disk, Func<int, int> start)
    {
        byte[] image = new byte[NibImage.Length];
        for (int track = 0; track < 35; track++)
        {
            DiskTrack bits = disk.Track(track * 4) ?? throw new AssertFailedException($"Track {track} is not formatted.");
            int position = 0;
            int skipped = 0;
            for (int index = 0; index < NibImage.TrackLength;)
            {
                int value = 0;
                while (value < 0x80) { value = (value << 1) | (bits.ReadBit(position++ % bits.BitCount) ? 1 : 0); }

                // The first bytes only bring the reader into step.
                if (skipped++ < 1000 + start(track)) { continue; }
                image[(track * NibImage.TrackLength) + index++] = (byte)value;
            }
        }

        return image;
    }

    // An image whose first track starts with some bytes and goes on with others, and whose other tracks are unformatted.
    private static byte[] Repeated(byte[] start)
    {
        byte[] image = new byte[NibImage.Length];
        image.AsSpan(0, NibImage.TrackLength).Fill(0x9A);
        start.CopyTo(image, 0);
        return image;
    }
}
