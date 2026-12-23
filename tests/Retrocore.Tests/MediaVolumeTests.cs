// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  An image is recognized by its contents, each file system's volume lists and reads its files, and damage to one file
///  leaves the rest.
/// </summary>
[TestClass]
public class MediaVolumeTests
{
    /// <summary>
    ///  A DOS 3.3 disk reads the same as a DOS-order or ProDOS-order image, a 2MG and a WOZ, whatever its extension, and
    ///  a copy's name keeps the type and address.
    /// </summary>
    [TestMethod]
    public void DosReadsInEveryContainer()
    {
        byte[] image = Dos();
        byte[] proDosOrder = SectorDiskReader.Read(SectorDiskConverter.Convert(image, proDosOrder: false), proDosOrder: true);
        byte[] woz = SectorDiskConverter.Convert(image, proDosOrder: false).Export();
        (byte[] Image, string? Extension, string Format)[] images =
        [
            (image, "dsk", "DOS order"),
            (image, ".po", "DOS order"),
            (image, null, "DOS order"),
            (proDosOrder, ".dsk", "ProDOS order"),
            (proDosOrder, "PO", "ProDOS order"),
            (TwoImg(image, order: 0), "2mg", "2MG"),
            (TwoImg(proDosOrder, order: 1), "2mg", "2MG"),
            (woz, "woz", "WOZ")
        ];

        foreach ((byte[] bytes, string? extension, string format) in images)
        {
            IMediaVolume volume = Single(bytes, extension, format);
            volume.FileSystem.Should().Be("DOS 3.3");
            volume.Name.Should().Be("254");
            volume.Problems.Should().BeEmpty();
            volume.List().Should().Equal(
                new MediaFile("MAZE", "MAZE", "B", 300, Address: 0x2000, Sectors: 3, TypeCode: 4),
                new MediaFile("NOTES", "NOTES", "T", 6, Locked: true, Sectors: 2, TypeCode: 0),
                new MediaFile("A/B", "A/B", "A", 4, Sectors: 2, TypeCode: 2));

            volume.Read("maze").Should().Equal(Enumerable.Range(0, 300).Select(index => (byte)index));
            volume.Export("MAZE").Name.Should().Be("MAZE#062000");
            volume.Export("NOTES").Name.Should().Be("NOTES#040000");
            volume.Export("A/B").Name.Should().Be("A%2FB#FC0801");

            // Tracks 0 to 2 and 17 are the system's, and the files have seven sectors.
            volume.Space.Should().Be(new VolumeSpace((31 * 16) - 7, 560, 256, "sectors"));
        }

        Action missing = () => Single(image, "dsk", "DOS order").Read("NONE");
        missing.Should().Throw<FileNotFoundException>();
        Action directory = () => Single(image, "dsk", "DOS order").List("MAZE");
        directory.Should().Throw<FileNotFoundException>();
    }

    /// <summary>
    ///  A 13-sector image is DOS 3.2's.
    /// </summary>
    [TestMethod]
    public void DosReadsThirteenSectors()
    {
        byte[] image = DosDisk.Create(new byte[3 * 13 * 256], [DosFile.Binary("PROGRAM", 0x800, [1, 2, 3])], 13);
        IMediaVolume volume = Single(image, "d13", "D13");
        volume.FileSystem.Should().Be("DOS 3.2");
        volume.Read("PROGRAM").Should().Equal(1, 2, 3);
        volume.Space?.Total.Should().Be(455);
    }

    /// <summary>
    ///  A file whose track/sector list leaves the disk is marked, and the others read; a catalog that leaves it lists the
    ///  files before.
    /// </summary>
    [TestMethod]
    public void DosDamageStaysInItsFile()
    {
        byte[] image = Dos();
        int entry = (((17 * 16) + 15) * 256) + 11;
        image[entry] = 40;
        IMediaVolume volume = Single(image, "dsk", "DOS order");
        IReadOnlyList<MediaFile> files = volume.List();
        files[0].Problem.Should().Be("Track 40 sector 15 is not on the disk.");
        files[0].Length.Should().BeNull();
        files[1].Problem.Should().BeNull();
        volume.Read("NOTES").Should().Equal("HELLO"u8.ToArray().Select(value => (byte)(value | 0x80)).Append((byte)0x8D));
        Action read = () => volume.Read("MAZE");
        read.Should().Throw<InvalidDataException>().WithMessage("'MAZE' does not read.*Track 40*");

        image = Dos();
        image[(((17 * 16) + 15) * 256) + 1] = 50;
        volume = Single(image, "dsk", "DOS order");
        volume.List().Should().HaveCount(3);
        volume.Problems.Should().ContainSingle().Which.Should().Contain("track 50");
    }

