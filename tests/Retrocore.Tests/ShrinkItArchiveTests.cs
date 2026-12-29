// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Volumes;
using static Retrocore.Tests.ShrinkItTestArchive;

namespace Retrocore.Tests;

/// <summary>
///  Reading ShrinkIt archives, and the disks in them. The archives are packed here, by the file type note for NuFX and what real
///  archives showed of it.
/// </summary>
[TestClass]
public sealed class ShrinkItArchiveTests
{
    private const int Stored = 0;
    private const int Lzw1 = 2;
    private const int Lzw2 = 3;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-shrinkit-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A disk unpacks to its blocks from each compression, whose chunks are stored, runs, codes or both.
    /// </summary>
    /// <param name="format">The compression.</param>
    /// <param name="version">The record's version: 3 has a checksum of the disk.</param>
    /// <param name="binaryII">Whether a Binary II header is before the archive.</param>
    [TestMethod]
    [DataRow(Stored, 3, false)]
    [DataRow(Lzw1, 0, false)]
    [DataRow(Lzw1, 3, true)]
    [DataRow(Lzw2, 1, true)]
    [DataRow(Lzw2, 3, false)]
    public void ADiskUnpacks(int format, int version, bool binaryII)
    {
        byte[] disk = Mixed();
        byte[] file = Archive([Disk("GAMES", disk, format, version)], binaryII);
        ShrinkItArchive.IsArchive(file).Should().BeTrue();
        ShrinkItArchive archive = ShrinkItArchive.Open(file);
        archive.Problem.Should().BeNull();
        ShrinkItRecord record = archive.Disks.Should().ContainSingle().Which;
        record.Name.Should().Be("GAMES");
        record.DiskLength.Should().Be(disk.Length);
        record.ReadDisk().Should().Equal(disk);
    }

    /// <summary>
    ///  Codes and runs are these bytes exactly, worked out by hand.
    /// </summary>
    [TestMethod]
    public void TheCompressionIsAsShrinkItHasIt()
    {
        // 4,096 As are 16 runs of 256: $DB, A, 255, 16 times. As codes of 9 bits: the three bytes, then four strings of
        // two and three of them that the codes before have made, and then the bytes that are left.
        byte[] runs = [.. Enumerable.Repeat((byte[])[0xDB, 0x41, 0xFF], 16).SelectMany(run => run)];
        byte[] plain = [0, 0xDB, 48, 0, .. runs];
        Blocks(plain, Lzw2, blocks: 8).Should().Equal(Enumerable.Repeat((byte)0x41, 4096));

        // 9-bit codes with the lowest bit first: $0DB, $041 and $0FF are $DB $82 $FC $03.
        List<int> codes = [0x0DB, 0x041, 0x0FF, 0x101, 0x103, 0x102, 0x104];
        for (int at = 12; at < 48; at++) { codes.Add(runs[at]); }
        byte[] packed = Codes(codes, _ => 9);
        packed[..3].Should().Equal(0xDB, 0x82, 0xFC);
        byte[] coded = [0, 0xDB, 48, 0x80, (byte)(packed.Length + 4), 0, .. packed];
        Blocks(coded, Lzw2, blocks: 8).Should().Equal(Enumerable.Repeat((byte)0x41, 4096));

        // The length of the codes is not relied on: some archives have its bytes the wrong way round.
        (coded[4], coded[5]) = (coded[5], coded[4]);
        Blocks(coded, Lzw2, blocks: 8).Should().Equal(Enumerable.Repeat((byte)0x41, 4096));
    }

    /// <summary>
    ///  The disk's file system lists from its archive, a change to it is refused, and it converts to its blocks. A disk of
    ///  DOS 3.3 is in ProDOS's order in an archive too.
    /// </summary>
    /// <param name="isDos">Whether the disk is DOS 3.3's.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ADiskIsBrowsedAndConverted(bool isDos)
    {
        byte[] disk = Blank(isDos);
        byte[] file = Archive([Disk("", disk, Lzw2, 3)]);
        MediaReading reading = MediaRecognizer.Read(file, ".sdk").Should().ContainSingle().Which;
        reading.Format.Should().Be("ShrinkIt");
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Which;
        volume.FileSystem.Should().Be(isDos ? "DOS 3.3" : "ProDOS");
        ImageConverter.Convert(file, ".sdk", reading, "po").Image.Bytes.Should().Equal(disk);
        RawDisk sectors = RawDisk.Open(file, ".sdk", reading);
        sectors.Format.Should().Be("ShrinkIt");
        sectors.Sectors.Should().HaveCount(560);

        IEditableVolume editable = volume.Should().BeAssignableTo<IEditableVolume>().Which;
        FluentActions.Invoking(() => editable.Write("HELLO", (byte[])[1, 2, 3])).Should().Throw<InvalidDataException>().WithMessage("*only read*");
    }

