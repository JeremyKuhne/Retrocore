// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Ti99;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files and directories of the TI-99/4A's hard disks. <c>Ti99RomTests</c> has the controller's own code read them.
/// </summary>
[TestClass]
public sealed class Ti99HardVolumeTests
{
    private const int Sector = 256;

    private static readonly DateTime s_now = new(1987, 12, 23, 17, 45, 6);

    /// <summary>
    ///  Files and directories are made, replaced, renamed, locked and deleted, with units of one sector and of two.
    /// </summary>
    /// <param name="kilobytes">What the disk holds.</param>
    /// <param name="unit">The sectors of an allocation unit.</param>
    [TestMethod]
    [DataRow(1024, 1)]
    [DataRow(19680, 2)]
    public void FilesAndDirectoriesChange(int kilobytes, int unit)
    {
        byte[] image = Create(kilobytes);
        image.Should().HaveCount(kilobytes * 1024);
        Ti99HardVolume volume = Open(image);
        volume.FileSystem.Should().Be("TI-99/4A hard disk");
        volume.Name.Should().Be("WORK");
        volume.List().Should().BeEmpty();
        int units = kilobytes * 4 / unit;
        int free = units - (64 / unit) - 1;
        volume.Space.Should().Be(new VolumeSpace(free, units, unit * Sector, unit == 1 ? "sectors" : "units"));

        volume = Open(volume.MakeDirectory("GAMES"));
        volume = Open(volume.MakeDirectory("games/OLD"));
        byte[] program = [0x00, 0x00, 0x02, 0x58, 0xA0, 0x00, .. Enumerable.Range(0, 600).Select(value => (byte)value)];
        volume = Open(volume.Write("GAMES/CHESS", program));
        byte[] records = Ti99Records.Write(Ti99FileType.Text(80), [.. Enumerable.Range(0, 4).Select(_ => new byte[80])]);
        volume = Open(volume.Write("GAMES/OLD/READ.ME", records, new("DIS/VAR 80")));
        volume = Open(volume.Write("DATA", new byte[Sector + 100], new("IF50", Locked: true)));
        volume.List().Should().Equal(
            new MediaFile("GAMES", "GAMES", "DIR", IsDirectory: true, Sectors: 2 * unit, Modified: Even(s_now)),
            new MediaFile("DATA", "DATA", "INT/FIX 50", Sector + 100, Locked: true, Sectors: unit == 1 ? 3 : 4, Modified: Even(s_now)));

        volume.List("Games").Select(file => (file.Path, file.Type, file.Length, file.Address)).Should().Equal(
            ("GAMES/OLD", "DIR", null, null),
            ("GAMES/CHESS", "PROGRAM", 606, 0xA000));

        volume.Read("games/chess").Should().Equal(program);
        volume.Read("GAMES/OLD/READ.ME").Should().Equal(records);
        volume.Export("GAMES/OLD/READ.ME").Name.Should().Be("READ.ME.tfi");
        TiFilesFile copy = TiFilesFile.Read(volume.Export("GAMES/OLD/READ.ME").Contents);
        copy.Name.Should().Be("READ/ME");
        copy.Contents.Should().Equal(records);

        volume.Invoking(each => each.Delete("GAMES")).Should().Throw<IOException>().WithMessage("*not empty*");
        volume.Invoking(each => each.Read("GAMES")).Should().Throw<InvalidDataException>();
        volume.Invoking(each => each.SetLocked("GAMES", locked: true)).Should().Throw<IOException>();
        volume.Invoking(each => each.MakeDirectory("games")).Should().Throw<IOException>().WithMessage("*already has*");
        volume.Invoking(each => each.Write("GAMES", [1], overwrite: true)).Should().Throw<IOException>().WithMessage("*is a directory*");
        volume.Invoking(each => each.Write("NONE/A", [1])).Should().Throw<FileNotFoundException>();
        volume.Invoking(each => each.Write("GAMES/CHESS", [1])).Should().Throw<IOException>().WithMessage("*already has*");
        volume.Invoking(each => each.Delete("DATA")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("GAMES/CHESS", "OLD")).Should().Throw<IOException>().WithMessage("*already has*");

        // A directory that is renamed keeps what is in it, and one replaced keeps its name.
        volume = Open(volume.Rename("GAMES", "PLAY"));
        volume = Open(volume.Write("PLAY/chess", [1, 2], overwrite: true));
        volume.Read("PLAY/CHESS").Should().Equal(1, 2);
        volume.List("PLAY").Select(file => file.Name).Should().Equal("OLD", "CHESS");
        volume = Open(volume.SetLocked("DATA", locked: false));
        foreach (string path in new[] { "DATA", "PLAY/CHESS", "PLAY/OLD/READ.ME", "PLAY/OLD", "PLAY" })
        {
            volume = Open(volume.Delete(path));
        }

        volume.Space?.Free.Should().Be(free);
        volume.List().Should().BeEmpty();
    }