    /// <summary>
    ///  A random-access text file's unwritten sectors, zero pairs in its list, read as zeros where they are; in another
    ///  file the first zero pair is the end.
    /// </summary>
    [TestMethod]
    public void DosTextKeepsItsHoles()
    {
        byte[] image = DosDisk.Create(new byte[3 * 16 * 256], [DosFile.Text("RECORDS", new string('A', 600))], 16);
        int entry = (((17 * 16) + 15) * 256) + 11;
        int list = ((image[entry] * 16) + image[entry + 1]) * 256;
        (image[list + 12 + 10], image[list + 13 + 10]) = (image[list + 12 + 4], image[list + 13 + 4]);
        (image[list + 12 + 4], image[list + 13 + 4]) = (0, 0);
        byte[] text = Single(image, "dsk", "DOS order").Read("RECORDS");
        text.Should().HaveCount((5 * 256) + 88);
        text.AsSpan(0, 512).ToArray().Should().OnlyContain(value => value == ('A' | 0x80));
        text.AsSpan(512, 768).ToArray().Should().OnlyContain(value => value == 0);

        image[entry + 2] = (byte)DosFileType.TypeS;
        Single(image, "dsk", "DOS order").Read("RECORDS").Should().HaveCount(512);

        // The older reader of whole files keeps to the sectors before the first zero pair.
        image[entry + 2] = (byte)DosFileType.Text;
        DosDisk.ReadFiles(image).Should().ContainSingle().Which.Contents.Length.Should().Be(512);
    }

    /// <summary>
    ///  Two files of one name each have a path.
    /// </summary>
    [TestMethod]
    public void FilesOfOneNameHaveTheirOwnPaths()
    {
        byte[] image = Dos();
        int entry = (((17 * 16) + 15) * 256) + 11;
        image.AsSpan(entry + 3, 30).CopyTo(image.AsSpan(entry + 35 + 3));
        IMediaVolume volume = Single(image, "dsk", "DOS order");
        volume.List().Select(file => file.Path).Should().Equal("MAZE", "MAZE#2", "A/B");
        volume.List()[1].Name.Should().Be("MAZE");
        volume.Read("MAZE#2").Should().HaveCount(6);
    }

    /// <summary>
    ///  A ProDOS volume reads as blocks, a 2MG, and a 140K image in either order; its directories list, and a volume
    ///  with the SOS kernel is SOS's.
    /// </summary>
    [TestMethod]
    public void ProDosReadsInEveryContainer()
    {
        byte[] small = MediaExplorerFixtures.ProDos(280);
        byte[] dosOrder = SectorDiskReader.Read(SectorDiskConverter.Convert(small, proDosOrder: true), proDosOrder: false);
        byte[] large = MediaExplorerFixtures.ProDos(1600);
        (byte[] Image, string? Extension, string Format)[] images =
        [
            (small, "po", "ProDOS order"),
            (small, "dsk", "ProDOS order"),
            (dosOrder, "dsk", "DOS order"),
            (large, "hdv", "ProDOS blocks"),
            (TwoImg(large, order: 1), "2mg", "2MG")
        ];

        foreach ((byte[] bytes, string? extension, string format) in images)
        {
            IMediaVolume volume = Single(bytes, extension, format);
            (volume.FileSystem, volume.Name).Should().Be(("ProDOS", "WORK"));
            volume.List().Select(file => (file.Path, file.Type, file.IsDirectory)).Should().Equal(("DIR", "DIR", true), ("OLD", "BIN", false));
            volume.List("DIR").Should().ContainSingle().Which.Path.Should().Be("DIR/CHILD");
            volume.Read("DIR/CHILD").Should().Equal("CHILD"u8.ToArray());
            volume.Export("DIR/CHILD").Name.Should().Be("CHILD#040000");
            volume.Export("OLD").Name.Should().Be("OLD#062000");

            // The fixture's blocks up to OLD's are in use.
            int total = bytes == large || format == "2MG" ? 1600 : 280;
            volume.Space.Should().Be(new VolumeSpace(total - 10, total, 512, "blocks"));
        }

        byte[] sos = ProDosVolume.Read(small).Write("SOS.KERNEL", [1]);
        Single(sos, "po", "ProDOS order").FileSystem.Should().Be("SOS");
    }