    /// <summary>
    ///  Several disks are listed as images, and neither they nor files are a disk to convert.
    /// </summary>
    [TestMethod]
    public void SeveralDisksAreFiles()
    {
        byte[] first = Mixed();
        byte[] two = Archive([Disk("A", first, Lzw2, 3), Packed("READ.ME", [65]), Disk("A", Blank(isDos: true), Lzw1, 3)]);
        MediaReading reading = MediaRecognizer.Read(two, ".shk").Should().ContainSingle().Which;
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Which;
        volume.List().Select(file => (file.Name, file.Type, file.Length)).Should()
            .Equal(("A.po", "Disk", 143360L), ("READ.ME", "TXT", 1L), ("A 2.po", "Disk", 143360L));

        volume.Export("A.po").Name.Should().Be("A.po");
        volume.Read("A.po").Should().Equal(first);
        FluentActions.Invoking(() => ImageConverter.Convert(two, ".shk", reading, "po")).Should()
            .Throw<InvalidDataException>().WithMessage("*not one disk*");
    }

    /// <summary>
    ///  Files are listed in the directories of their paths, whatever separates those, with their types, dates and locks.
    /// </summary>
    [TestMethod]
    public void FilesAreListedInDirectories()
    {
        byte[] text = [.. Enumerable.Range(0, 5000).Select(value => (byte)(value * value))];
        byte[] archive = Archive(
        [
            Packed("STARTUP", [1, 2, 3], type: 0xFC, aux: 0x801),
            Packed("Docs:One/Two", text, separator: ':'),
            Packed("DOCS:DEEP:LOCKED", [], access: 0x21, separator: '?'),
            Packed("STARTUP", [4], type: 0xB3, aux: 0xDB07),
            Packed("..", [5], type: 6),
            Item("EMPTY.DIR", [new(1, 0, Stored, [], 0)], 3)
        ]);

        MediaReading reading = MediaRecognizer.Read(archive, ".shk").Should().ContainSingle().Which;
        reading.Notes.Should().BeEmpty();
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Which;
        (volume.FileSystem, volume.Name, volume.Space).Should().Be(("ProDOS", "", null));
        volume.List().Select(file => (file.Path, file.Type)).Should().Equal(
            ("STARTUP", "BAS"), ("Docs", "DIR"), ("STARTUP#2", "$B3"), (".%2E", "BIN"), ("EMPTY.DIR", "DIR"));

        volume.List("docs").Select(file => file.Path).Should().Equal("Docs/One:Two", "Docs/DEEP");
        MediaFile startup = volume.List()[0];
        (startup.Length, startup.Address, startup.TypeCode, startup.Locked).Should().Be((3, 0x801, 0xFC, false));
        startup.Modified.Should().Be(new DateTime(1988, 6, 29, 15, 7, 0));
        MediaFile locked = volume.List("Docs/DEEP").Should().ContainSingle().Which;
        (locked.Locked, locked.Length).Should().Be((true, 0));
        volume.Read("Docs/One:Two").Should().Equal(text);
        volume.Read("Docs/DEEP/LOCKED").Should().BeEmpty();
        volume.Export("STARTUP#2").Name.Should().Be("STARTUP#B3DB07");
        volume.Should().NotBeAssignableTo<IEditableVolume>();
    }