    /// <summary>
    ///  The records are as Myarc's manual, <em>Hard Disk Internal Data Structures</em>, has them.
    /// </summary>
    [TestMethod]
    public void RecordsAreAsTheManualHasThem()
    {
        Ti99HardVolume volume = Open(Create(1024));
        volume = Open(volume.Write("B", new byte[(2 * Sector) + 5]));
        volume = Open(volume.MakeDirectory("DIR"));
        volume = Open(volume.Write("A", new byte[Sector], new("DIS/FIX 128", Locked: true)));
        volume = Open(volume.Write("DIR/C", []));

        // The root's index is in sector 64, and each record takes the first one that is free.
        byte[] root = volume.ReadSector(0);
        root[22..28].Should().Equal(2, 1, 0, 64, 0, 0);
        Word(root, 28).Should().Be(69);
        byte[] index = volume.ReadSector(64);
        Word(index, 0).Should().Be(71);
        Word(index, 2).Should().Be(65);
        Word(index, 4).Should().Be(0);
        Word(index, 254).Should().Be(0);

        // 17:45:06 on 23 December 1987.
        byte[] date = [0x8D, 0xA3, 0xAF, 0x97];
        byte[] record = volume.ReadSector(71);
        record[..20].Should().Equal([.. "A         "u8, 0, 0, 0x18, 2, 0, 1, 0, 128, 2, 0]);
        record[20..40].Should().Equal([.. date, .. date, .. "FI"u8, 0, 0, 0, 0, 0, 1, 0, 64, 0, 0]);
        record[40..46].Should().Equal(0, 72, 0, 72, 0, 0);
        record = volume.ReadSector(65);
        record[12..20].Should().Equal(0x11, 0, 0, 3, 5, 0, 0, 0);
        record[34..46].Should().Equal(0, 3, 0, 64, 0, 0, 0, 66, 0, 68, 0, 0);

        // A directory's record has its parent's unit, and its index has its own.
        record = volume.ReadSector(69);
        record[..28].Should().Equal([.. "DIR       "u8, 0x10, 0, 32, .. "DIR"u8, 0, 0, .. date, 1, 0, 0, 70, 0, 0]);
        index = volume.ReadSector(70);
        Word(index, 0).Should().Be(73);
        Word(index, 254).Should().Be(69);
        Word(volume.ReadSector(73), 36).Should().Be(70);

        // The map's first bit is a byte's highest.
        volume.ReadSector(1)[..11].Should().Equal(0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xC0, 0);
    }

    /// <summary>
    ///  Names go to ones that the TI takes, a period standing for the slash that a path has between directories.
    /// </summary>
    [TestMethod]
    public void NamesAreTheTis()
    {
        Ti99HardVolume volume = Open(Create(1024));
        volume.FitName("Read-Me").Should().Be("Read-Me");
        volume.FitName("A/B/C").Should().Be("A.B.C");
        volume.FitName("readme.txt").Should().Be("README.TXT");
        volume.FitName("a long name.text", 12).Should().Be("A_L12.TEXT");
        foreach (string name in new[] { "ELEVENCHARS", "A B", ".", "..", "" })
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(name);
        }