    /// <summary>
    ///  SOS 1.0's volume, whose directories have 12 entries a block, reads and takes files, with SOS's types.
    /// </summary>
    [TestMethod]
    public void EarlySosVolumesHaveTwelveEntriesABlock()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        MediaExplorerFixtures.Block(image, 2)[0x24] = 12;
        for (int file = 0; file < 12; file++) { image = ProDosVolume.Read(image).Write($"FILE{file}", [(byte)file]); }

        // The first block has the header and 11 entries, so the rest start the next, and nothing is past its twelfth.
        MediaExplorerFixtures.Block(image, 2)[4 + (12 * 0x27)].Should().Be(0);
        MediaExplorerFixtures.Block(image, 3)[4].Should().NotBe(0);
        IMediaVolume volume = Single(image, "dsk", "ProDOS order");
        volume.FileSystem.Should().Be("SOS");
        volume.List().Should().HaveCount(14);
        volume.List()[1].Type.Should().Be("BINARY");
        volume.Read("FILE11").Should().Equal(11);
        byte[] typed = ProDosVolume.Read(image).Write("PROGRAM", [1], new MediaFileOptions { Type = "BASIC" });
        ProDosVolume.Read(typed).List()[^1].TypeCode.Should().Be(9);
        typed = ProDosVolume.Read(image).Write("PROGRAM", [1], new MediaFileOptions { Type = "BAS" });
        ProDosVolume.Read(typed).List()[^1].TypeCode.Should().Be(9);
    }

    /// <summary>
    ///  A ProDOS entry with an unknown storage type, or a block outside the volume, is marked, and the others read; the
    ///  writer still refuses the volume.
    /// </summary>
    [TestMethod]
    public void ProDosDamageStaysInItsFile()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> root = MediaExplorerFixtures.Block(image, 2);
        MediaExplorerFixtures.Entry(root.Slice(4 + (3 * 0x27), 0x27), "ODD", 9, 20, 1, 3, 6, 0, 0xE3);
        MediaExplorerFixtures.Entry(root.Slice(4 + (4 * 0x27), 0x27), "PAST", 1, 500, 1, 3, 6, 0, 0xE3);
        MediaExplorerFixtures.Entry(root.Slice(4 + (5 * 0x27), 0x27), "OLD", 1, 20, 1, 3, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(root.Slice(4 + (2 * 0x27), 0x27), 0x21, (99 << 9) | (12 << 5) | 31);
        MediaExplorerFixtures.Word(root.Slice(4 + (2 * 0x27), 0x27), 0x23, (23 << 8) | 59);
        IMediaVolume volume = Single(image, "po", "ProDOS order");
        IReadOnlyList<MediaFile> files = volume.List();
        files.Select(file => file.Name).Should().Equal("DIR", "OLD", "ODD", "PAST", "OLD");
        files[1].Problem.Should().BeNull();
        files[1].Modified.Should().Be(new DateTime(1999, 12, 31, 23, 59, 0));
        files[2].Problem.Should().Contain("unknown storage type $9");
        files[3].Problem.Should().Contain("500");
        files[4].Problem.Should().Contain("earlier file");
        files[4].Path.Should().Be("OLD#2");
        volume.Read("OLD#2").Should().Equal(image.AsSpan(20 * 512, 3).ToArray()).And.NotEqual(volume.Read("OLD"));
        volume.Read("OLD").Should().Equal("OLD"u8.ToArray());
        Action odd = () => volume.Read("ODD");
        odd.Should().Throw<InvalidDataException>();
        Action write = () => ProDosVolume.Read(image).Write("NEW", [1]);
        write.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A ProDOS name no path can hold still has a path that reads, and a volume whose root directory is broken has a
    ///  note instead of a volume.
    /// </summary>
    [TestMethod]
    public void ProDosOddNamesReadAndABrokenRootIsNoted()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> root = MediaExplorerFixtures.Block(image, 2);
        "THE BLOCK"u8.CopyTo(image.AsSpan(20 * 512));
        MediaExplorerFixtures.Entry(root.Slice(4 + (3 * 0x27), 0x27), "..", 1, 20, 1, 9, 6, 0, 0xE3);
        MediaExplorerFixtures.Entry(root.Slice(4 + (4 * 0x27), 0x27), "A/B", 1, 20, 1, 9, 6, 0, 0xE3);
        IMediaVolume volume = Single(image, "po", "ProDOS order");
        foreach (MediaFile file in volume.List().Skip(2))
        {
            file.Problem.Should().Contain("not one ProDOS takes");
            volume.Read(file.Path).Should().Equal("THE BLOCK"u8.ToArray());
        }

        MediaExplorerFixtures.Word(root, 0x25, 500);
        volume = Single(image, "po", "ProDOS order");
        volume.Problems.Should().ContainSingle().Which.Should().Contain("more files");
        volume.List().Should().HaveCount(4);

        MediaExplorerFixtures.Word(root, 2, 2);
        MediaReading reading = MediaRecognizer.Read(image, "po").Should().ContainSingle().Subject;
        reading.Format.Should().Be("ProDOS order");
        reading.Volumes.Should().BeEmpty();
        reading.Notes.Should().ContainSingle().Which.Should().Contain("does not open").And.Contain("loops");
    }

    /// <summary>
    ///  A disk with a DOS catalog and a ProDOS directory holds two volumes.
    /// </summary>
    [TestMethod]
    public void DiskOfTwoSystemsHasBothVolumes()
    {
        byte[] image = SectorDiskReader.Read(SectorDiskConverter.Convert(MediaExplorerFixtures.ProDos(280), proDosOrder: true), proDosOrder: false);
        Dos().AsSpan(17 * 4096, 4096).CopyTo(image.AsSpan(17 * 4096));
        MediaReading reading = MediaRecognizer.Read(image, "dsk").Should().ContainSingle().Subject;
        reading.Volumes.Select(volume => volume.FileSystem).Should().Equal("DOS 3.3", "ProDOS");
    }

    /// <summary>
    ///  A Pascal volume lists its files with their kinds and dates.
    /// </summary>
    [TestMethod]
    public void PascalLists()
    {
        byte[] image = PascalVolume.Format("WORK", proDosOrder: false);
        PascalVolume.WriteFile(image, proDosOrder: false, "HELLO.TEXT", PascalFileKind.Text, new byte[1024], new DateOnly(1984, 1, 24));
        IMediaVolume volume = Single(image, "dsk", "DOS order");
        (volume.FileSystem, volume.Name).Should().Be(("Apple Pascal", "WORK"));
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        (file.Name, file.Type, file.Length, file.Sectors).Should().Be(("HELLO.TEXT", "Text", 1024, 2));
        file.Modified.Should().Be(new DateTime(1984, 1, 24));
        volume.Export("HELLO.TEXT").Name.Should().Be("HELLO.TEXT#030000");
        volume.Space.Should().Be(new VolumeSpace(280 - 6 - 2, 280, 512, "blocks"));
    }

    /// <summary>
    ///  An LDOS disk reads through either TRS-80 container; a name the hash table does not have is marked.
    /// </summary>
    /// <param name="format">The container.</param>
    [TestMethod]
    [DataRow("JV3")]
    [DataRow("DMK")]
    public void LdosLists(string format)
    {
        byte[] image = MediaExplorerFixtures.Trs(format).Image;
        IMediaVolume volume = Single(image, format.ToLowerInvariant(), format);
        volume.FileSystem.Should().Be("TRS-80 DOS");
        volume.List().Should().Equal(new MediaFile("OLD/CMD", "OLD/CMD", "CMD", 3, Sectors: 1));
        volume.Read("OLD/CMD").Should().Equal("OLD"u8.ToArray());
        volume.Export("OLD/CMD").Name.Should().Be("OLD.CMD");
        volume.Space.Should().BeNull("the table's version is not one of LDOS's");
    }

    /// <summary>
    ///  A volume whose allocation table has LDOS's version gives its free granules, on as many cylinders as it counts.
    /// </summary>
    [TestMethod]
    public void LdosCountsItsRoom()
    {
        FloppyDisk disk = DmkFormat.Read(MediaExplorerFixtures.Trs("DMK").Image);
        FloppySector sector = disk.Track(LdosLayout.Of(disk).Directory, 0).Single(found => found.Sector == 0);
        byte[] data = sector.Data.ToArray();
        data[0xCB] = 0x53;
        disk.Write(sector, data, sector.DataAddressMark);
        IMediaVolume volume = Single(DmkFormat.Write(disk), "dmk", "DMK");
        volume.FileSystem.Should().Be("LDOS 5.3");
        volume.Space.Should().Be(new VolumeSpace(115, 120, 6 * 256, "granules"));
    }

    /// <summary>
    ///  An LDOS file whose extents go on in an entry that is not an extension does not read as another file's.
    /// </summary>
    [TestMethod]
    public void LdosExtentsStayInTheirFile()
    {
        FloppyDisk disk = DmkFormat.Read(MediaExplorerFixtures.Trs("DMK").Image);
        FloppySector sector = disk.Track(LdosLayout.Of(disk).Directory, 0).Single(found => found.Data.IndexOf("OLD     CMD"u8) >= 0);
        byte[] data = sector.Data.ToArray();
        data[data.AsSpan().IndexOf("OLD     CMD"u8) - 5 + 22] = 0xFE;
        disk.Write(sector, data, sector.DataAddressMark);
        MediaFile file = Single(DmkFormat.Write(disk), "dmk", "DMK").List().Should().ContainSingle().Subject;
        file.Problem.Should().Contain("not its extension");
    }

    /// <summary>
    ///  A sector with a bad checksum is a note.
    /// </summary>
    [TestMethod]
    public void BadChecksumsAreNoted()
    {
        FloppyDisk disk = DmkFormat.Read(MediaExplorerFixtures.Trs("DMK").Image);
        FloppySector sector = disk.Track(3, 0)[0];
        disk.Write(sector, sector.Data.ToArray(), sector.DataAddressMark, crcError: true);
        MediaReading reading = MediaRecognizer.Read(DmkFormat.Write(disk), "dmk").Should().ContainSingle().Subject;
        reading.Notes.Should().Equal($"Track 3, side 0, sector {sector.Sector} has a bad checksum, and reads as it is.");
    }

    /// <summary>
    ///  An RS-DOS disk lists its files, and one whose granules do not end is marked.
    /// </summary>
    [TestMethod]
    public void RsDosLists()
    {
        byte[] image = RsDosDisk.Create(
            [
                ("GAME", "BIN", RsDosDisk.MachineLanguage, false, [1, 2, 3]),
                ("NOTES", "", RsDosDisk.Data, true, new byte[3000])
            ]);

        IMediaVolume volume = Single(image, "dsk", "JVC");
        volume.FileSystem.Should().Be("RS-DOS");
        volume.List().Should().Equal(
            new MediaFile("GAME.BIN", "GAME.BIN", "machine", 3, Sectors: 1, TypeCode: 2),
            new MediaFile("NOTES", "NOTES", "data ASCII", 3000, Sectors: 2, TypeCode: 1));

        volume.Space.Should().Be(new VolumeSpace(65, 68, 2304, "granules"));

        int table = ((17 * 18) + 1) * 256;
        image[table] = 0;
        volume = Single(image, "dsk", "JVC");
        volume.List()[0].Problem.Should().Be("A file's granules do not end.");
        volume.Read("NOTES").Should().HaveCount(3000);
    }

    /// <summary>
    ///  A Commodore disk reads from a D64, with or without error codes, and a G64; a broken chain and an unclosed file are
    ///  marked.
    /// </summary>
    [TestMethod]
    public void CommodoreLists()
    {
        CbmDosDisk disk = CbmDosDisk.Format("WORK", "RC");
        disk.AddProgram("GAME", [0x01, 0x08, 1, 2, 3]);
        disk.AddSequential("A/B", "HELLO"u8);
        byte[] image = disk.ToD64();
        (byte[] Image, string Format)[] images = [(image, "D64"), ([.. image, .. new byte[683]], "D64"), (G64Format.Write(disk.ToDisk()), "G64")];
        foreach ((byte[] bytes, string format) in images)
        {
            IMediaVolume volume = Single(bytes, format, format);
            (volume.FileSystem, volume.Name).Should().Be(("Commodore DOS 2", "WORK"));
            volume.List().Should().Equal(
                new MediaFile("GAME", "GAME", "PRG", 5, Address: 0x0801, Sectors: 1, TypeCode: 2),
                new MediaFile("A/B", "A/B", "SEQ", 5, Sectors: 1, TypeCode: 1));

            volume.Export("GAME").Name.Should().Be("GAME.prg");
            volume.Export("A/B").Name.Should().Be("A%2FB.seq");
            volume.Space.Should().Be(new VolumeSpace(662, 664, 254, "blocks"));
        }

        Span<byte> entries = MediaExplorerFixtures.D64Sector(image, 18, 1);
        entries[2] = 0xC2;
        entries[3] = 36;
        entries[32 + 2] = 0x01;
        IReadOnlyList<MediaFile> files = Single(image, "d64", "D64").List();
        files[0].Locked.Should().BeTrue();
        files[0].Problem.Should().Contain("leaves the disk");
        files[1].Problem.Should().Contain("never closed");
        files[1].Length.Should().Be(5);

        // A directory that leads to itself, and a sector the error codes mark.
        (entries[0], entries[1]) = (18, 1);
        byte[] codes = new byte[683];
        codes[20] = 5;
        MediaReading reading = MediaRecognizer.Read([.. image, .. codes], "d64").Should().ContainSingle().Subject;
        reading.Volumes[0].Problems.Should().ContainSingle().Which.Should().Contain("breaks off");
        reading.Notes.Should().ContainSingle().Which.Should().StartWith("Track 1, sector 20 is marked damaged");
    }

    /// <summary>
    ///  Each side of an Acorn disk is a volume; a trimmed image is known without its extension, and an entry outside the
    ///  disk is marked.
    /// </summary>
    [TestMethod]
    public void AcornListsEachSide()
    {
        byte[] image = MediaExplorerFixtures.Ssd();
        foreach (string? extension in new[] { "ssd", null })
        {
            IMediaVolume volume = Single(image, extension, "SSD");
            (volume.FileSystem, volume.Name).Should().Be(("Acorn DFS", "TEST"));
            volume.List().Should().Equal(new MediaFile("$.OLD", "$.OLD", "", 3, Address: 0x1900, ExecutionAddress: 0x8023, Sectors: 1));
            HostFile copy = volume.Export("$.OLD");
            (copy.Name, copy.Inf).Should().Be(("$.OLD", "$.OLD 00001900 00008023 00000003\n"));
            AcornTapeFile.FromInf(copy.Inf ?? "", copy.Contents).ExecutionAddress.Should().Be(0x8023);
            volume.Space.Should().Be(new VolumeSpace(397, 400, 256, "sectors"));
        }

        IMediaVolume cut = Single(image[..((2 * 256) + 1)], "ssd", "SSD");
        cut.List()[0].Problem.Should().Contain("ends before the file");
        cut.Read("$.OLD").Should().HaveCount(3);

        // An empty file after the last one has nothing to miss.
        AcornDfsDisk trimmed = AcornDfsDisk.Create();
        trimmed.Add(new('$', "A", 0, 0, [1, 2, 3]));
        trimmed.Add(new('$', "EMPTY", 0, 0, []));
        byte[] whole = AcornDiskImage.Encode(trimmed.ToDisk(), doubleSided: false).Bytes;
        Single(whole[..((2 * 256) + 3)], "ssd", "SSD").List().Where(file => file.Problem is not null).Should().BeEmpty();

        AcornDfsDisk first = AcornDfsDisk.Create();
        first.Title = "FRONT";
        AcornDfsDisk second = AcornDfsDisk.Create();
        second.Title = "BACK";
        second.Add(new('$', "FILE", 0, 0, [7]));
        byte[] front = AcornDiskImage.Encode(first.ToDisk(), doubleSided: false).Bytes;
        byte[] back = AcornDiskImage.Encode(second.ToDisk(), doubleSided: false).Bytes;
        List<byte> both = [];
        for (int track = 0; track < 80; track++)
        {
            both.AddRange(front.AsSpan(track * 2560, 2560));
            both.AddRange(back.AsSpan(track * 2560, 2560));
        }

        MediaReading reading = MediaRecognizer.Read([.. both], ".dsd").Should().ContainSingle().Subject;
        reading.Volumes.Select(volume => volume.Name).Should().Equal("FRONT", "BACK");
        reading.Volumes[1].Read("$.FILE").Should().Equal(7);

        image[256 + 8 + 7] = 0xFF;
        image[256 + 8 + 6] = 0x03;
        IMediaVolume damaged = Single(image, "ssd", "SSD");
        damaged.List()[0].Problem.Should().Contain("outside the disk's");
        damaged.Space?.Free.Should().Be(398);

        // An entry that runs past the end has the sectors up to it.
        (image[256 + 8 + 5], image[256 + 8 + 6], image[256 + 8 + 7]) = (0x14, 0x01, 390 - 256);
        Single(image, "ssd", "SSD").Space?.Free.Should().Be(388);

        // A title may start as another format does.
        "IMD"u8.CopyTo(image);
        Single(image, "ssd", "SSD").Name.Should().StartWith("IMD");
    }

    /// <summary>
    ///  A Portable Disk Drive's disk has a volume for each bank.
    /// </summary>
    /// <param name="model">The drive.</param>
    /// <param name="format">The image's format.</param>
    /// <param name="banks">Its banks.</param>
    [TestMethod]
    [DataRow(TpddModel.Tpdd1, "PDD1", 1)]
    [DataRow(TpddModel.Tpdd2, "PDD2", 2)]
    public void PortableDiskDriveLists(TpddModel model, string format, int banks)
    {
        TpddDisk disk = TpddDisk.Create(model);
        TpddDirectory directory = new(disk);
        directory.Format().Should().Be(TpddError.None);
        directory.Create(banks - 1, TpddNames.FromText("NOTE  .DO"), (byte)'F').Should().Be(TpddError.None);
        directory.Append(new byte[2000]).Should().Be(TpddError.None);
        directory.EndWrite();
        MediaReading reading = MediaRecognizer.Read(disk.Snapshot().Image.ToArray(), extension: null).Should().ContainSingle().Subject;
        reading.Format.Should().Be(format);
        reading.Volumes.Should().HaveCount(banks);
        MediaFile file = reading.Volumes[^1].List().Should().ContainSingle().Subject;
        (file.Name, file.Length, file.Sectors).Should().Be(("NOTE  .DO", 2000, 2));
        reading.Volumes[^1].Export("NOTE  .DO").Name.Should().Be("NOTE.DO");
    }

    /// <summary>
    ///  Two Portable Disk Drive files of one name each read their own sectors, and only the padding before an extension
    ///  leaves a copy's name.
    /// </summary>
    [TestMethod]
    public void PortableDiskDriveNamesKeepTheirSpaces()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        directory.Format().Should().Be(TpddError.None);
        foreach ((string name, byte[] contents) in new (string, byte[])[] { ("MY A  .DO", [1]), ("MY B  .DO", [2, 3]) })
        {
            directory.Create(0, TpddNames.FromText(name), (byte)'F').Should().Be(TpddError.None);
            directory.Append(contents).Should().Be(TpddError.None);
            directory.EndWrite();
        }

        disk.WriteData(0, 31, disk.Data(0)[..24].ToArray());
        IMediaVolume volume = MediaRecognizer.Read(disk.Snapshot().Image.ToArray(), extension: null)[0].Volumes[0];
        volume.List().Select(file => file.Path).Should().Equal("MY A  .DO", "MY A  .DO#2");
        volume.Read("MY A  .DO").Should().Equal(1);
        volume.Read("MY A  .DO#2").Should().Equal(2, 3);
        volume.Export("MY A  .DO").Name.Should().Be("MY A.DO");
    }

    /// <summary>
    ///  An image with no file system Retrocore reads has one reading, with no volumes, and says its format where that is
    ///  known.
    /// </summary>
    [TestMethod]
    public void OtherImagesHaveNoVolumes()
    {
        (byte[] Image, string? Extension, string Format)[] images =
        [
            ([], null, "Unknown"),
            ([1, 2, 3], ".xyz", "XYZ"),
            (new byte[143360], "dsk", "DSK"),
            (new byte[161280], "dsk", "DSK"),
            (Enumerable.Repeat((byte)0xFF, 143360).ToArray(), "dsk", "DSK"),
            ([.. Enumerable.Repeat((byte)0xE5, 143359), 0], "dsk", "DSK"),
            (new byte[174848], "d64", "D64"),
            ([.. MediaExplorerFixtures.Atr(720).AsSpan(0, 16), .. new byte[720 * 128]], "atr", "ATR"),
            ([.. "WOZ2"u8, 1, 2, 3], "woz", "WOZ"),
            ([.. "2IMG"u8, .. new byte[80]], "2mg", "2MG"),
            ([.. "RIFF"u8, .. new byte[8]], "wav", "WAV"),
            ([.. "IMD 1.18"u8, 1, 2], "dsk", "IMD")
        ];

        foreach ((byte[] bytes, string? extension, string format) in images)
        {
            MediaReading reading = MediaRecognizer.Read(bytes, extension).Should().ContainSingle(format).Subject;
            reading.Volumes.Should().BeEmpty(format);
            reading.Format.Should().Be(format);
        }
    }

    /// <summary>
    ///  Images cut short, or with any byte changed, still read as something without failing.
    /// </summary>
    [TestMethod]
    public void DamagedImagesDoNotFail()
    {
        Random random = new(33);
        (byte[] Image, string Extension)[] images =
        [
            (Dos(), "dsk"),
            (MediaExplorerFixtures.ProDos(280), "po"),
            (MediaExplorerFixtures.D64(errors: false), "d64"),
            (MediaExplorerFixtures.Ssd(), "ssd"),
            (MediaExplorerFixtures.Trs("JV3").Image, "jv3"),
            (MediaExplorerFixtures.Trs("DMK").Image, "dmk"),
            (RsDosDisk.Create([("GAME", "BIN", 2, false, [1])]), "dsk")
        ];

        foreach ((byte[] image, string extension) in images)
        {
            for (int round = 0; round < 40; round++)
            {
                byte[] damaged = round % 4 == 0 ? image[..random.Next(image.Length)] : (byte[])image.Clone();
                for (int change = 0; change < 300 && damaged.Length != 0; change++)
                {
                    damaged[random.Next(damaged.Length)] = (byte)random.Next(256);
                }

                foreach (IMediaVolume volume in MediaRecognizer.Read(damaged, extension).SelectMany(reading => reading.Volumes))
                {
                    foreach (MediaFile file in volume.List().Where(file => file.Problem is null && !file.IsDirectory))
                    {
                        volume.Read(file.Path).Should().NotBeNull();
                    }
                }
            }
        }
    }

    /// <summary>
    ///  A name becomes one that every local file system takes.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="safe">What it becomes.</param>
    [TestMethod]
    [DataRow("HELLO WORLD", "HELLO WORLD")]
    [DataRow("A/B:C*", "A%2FB%3AC%2A")]
    [DataRow("50%", "50%25")]
    [DataRow("NAME.", "NAME%2E")]
    [DataRow("CON", "%43ON")]
    [DataRow("com1.txt", "%63om1.txt")]
    [DataRow("COMB", "COMB")]
    [DataRow("A\u0007", "A%07")]
    [DataRow("", "%")]
    public void HostNamesAreSafe(string name, string safe) => HostFile.SafeName(name).Should().Be(safe);

    /// <summary>
    ///  Builds a DOS 3.3 disk with a binary file, a locked text file and an AppleSoft program.
    /// </summary>
    /// <returns>The image, in DOS's order.</returns>
    internal static byte[] Dos() => DosDisk.Create(
        new byte[3 * 16 * 256],
        [
            DosFile.Binary("MAZE", 0x2000, [.. Enumerable.Range(0, 300).Select(index => (byte)index)]),
            DosFile.Text("NOTES", "HELLO\n") with { Locked = true },
            DosFile.AppleSoft("A/B", [1, 2, 0, 0])
        ],
        16);

    // A 2MG of data in DOS's order, 0, or ProDOS's, 1.
    private static byte[] TwoImg(byte[] data, uint order)
    {
        byte[] image = [.. new byte[64], .. data];
        "2IMG"u8.CopyTo(image);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(8), 64);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(12), order);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(24), 64);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(28), (uint)data.Length);
        return image;
    }

    // The one volume an image holds, read one way.
    private static IMediaVolume Single(byte[] image, string? extension, string format)
    {
        MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject;
        reading.Format.Should().Be(format);
        return reading.Volumes.Should().ContainSingle().Subject;
    }
}