    /// <summary>
    ///  A file with a resource fork is copied out with both forks, and onto a ProDOS disk as the same file.
    /// </summary>
    [TestMethod]
    public void AFileKeepsItsForks()
    {
        byte[] archive = Archive([Packed("TOOLS:Editor", [1, 2, 3], type: 0xB3, aux: 0x1234, resources: [9, 8], separator: ':')]);
        IMediaVolume volume = MediaRecognizer.Read(archive, ".shk")[0].Volumes[0];
        MediaFile editor = volume.List("TOOLS").Should().ContainSingle().Which;
        (editor.Length, editor.ResourceLength).Should().Be((3, 2));
        HostFile copy = volume.Export("tools/editor");
        copy.Name.Should().Be("Editor.bin");
        MacBinaryFile? file = MacBinaryFile.From(volume, "tools/editor");
        file.Should().NotBeNull();
        file.Name.Should().Be("Editor");
        file.Contents.Should().Equal(1, 2, 3);
        file.Attributes.Should().NotBeNull();
        file.Attributes.Resources.ToArray().Should().Equal(9, 8);
        file.Attributes.ProDosType.Should().Be((0xB3, 0x1234));

        IEditableVolume disk = MediaRecognizer.Read(Blank(isDos: false), ".po")[0].Volumes[0].Should().BeAssignableTo<IEditableVolume>().Which;
        file.IsFor(disk).Should().BeTrue();
        byte[] changed = disk.Write("EDITOR", file.Contents, new(Macintosh: file.Attributes));
        IMediaVolume after = MediaRecognizer.Read(changed, ".po")[0].Volumes[0];
        MediaFile written = after.List().Should().ContainSingle().Which;
        (written.TypeCode, written.Address, written.ResourceLength).Should().Be((0xB3, 0x1234, 2));
    }