        volume = Open(volume.Write("LOAD.SYS", [1]));
        volume.ReadSector(65)[..10].Should().Equal([.. "LOAD/SYS  "u8]);
        volume.List()[0].Path.Should().Be("LOAD.SYS");

        // Directories whose names differ only in case have their own files.
        Ti99HardVolume two = Open(Open(volume.MakeDirectory("BB")).MakeDirectory("CC"));
        int unit = Word(two.ReadSector(0), 30);
        byte[] record = two.ReadSector(unit);
        "bb"u8.CopyTo(record);
        two = Open(two.WriteSector(unit, record));
        two = Open(two.Write("BB/X", [1]));
        two = Open(two.Write("bb/X", [2]));
        two.Read("BB/X").Should().Equal(1);
        two.Read("bb/X").Should().Equal(2);
        two = Open(two.Delete("bb/X"));
        two.Invoking(each => each.Delete("bb/X")).Should().Throw<FileNotFoundException>();
        volume.Invoking(each => each.Rename("LOAD.SYS", "A/B")).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", [1], new("TXT"))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", [1], new(Address: 0xA000))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", new byte[65536], new("DIS/FIX 1"))).Should().Throw<IOException>().WithMessage("*65,536 records*");
    }

    /// <summary>
    ///  A file in more pieces than a descriptor record has room for gets more records, and gives them all back.
    /// </summary>
    /// <param name="kilobytes">What the disk holds.</param>
    [TestMethod]
    [DataRow(1024)]
    [DataRow(19680)]
    public void AFileInManyPiecesHasMoreRecords(int kilobytes)
    {
        Ti99HardVolume volume = InPieces(kilobytes);
        int free = volume.Space?.Free ?? 0;
        int size = volume.Space?.UnitBytes ?? 0;
        free.Should().Be(120);
        byte[] contents = [.. Enumerable.Range(0, (117 * size) - 3).Select(value => (byte)(value / 7))];
        volume = Open(volume.Write("LOG", contents));
        volume.Read("LOG").Should().Equal(contents);
        volume.Space?.Free.Should().Be(1);
        volume.List().First(file => file.Path == "LOG").Sectors.Should().Be(119 * size / Sector);
        volume.Invoking(each => each.Write("MORE", new byte[size])).Should().Throw<IOException>().WithMessage("*are free*");

        // A name and a lock are in each record.
        Ti99HardVolume renamed = Open(Open(volume.Rename("LOG", "ZZLOG")).SetLocked("ZZLOG", locked: true));
        renamed.Read("ZZLOG").Should().Equal(contents);
        byte[][] records = [.. Enumerable.Range(64, renamed.Map().Sectors.Count - 64)
            .Select(renamed.ReadSector)
            .Where(sector => sector.AsSpan().StartsWith("ZZLOG     "u8))];

        records.Should().HaveCount(2).And.OnlyContain(record => (record[12] & 8) != 0);

        // Written shorter, it needs one record again.
        volume = Open(volume.Write("LOG", contents[..(10 * size)], overwrite: true));
        volume.Read("LOG").Should().Equal(contents[..(10 * size)]);
        volume.Space?.Free.Should().Be(free - 11);
        volume = Open(volume.Write("LOG", contents, overwrite: true));
        volume.Read("LOG").Should().Equal(contents);
        volume = Open(volume.Delete("LOG"));
        volume.Space?.Free.Should().Be(free);

        // A directory has room for 127 files and 114 directories.
        for (int file = 0; file < 66; file++)
        {
            volume = Open(volume.Write($"G{file}", []), isChecked: false);
        }

        volume.Invoking(each => each.Write("MORE", [])).Should().Throw<IOException>().WithMessage("*127 files*");
    }

    /// <summary>
    ///  A file of more than 65,535 sectors, whose count has four more bits.
    /// </summary>
    [TestMethod]
    public void ALongFileIsWhole()
    {
        Ti99HardVolume volume = Open(Create(19680));
        byte[] contents = new byte[(70000 * Sector) + 9];
        for (int at = 0; at < contents.Length; at += Sector)
        {
            BinaryPrimitives.WriteInt32LittleEndian(contents.AsSpan(at), at);
        }

        volume = Open(volume.Write("LONG", contents));
        volume.List()[0].Length.Should().Be(contents.Length);
        volume.Read("LONG").AsSpan().SequenceEqual(contents).Should().BeTrue();
        volume.ReadSector(66)[14..17].Should().Equal(0x11, 0x71, 9);
        volume.ReadSector(66)[38].Should().Be(0x10);
        volume.Invoking(each => each.Export("LONG")).Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  What is damaged says so, and is not read or changed. The check of a volume finds what is wrong with its map.
    /// </summary>
    [TestMethod]
    public void DamageShows()
    {
        Ti99HardVolume volume = Open(Create(1024));
        volume = Open(volume.Write("ONE", new byte[2 * Sector]));
        volume = Open(volume.Write("TWO", new byte[2 * Sector]));
        volume = Open(volume.MakeDirectory("DIR"));
        volume = Open(volume.Write("DIR/IN", [1]));

        // The map says that ONE's second sector is free, and that one no file has is not.
        byte[] map = volume.ReadSector(1);
        map[8] &= 0xEF;
        map[20] |= 1;
        Ti99HardVolume torn = Open(volume.WriteSector(1, map), isChecked: false);
        torn.Map().Sectors[67].Should().BeEquivalentTo(new SectorUse(SectorKind.Free, ["ONE"]), options => options.Excluding(use => use.Order));
        Ti99HardVolume more = Open(torn.Write("NEW", new byte[Sector]), isChecked: false);
        more.Read("ONE").Should().Equal(new byte[2 * Sector]);
        more.Map().Sectors[67].Files.Should().Equal("ONE");
        while (VolumeCheck.Check(torn).Select(fault => fault.Repair).OfType<VolumeRepair>().FirstOrDefault() is { } repair)
        {
            torn = Open(repair.Apply(torn), isChecked: false);
        }

        torn = Open(torn.WriteSector(0, torn.ReadSector(0)));
        torn.Space.Should().Be(volume.Space);

        // TWO has ONE's sectors. Each gets its own, and a change to one leaves the other's.
        byte[] record = volume.ReadSector(68);
        record[41] = 66;
        record[43] = 67;
        Ti99HardVolume shared = Open(volume.WriteSector(68, record), isChecked: false);
        shared.Map().Sectors[66].Files.Should().Equal("ONE", "TWO");
        Open(shared.Delete("TWO"), isChecked: false).Map().Sectors[66].Kind.Should().Be(SectorKind.Used);
        shared.CanSeparate("TWO").Should().BeTrue();
        shared = Open(shared.Separate("TWO"), isChecked: false);
        shared.Map().Sectors[66].Files.Should().Equal("ONE");

        // A cluster past the disk's end, and one that turns back.
        (int, byte)[] changes = [(42, 0xFF), (43, 1), (28, 0), (32, 0xFF)];
        foreach ((int at, byte value) in changes)
        {
            record = volume.ReadSector(65);
            record[at] = value;
            Ti99HardVolume lost = Open(volume.WriteSector(65, record), isChecked: false);
            lost.List().First(file => file.Path == "ONE").Problem.Should().Contain("damaged");
            lost.Invoking(each => each.Read("ONE")).Should().Throw<InvalidDataException>();
            lost.KnowsEveryFile(exactly: false).Should().BeFalse();
        }

        // A directory without its mark, and one that leads to itself.
        int directory = Word(volume.ReadSector(0), 28);
        record = volume.ReadSector(directory);
        record[13] = 0;
        Ti99HardVolume other = Open(volume.WriteSector(directory, record), isChecked: false);
        other.List()[0].Problem.Should().Contain("not a directory's");
        other.Invoking(each => each.List("DIR")).Should().Throw<InvalidDataException>();
        other.Invoking(each => each.Write("DIR/A", [1])).Should().Throw<InvalidDataException>();
        other.Invoking(each => each.Delete("DIR")).Should().Throw<InvalidDataException>();
        record = volume.ReadSector(directory);
        record[23] = 1;
        record[29] = (byte)directory;
        other = Open(volume.WriteSector(directory, record), isChecked: false);
        other.List("DIR")[0].Problem.Should().Contain("already another's");

        // A file whose cluster is the root's index, or its own record, or whose record is a file's contents.
        foreach (byte unit in new byte[] { 64, 65 })
        {
            record = volume.ReadSector(65);
            (record[41], record[43], record[35], record[15]) = (unit, unit, 1, 1);
            other = Open(volume.WriteSector(65, record), isChecked: false);
            Open(other.Delete("ONE"), isChecked: false).Read("TWO").Should().Equal(new byte[2 * Sector]);
            other = Open(other.Write("ONE", [9, 9], overwrite: true), isChecked: false);
            other.Read("ONE").Should().Equal(9, 9);
            other.Read("TWO").Should().Equal(new byte[2 * Sector]);
        }

        byte[] index = volume.ReadSector(64);
        index[1] = 69;
        other = Open(volume.WriteSector(64, index), isChecked: false);
        string damaged = other.List().First(file => file.Problem is not null).Path;
        other.Invoking(each => each.Rename(damaged, "NEW")).Should().Throw<InvalidDataException>();
        other.Invoking(each => each.SetLocked(damaged, locked: true)).Should().Throw<InvalidDataException>();

        // A zero in the index would hide the files after it, and a write would then lose them.
        index = volume.ReadSector(64);
        index.AsSpan(0, 2).Clear();
        other = Open(volume.WriteSector(64, index), isChecked: false);
        other.Problems.Should().ContainSingle().Which.Should().Contain("after its end");
        other.KnowsEveryFile(exactly: true).Should().BeFalse();

        index = volume.ReadSector(64);
        index.AsSpan(2, 2).Clear();
        Open(volume.WriteSector(64, index), isChecked: false).Problems.Should().ContainSingle().Which.Should().Contain("counts 2 files");

        // A file whose record is blank keeps its unit, which the map says is free.
        index = volume.ReadSector(64);
        int blank = Enumerable.Range(70, 1000).First(unit => (volume.ReadSector(1 + (unit / 2048))[unit / 8 % Sector] & (0x80 >> (unit % 8))) == 0);
        BinaryPrimitives.WriteUInt16BigEndian(index, (ushort)blank);
        other = Open(volume.WriteSector(64, index), isChecked: false);
        other = Open(other.Write("AAA", [1, 2, 3]), isChecked: false);
        other.Problems.Should().BeEmpty();
        other.Read("AAA").Should().Equal(1, 2, 3);

        // A file with more sectors than it counts may have another's list of them.
        record = volume.ReadSector(65);
        record[15] = 1;
        other = Open(volume.WriteSector(65, record), isChecked: false);
        other.KnowsEveryFile(exactly: false).Should().BeTrue();
        other.KnowsEveryFile(exactly: true).Should().BeFalse();

        // The root's index has a file that no disk has.
        index = volume.ReadSector(64);
        index[0] = 0xFF;
        other = Open(volume.WriteSector(64, index), isChecked: false);
        other.Problems.Should().ContainSingle();
        other.List().Should().BeEmpty();
        other.Invoking(each => each.Write("A", [1])).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Directories after the last that a record counts are damage, but not the entry that the controller leaves there.
    /// </summary>
    [TestMethod]
    public void UncountedDirectoriesAreDamage()
    {
        Ti99HardVolume volume = Open(Create(1024));
        foreach (string name in new[] { "A", "B", "C" }) { volume = Open(volume.MakeDirectory(name)); }
        byte[] root = volume.ReadSector(0);
        root[23] = 2;
        Ti99HardVolume other = Open(volume.WriteSector(0, root), isChecked: false);
        other.Problems.Should().ContainSingle().Which.Should().Contain("counts 2 directories");
        other.KnowsEveryFile(exactly: false).Should().BeFalse();

        volume = Open(volume.Delete("C"));

        // What a full record keeps after its last: a directory that is deleted, or a second one of an entry before.
        byte[] left = volume.ReadSector(0);
        root.AsSpan(32, 2).CopyTo(left.AsSpan(32));
        left.AsSpan(30, 2).CopyTo(left.AsSpan(34));
        Open(volume.WriteSector(0, left)).List().Should().HaveCount(2);
    }

    /// <summary>
    ///  A path leads through each directory by its own case first, and only a file's own record is changed.
    /// </summary>
    [TestMethod]
    public void PathsAndRecordsAreTheirOwn()
    {
        Ti99HardVolume volume = Open(Create(1024));
        foreach (string path in new[] { "A", "A/B", "Q", "Q/B" }) { volume = Open(volume.MakeDirectory(path)); }
        volume = Open(volume.Write("A/B/C", [1]));
        volume = Open(volume.Write("Q/B/C", [2]));

        // The second directory, whose record the root has second, is one in small letters.
        int second = volume.ReadSector(0)[31];
        byte[] renamed = volume.ReadSector(second);
        renamed[0] = (byte)'a';
        volume = Open(volume.WriteSector(second, renamed));
        volume.Read("a/b/c").Should().Equal(2);
        volume.Read("A/b/c").Should().Equal(1);

        // Both directories have the same file.
        volume = Open(Open(Create(1024)).MakeDirectory("DIR"));
        volume = Open(volume.Write("ONE", [1]));
        volume = Open(volume.Write("DIR/TWO", [2]));
        int directory = volume.ReadSector(0)[29];
        int index = volume.ReadSector(directory)[25];
        byte[] entries = volume.ReadSector(index);
        volume.ReadSector(64).AsSpan(0, 2).CopyTo(entries);
        volume = Open(volume.WriteSector(index, entries), isChecked: false);
        volume.Invoking(each => each.Rename("ONE", "NEW")).Should().Throw<InvalidDataException>().WithMessage("*also another's*");
        volume.Invoking(each => each.SetLocked("DIR/ONE", locked: true)).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Records of more than 255 bytes, whose length has a place of its own, are read and not written.
    /// </summary>
    [TestMethod]
    public void LongRecordsAreRead()
    {
        Ti99HardVolume volume = Open(Open(Create(1024)).Write("ONE", new byte[2 * Sector], new("INT/FIX 128")));
        byte[] record = volume.ReadSector(65);
        (record[10], record[13], record[17]) = (2, 0, 0);
        volume = Open(volume.WriteSector(65, record));
        volume.List()[0].Type.Should().Be("INT/FIX 512");
        volume.Read("ONE").Should().HaveCount(2 * Sector);
        volume.CanSeparate("ONE").Should().BeFalse();
        volume.Invoking(each => each.Write("ONE", new byte[512], overwrite: true)).Should().Throw<NotSupportedException>();
        volume.Invoking(each => each.Export("ONE")).Should().Throw<NotSupportedException>().WithMessage("*512 bytes*");
        record[10] = 1;
        volume = Open(volume.WriteSector(65, record));
        volume.CanSeparate("ONE").Should().BeFalse();
        volume.Invoking(each => each.Write("ONE", new byte[512], overwrite: true)).Should().Throw<NotSupportedException>();
        volume = Open(volume.Write("ONE", [1, 65], new("DIS/VAR 80"), overwrite: true));
        volume.ReadSector(65)[10..14].Should().Equal(0, 0, 0x90, 3);
    }

    /// <summary>
    ///  The file that stands for the drive <c>DSK1</c> no longer does once it is deleted.
    /// </summary>
    [TestMethod]
    public void TheDriveOfADeletedFileIsForgotten()
    {
        Ti99HardVolume volume = Open(Open(Create(1024)).Write("DISK", new byte[360 * Sector]));
        byte[] root = volume.ReadSector(0);
        root[27] = 65;
        volume = Open(volume.WriteSector(0, root));
        volume.Write("DISK", new byte[360 * Sector], overwrite: true)[27].Should().Be(65);
        volume.Delete("DISK")[27].Should().Be(0);

        // It still does while another directory has it too.
        volume = Open(Open(volume.MakeDirectory("DIR")).Write("DIR/TWO", [2]));
        int index = Word(volume.ReadSector(Word(volume.ReadSector(0), 28)), 24);
        byte[] entries = volume.ReadSector(index);
        (entries[0], entries[1]) = (0, 65);
        volume = Open(volume.WriteSector(index, entries), isChecked: false);
        volume.Delete("DISK")[27].Should().Be(65);
    }

    /// <summary>
    ///  Only what is a hard disk is read as one, and its sectors can be read and written without its files.
    /// </summary>
    [TestMethod]
    public void OnlyAHardDiskIsOne()
    {
        byte[] image = Create(1024);
        MediaRecognizer.Read(image, ".img").Should().ContainSingle().Which.Format.Should().Be("TI-99/4A hard disk");
        RawDisk raw = RawDisk.Open(image, ".img");
        raw.Sectors.Should().HaveCount(4096);
        raw.Unit.Should().Be("sector");
        (int, byte)[] changes = [(0, 0x20), (3, 0x2E), (12, 0), (16, 0x23), (10, 0x40), (24, 0xF0), (256, 0), (264, 0), ((64 * Sector) + 255, 1)];
        foreach ((int at, byte value) in changes)
        {
            byte[] other = [.. image];
            other[at] = value;
            Ti99HardVolume.Read(other).Should().BeNull($"byte {at}");
        }

        Ti99HardVolume.Read(new byte[1024 * 1024]).Should().BeNull();
        Ti99HardVolume.Read(image[..^1]).Should().BeNull();
        Action system = () => NewImage.Create(Kind, ".img", system: Open(image));
        system.Should().Throw<ArgumentException>().WithMessage("*controller card's ROM*");
    }

    /// <summary>
    ///  Text and BASIC programs convert as they do for a floppy disk.
    /// </summary>
    [TestMethod]
    public void TextConverts()
    {
        Ti99HardVolume volume = Open(Create(1024));
        ConvertedFile converted = TextConversion.FromLocal(volume.FileSystem, "notes.txt", "ONE\nTWO\n"u8.ToArray())
            ?? throw new AssertFailedException("The text does not convert.");

        volume = Open(volume.Write(volume.FitName(converted.Name), converted.Contents, new(converted.Type)));
        MediaFile file = volume.List()[0];
        file.Type.Should().Be("DIS/VAR 80");
        FilePreview.Ti99Lines(volume.FileSystem, file, volume.Read(file.Path)).Should().NotBeNull();
    }

    /// <summary>
    ///  The command puts a file into a directory by its own name, as the TI has names.
    /// </summary>
    [TestMethod]
    public void TheCommandPutsFilesInDirectories()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ti99-").FullName;
        try
        {
            string disk = Path.Join(folder, "hard.img");
            string notes = Path.Join(folder, "notes.txt");
            File.WriteAllText(notes, "ONE\n");
            using StringWriter output = new();
            foreach (string[] command in new string[][]
            {
                ["new", disk, "ti99-hd", "--size", "1000"],
                ["mkdir", disk, "TEXT"],
                ["put", disk, notes, "TEXT/"],
                ["put", disk, notes, "TEXT", "--text"],
                ["put", disk, notes]
            })
            {
                MediaCommand.Run(command, output, output).Should().Be(0, output.ToString());
            }

            Ti99HardVolume volume = Open(File.ReadAllBytes(disk));
            volume.List("TEXT").Select(file => file.Path).Should().Equal("TEXT/NOTES", "TEXT/NOTES.TXT");
            volume.List().Select(file => file.Path).Should().Equal("TEXT", "NOTES.TXT");
            volume.Space?.Total.Should().Be(32 * 128);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A file keeps its whole name, its type and its lock on the way between a floppy disk and a hard one.
    /// </summary>
    [TestMethod]
    public void NamesPassBetweenFloppyAndHardDisks()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ti99-").FullName;
        try
        {
            VolumeEditor floppy = Editor("ti99", ".dsk");
            floppy.Change(volume => volume.Write("A/B/C", [1, 65], new("DIS/VAR 80", Locked: true)));
            VolumeEditor hard = Editor("ti99-hd", ".img");
            VolumeImport import = new(hard, _ => NameTaken.Refuse);
            import.Files(floppy.Volume, floppy.Volume.List(), "");
            import.Renamed.Should().BeEmpty();
            hard.Volume.List().Select(file => (file.Path, file.Type, file.Locked)).Should().Equal(("A.B.C", "DIS/VAR 80", true));
            VolumeEditor back = Editor("ti99-double", ".dsk");
            new VolumeImport(back, _ => NameTaken.Refuse).Files(hard.Volume, hard.Volume.List(), "");
            back.Volume.List().Should().Equal(floppy.Volume.List());
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        VolumeEditor Editor(string kind, string extension)
        {
            string path = Path.Join(folder, $"{kind}{extension}");
            byte[] image = NewImage.Create(NewImage.Kinds.First(each => each.Id == kind), extension);
            File.WriteAllBytes(path, image);
            return new(new ImageEdit(path, image), 1);
        }
    }

    /// <summary>
    ///  Makes a disk whose free units are 60 runs of two.
    /// </summary>
    /// <param name="kilobytes">What it holds.</param>
    /// <returns>The volume.</returns>
    internal static Ti99HardVolume InPieces(int kilobytes)
    {
        Ti99HardVolume volume = Open(Create(kilobytes));
        for (int file = 0; file < 120; file++)
        {
            volume = Open(volume.Write($"F{file:D3}", [1]), isChecked: false);
        }

        VolumeSpace space = volume.Space ?? throw new AssertFailedException("The disk has no size.");
        volume = Open(volume.Write("REST", new byte[(space.Free - 1) * space.UnitBytes]));
        for (int file = 0; file < 120; file += 2)
        {
            volume = Open(volume.Delete($"F{file:D3}"), isChecked: false);
        }

        return volume;
    }

    /// <summary>
    ///  Makes the image of a formatted disk named <c>WORK</c>.
    /// </summary>
    /// <param name="kilobytes">What it holds.</param>
    /// <returns>The image.</returns>
    internal static byte[] Create(int kilobytes) => NewImage.Create(Kind, ".img", "WORK", kilobytes);

    private static NewImageKind Kind => NewImage.Kinds.First(kind => kind.Id == "ti99-hd");

    // The volume with a clock that stands still, once it was found as any image's is.
    private static Ti99HardVolume Open(byte[] image, bool isChecked = true)
    {
        if (isChecked)
        {
            IMediaVolume found = MediaRecognizer.Read(image, ".img").SelectMany(reading => reading.Volumes).Should().ContainSingle().Which;
            VolumeCheck.Check(found.Should().BeOfType<Ti99HardVolume>().Subject).Should().BeEmpty();
        }

        return Ti99HardVolume.Read(image, new FixedClock(new(s_now, TimeSpan.Zero)))
            ?? throw new AssertFailedException("The image is no hard disk.");
    }

    // The two seconds that a date counts.
    private static DateTime Even(DateTime time) => time.AddSeconds(-(time.Second % 2));

    private static int Word(byte[] bytes, int at) => BinaryPrimitives.ReadUInt16BigEndian(bytes.AsSpan(at));
}