    /// <summary>
    ///  A file that is damaged or packed in another way says so in the list, and the others read.
    /// </summary>
    [TestMethod]
    public void AFileThatDoesNotReadSaysSo()
    {
        byte[] archive = Archive(
        [
            Item("SQUEEZED", [new(2, 0, 1, [1, 2, 3], 100)], 3),
            Packed("GOOD", [1]),
            Packed("CUT", new byte[100], resources: new byte[2000])
        ]);

        IMediaVolume volume = MediaRecognizer.Read(archive[..^10], ".shk")[0].Volumes[0];
        volume.List().Select(file => file.Problem is null).Should().Equal(false, true, false);
        volume.List()[0].Problem.Should().Contain("compression 1");
        volume.List()[2].Problem.Should().Contain("cut short");
        volume.Read("GOOD").Should().Equal(1);
        volume.Read("CUT").Should().HaveCount(100);
        FluentActions.Invoking(() => volume.Export("CUT")).Should().Throw<InvalidDataException>();
        FluentActions.Invoking(() => volume.Read("SQUEEZED")).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Many files of one name are listed, more than any archive has are refused, and a path of very many parts goes only so
    ///  deep.
    /// </summary>
    [TestMethod]
    public void HostileNamesAreListed()
    {
        byte[] one = Item("A", [new(2, 0, Stored, [], 0)], 1);
        byte[] deep = Item(string.Join('/', Enumerable.Repeat("B", 400)), [new(2, 0, Stored, [], 0)], 1);
        IMediaVolume volume = MediaRecognizer.Read(Archive([.. Enumerable.Repeat(one, 15_000), deep]), ".shk")[0].Volumes[0];
        volume.List().Should().HaveCount(15_001);
        volume.List()[14_999].Path.Should().Be("A#15000");
        volume.List(string.Join('/', Enumerable.Repeat("B", 31))).Should().ContainSingle().Which.IsDirectory.Should().BeFalse();

        MediaReading many = MediaRecognizer.Read(Archive([.. Enumerable.Repeat(one, 20_001)]), ".shk")[0];
        many.Volumes.Should().BeEmpty();
        many.Notes.Should().ContainSingle().Which.Should().Contain("too many files");
    }

    /// <summary>
    ///  A check finds a file whose damage only shows when it is read.
    /// </summary>
    [TestMethod]
    public void ACheckReadsEveryFile()
    {
        byte[] archive = Archive([Packed("DIR/GOOD", [1]), Packed("DIR/BAD", [1, 2, 3], resources: [4, 5, 6])]);
        VolumeCheck.Check(MediaRecognizer.Read(archive, ".shk")[0].Volumes[0]).Should().BeEmpty();
        archive[^1] ^= 1;
        IMediaVolume volume = MediaRecognizer.Read(archive, ".shk")[0].Volumes[0];
        VolumeCheck.Check(volume).Should().ContainSingle().Which.Text.Should().StartWith("DIR/BAD: ").And.Contain("checksum");
    }

    /// <summary>
    ///  A name whose every letter has its top bit set is an Apple II's, and one that has some is a Macintosh's.
    /// </summary>
    [TestMethod]
    public void NamesKeepTheirLetters()
    {
        byte[] archive = Archive([Named([0xC1, 0xAE, 0xC2]), Named([0x43, 0x61, 0x66, 0x8E])]);
        IMediaVolume volume = MediaRecognizer.Read(archive, ".shk")[0].Volumes[0];
        volume.HasDirectories.Should().BeTrue();
        volume.List().Select(file => file.Name).Should().Equal("A.B", "Caf\u00E9");
        HostFile copy = volume.Export("Caf\u00E9");
        copy.Contents[2..6].Should().Equal(0x43, 0x61, 0x66, 0x8E);

        static byte[] Named(byte[] name) => Item(new string('x', name.Length), [new(2, 2, Stored, [1], 1)], 1, change: header => name.CopyTo(header, 58));
    }

    /// <summary>
    ///  A file whose types are not ProDOS's has none in a copy, rather than parts of them.
    /// </summary>
    [TestMethod]
    public void OtherTypesAreNotProDosTypes()
    {
        ShrinkItTestThread fork = new(2, 2, Stored, [1], 1);
        byte[] archive = Archive([Item("DIR/PROGRAM/", [fork], 1, change: header => header[24] = 1)]);
        IMediaVolume volume = MediaRecognizer.Read(archive, ".shk")[0].Volumes[0];
        volume.List("DIR")[0].Type.Should().Be("$10000");
        MacBinaryFile? file = MacBinaryFile.From(volume, "DIR/PROGRAM");
        file.Should().NotBeNull();
        file.Name.Should().Be("PROGRAM");
        file.Attributes.Should().NotBeNull();
        file.Attributes.ProDosType.Should().BeNull();
        file.Attributes.FinderInfo.ToArray().Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  An archive that is cut short or has a wrong byte is refused with a reason, or reads as it did when no checksum has
    ///  that byte and nothing reads it.
    /// </summary>
    /// <param name="format">The compression.</param>
    [TestMethod]
    [DataRow(Stored)]
    [DataRow(Lzw1)]
    [DataRow(Lzw2)]
    public void DamageIsFound(int format)
    {
        byte[] disk = Mixed()[..(3 * 4096)];
        byte[] good = Archive([Disk("GAMES", disk, format, 3)]);
        for (int length = 6; length < good.Length; length += 97) { OrRefuses(good[..length]); }
        for (int at = 6; at < good.Length; at += at < 300 ? 1 : 13)
        {
            byte[] bad = [.. good];
            bad[at] ^= (byte)(1 << (at % 8));
            OrRefuses(bad);
        }

        void OrRefuses(byte[] bad)
        {
            try
            {
                ShrinkItArchive.ReadDisk(bad).AsSpan().SequenceEqual(disk).Should().BeTrue();
            }
            catch (InvalidDataException exception)
            {
                exception.Message.Should().Contain("ShrinkIt");
            }
        }
    }

    /// <summary>
    ///  The items before the damage in an archive are still read.
    /// </summary>
    [TestMethod]
    public void WhatIsBeforeDamageReads()
    {
        byte[] disk = Mixed();
        byte[] first = Archive([Disk("A", disk, Lzw2, 3)]);
        byte[] both = Archive([Disk("A", disk, Lzw2, 3), Disk("B", disk, Lzw2, 3)]);
        both[first.Length] ^= 1;
        ShrinkItArchive archive = ShrinkItArchive.Open(both);
        archive.Problem.Should().Contain("item 2 of 2");
        archive.Disks.Should().ContainSingle().Which.ReadDisk().Should().Equal(disk);
        MediaRecognizer.Read(both, ".shk")[0].Notes.Should().ContainSingle().Which.Should().Contain("item 2 of 2");
    }

    /// <summary>
    ///  A disk of no blocks is damage, and an archive of more disks than anyone packs is not listed. One of 1.4 MB is a floppy.
    /// </summary>
    [TestMethod]
    public void OddDisksAreRefused()
    {
        byte[] none = Item("NONE", [new(2, 1, Stored, [], 0)], 1);
        FluentActions.Invoking(ShrinkItArchive.Open(Archive([none])).Disks[0].ReadDisk).Should()
            .Throw<InvalidDataException>().WithMessage("*no blocks*");

        string many = Path.Join(_folder, "many.shk");
        File.WriteAllBytes(many, Archive([.. Enumerable.Repeat(none, 1001)]));
        FluentActions.Invoking(() => ArchivedImages.List(many)).Should().Throw<InvalidDataException>().WithMessage("*too many*");

        string sizes = Path.Join(_folder, "sizes.shk");
        byte[][] disks = [.. ((int[])[280, 2880, 2881]).Select(blocks => Item($"D{blocks}", [new(2, 1, Stored, [], 0)], 1, blocks))];
        File.WriteAllBytes(sizes, Archive(disks));
        ArchivedImages.List(sizes).Should().Equal("D280.po", "D2880.po", "D2881.hdv");
    }

    /// <summary>
    ///  The disks of an archive are listed and copied out as images, from a file and from a .zip, and one that is damaged
    ///  there leaves the others.
    /// </summary>
    [TestMethod]
    public void DisksAreCopiedOutAsImages()
    {
        byte[] disk = Mixed();
        byte[] one = Archive([Disk("VOLUME", disk, Lzw2, 3)]);
        byte[] two = Archive([Disk("GAMES", disk, Lzw2, 3), Disk("GAMES", Blank(isDos: true), Lzw1, 0), Disk("", disk, Stored, 3)]);
        string alone = Path.Join(_folder, "Maze (1983).SDK");
        File.WriteAllBytes(alone, one);
        ArchivedImages.IsArchive(alone).Should().BeTrue();
        ArchivedImages.List(alone).Should().Equal("Maze (1983).po");
        string copies = Path.Join(_folder, "copies");
        string copy = ArchivedImages.Extract(alone, "Maze (1983).po", copies);
        File.ReadAllBytes(copy).Should().Equal(disk);
        File.WriteAllBytes(copy, [1]);
        ArchivedImages.Extract(alone, "Maze (1983).po", copies).Should().Be(copy);
        File.ReadAllBytes(copy).Should().Equal([1], "what was saved to it stays");

        string zipped = Path.Join(_folder, "disks.zip");
        using (ZipArchive zip = ZipFile.Open(zipped, ZipArchiveMode.Create))
        {
            Add(zip, "in/one.sdk", one);
            Add(zip, "two.shk", two);
            Add(zip, "bad.shk", [1, 2, 3]);
            Add(zip, "files.shk", Archive([Item("HELLO", [new(2, 0, Stored, [1], 1)], 3)]));
            Add(zip, "plain.po", disk);
            Add(zip, "__MACOSX/._one.sdk", [1, 2, 3]);
        }

        List<(string Name, string Why)> left = [];
        string[] expected = ["in/one.sdk/one.po", "two.shk/GAMES.po", "two.shk/GAMES 2.po", "two.shk/Disk 3.po", "plain.po"];
        ArchivedImages.List(zipped, left).Should().Equal(expected);
        left.Should().ContainSingle().Which.Name.Should().Be("bad.shk");
        File.ReadAllBytes(ArchivedImages.Extract(zipped, "in/one.sdk/one.po", copies)).Should().Equal(disk);
        File.ReadAllBytes(ArchivedImages.Extract(zipped, "two.shk/GAMES 2.po", copies)).Should().Equal(Blank(isDos: true));
        FluentActions.Invoking(() => ArchivedImages.Extract(zipped, "two.shk/OTHER.po", copies))
            .Should().Throw<InvalidDataException>();
    }

    private static void Add(ZipArchive zip, string name, byte[] bytes)
    {
        using Stream entry = zip.CreateEntry(name).Open();
        entry.Write(bytes);
    }

    private static byte[] Blank(bool isDos) =>
        NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == (isDos ? "dos33" : "prodos")), ".po", isDos ? null : "NEW", kilobytes: isDos ? null : 140);

    // Blocks unpacked from the packed bytes of a thread.
    private static byte[] Blocks(byte[] packed, int format, int blocks) =>
        ShrinkItArchive.ReadDisk(Archive([Item("", [new(2, 1, format, packed, blocks * 512)], 1, blocks)]));

    // A 140K disk with parts that do not compress, that are runs, and that are text, more than LZW/2's table holds.
    private static byte[] Mixed()
    {
        byte[] disk = new byte[280 * 512];
        Random random = new(1);
        random.NextBytes(disk.AsSpan(0, 8192));
        for (int at = 8192; at < 100_000; at++)
        {
            disk[at] = (byte)"THE QUICK BROWN FOX "[random.Next(4) + (at / 512 % 16)];
        }

        disk.AsSpan(100_000, 3000).Fill(0xDB);
        random.NextBytes(disk.AsSpan(110_000, 6000));
        return disk;
    }
}
