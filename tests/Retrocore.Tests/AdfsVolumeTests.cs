// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Acorn ADFS disks: their files and directories, their images, and the changes to them.
/// </summary>
[TestClass]
public sealed class AdfsVolumeTests
{
    private const int SectorSize = 256;
    private const int Root = 2 * SectorSize;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-adfs-").FullName;

    private static string Disks => Environment.GetEnvironmentVariable("RETROCORE_ADFS_DISKS")
        ?? Path.Join(ExternalTestData.Root, "adfs-disks");

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A blank of each size has the map and the root directory that the ADFS's own format gives it.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="format">The format that it reads as.</param>
    /// <param name="sectors">How many sectors it has.</param>
    [TestMethod]
    [DataRow("adfs", ".adl", "ADL", 2560)]
    [DataRow("adfs", ".dmk", "DMK", 2560)]
    [DataRow("adfs", ".imd", "IMD", 2560)]
    [DataRow("adfs-320", ".adf", "ADF", 1280)]
    [DataRow("adfs-320", ".dmk", "DMK", 1280)]
    [DataRow("adfs-160", ".adf", "ADF", 640)]
    [DataRow("adfs-160", ".imd", "IMD", 640)]
    public void BlanksRead(string kind, string extension, string format, int sectors)
    {
        byte[] image = NewImage.Create(Kind(kind), extension, "Work");
        MediaReading reading = MediaRecognizer.Read(image, extension)[0];
        reading.Format.Should().Be(format);
        AdfsVolume volume = (AdfsVolume)reading.Volumes.Single();
        volume.FileSystem.Should().Be("Acorn ADFS");
        volume.Name.Should().Be("Work");
        volume.Space.Should().Be(new VolumeSpace(sectors - 7, sectors, SectorSize, "sectors"));
        volume.List().Should().BeEmpty();
        VolumeCheck.Check(volume).Should().BeEmpty();

        byte[] map = [.. volume.ReadSector(0), .. volume.ReadSector(1)];
        map.AsSpan(0, 3).ToArray().Should().Equal(7, 0, 0);
        (map[252] | (map[253] << 8)).Should().Be(sectors);
        (map[256] | (map[257] << 8)).Should().Be(sectors - 7);
        map[510].Should().Be(3);
        map[255].Should().Be(Checksum(map.AsSpan(0, 255)));
        map[511].Should().Be(Checksum(map.AsSpan(256, 255)));
    }

    /// <summary>
    ///  Files and directories are written, replaced, renamed, locked and deleted, in every format.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("adfs", ".adl")]
    [DataRow("adfs", ".dmk")]
    [DataRow("adfs-320", ".imd")]
    [DataRow("adfs-160", ".adf")]
    public void FilesChange(string kind, string extension)
    {
        AdfsVolume volume = Open(NewImage.Create(Kind(kind), extension), extension);
        int empty = Free(volume);
        byte[] game = [.. Enumerable.Range(0, 1000).Select(value => (byte)value)];
        volume = Open(volume.Write("Zap", game, new(Address: 0xFF1900, ExecutionAddress: 0x8023)), extension);
        volume = Open(volume.MakeDirectory("LETTERS"), extension);
        volume = Open(volume.Write("LETTERS/Memo", "HELLO\r"u8), extension);
        volume = Open(volume.Write("$.LETTERS.a:b", [1, 2, 3], new(Address: 0x2000, Locked: true)), extension);
        volume.List().Should().Equal(
            new MediaFile("LETTERS", "LETTERS", "DIR", Length: null, IsDirectory: true, Locked: true, Sectors: 5),
            new MediaFile("Zap", "Zap", "", 1000, Address: 0xFFFF1900, ExecutionAddress: 0x8023, Sectors: 4));

        volume.List("LETTERS").Should().Equal(
            new MediaFile("a:b", "LETTERS/a:b", "", 3, Locked: true, Address: 0x2000, ExecutionAddress: 0x2000, Sectors: 1),
            new MediaFile("Memo", "LETTERS/Memo", "", 6, Address: 0, ExecutionAddress: 0, Sectors: 1));

        Free(volume).Should().Be(empty - 11);
        volume.Read("ZAP").Should().Equal(game);
        volume.Read("$.letters.MEMO").Should().Equal("HELLO\r"u8.ToArray());

        // One replaced keeps its name and addresses.
        volume.Invoking(each => each.Write("zap", [1])).Should().Throw<IOException>();
        volume = Open(volume.Write("zap", [1, 2], overwrite: true), extension);
        volume.List()[1].Should().Be(new MediaFile("Zap", "Zap", "", 2, Address: 0xFFFF1900, ExecutionAddress: 0x8023, Sectors: 1));

        volume.Invoking(each => each.Delete("LETTERS/a:b")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("LETTERS", "MAIL")).Should().Throw<IOException>().WithMessage("*locked*");
        volume = Open(volume.SetLocked("LETTERS", locked: false), extension);
        volume.Invoking(each => each.Delete("LETTERS")).Should().Throw<IOException>().WithMessage("*not empty*");
        volume.Invoking(each => each.Rename("LETTERS", "zap")).Should().Throw<IOException>().WithMessage("*already has*");
        volume.Invoking(each => each.Rename("LETTERS", "A.B")).Should().Throw<ArgumentException>();
        volume = Open(volume.Rename("LETTERS", "zoo"), extension);
        volume.List().Select(file => file.Name).Should().Equal("Zap", "zoo");
        volume = Open(volume.SetLocked("zoo/a:b", locked: false), extension);
        VolumeCheck.Check(volume).Should().BeEmpty();
        foreach (string path in new[]
        {
            "zoo/a:b", "zoo/Memo", "zoo", "Zap"
        })
        {
            volume = Open(volume.Delete(path), extension);
        }

        volume.List().Should().BeEmpty();
        Free(volume).Should().Be(empty);
    }

    /// <summary>
    ///  A directory's entries stay in the order of their names in capitals, with its sequence number in both places and in
    ///  the entry that changed, and a directory that is renamed has its new name itself.
    /// </summary>
    [TestMethod]
    public void DirectoriesAreAsTheAdfsKeepsThem()
    {
        AdfsVolume volume = Blank();
        foreach (string name in new[]
        {
            "beta", "Alpha", "GAMMA", "_x", "a:z"
        })
        {
            volume = Sequential(volume.Write(name, [1]));
        }

        volume.List().Select(file => file.Name).Should().Equal("a:z", "Alpha", "beta", "GAMMA", "_x");
        volume.ReadSector(2)[0].Should().Be(5);
        volume.ReadSector(6)[0xFA].Should().Be(5);
        volume.ReadSector(2).AsSpan(1, 4).ToArray().Should().Equal("Hugo"u8.ToArray());
        volume.ReadSector(6).AsSpan(0xFB, 4).ToArray().Should().Equal("Hugo"u8.ToArray());

        // "a/z" is first, can be read and written, and was the last to change.
        volume.ReadSector(2).AsSpan(5, 4).ToArray().Should().Equal((byte)('a' | 0x80), (byte)('/' | 0x80), (byte)'z', 0x0D);
        volume.ReadSector(2)[5 + 25].Should().Be(5);

        volume = Sequential(volume.MakeDirectory("One"));
        volume = Sequential(volume.MakeDirectory("One/Two"));
        volume = Sequential(volume.SetLocked("One", locked: false));
        volume = Sequential(volume.Rename("One", "AAA"));
        int start = volume.ReadSector(2)[5 + 26 + 22];
        byte[] end = volume.ReadSector(start + 4);
        end.AsSpan(0xCC, 4).ToArray().Should().Equal("AAA\r"u8.ToArray());
        end.AsSpan(0xD6, 3).ToArray().Should().Equal(2, 0, 0);
        end.AsSpan(0xD9, 4).ToArray().Should().Equal("One\r"u8.ToArray());
        volume.List("AAA").Single().Path.Should().Be("AAA/Two");

        // The number has two decimal digits, and starts again after 99.
        for (int count = 0; count < 101; count++) { volume = Sequential(volume.SetLocked("beta", count % 2 == 0)); }
        volume.ReadSector(2)[0].Should().Be(0x09);
        volume.ReadSector(6)[0xFA].Should().Be(0x09);
    }

    /// <summary>
    ///  A directory takes 47 entries, a file goes in the first space that holds it, and a full disk refuses more.
    /// </summary>
    [TestMethod]
    public void LimitsAreAsInTheAdfs()
    {
        AdfsVolume volume = Blank();
        for (int index = 0; index < 47; index++) { volume = Sequential(volume.Write($"F{index:00}", [(byte)index])); }
        volume.Invoking(each => each.Write("MORE", [1])).Should().Throw<IOException>().WithMessage("*full*47*");
        volume = Sequential(volume.Delete("F10"));
        volume = Sequential(volume.Delete("F20"));
        volume = Sequential(volume.Delete("F21"));
        volume = Sequential(volume.Write("TWO", new byte[300]));
        volume.Map().Sectors[27].Files.Should().Equal("TWO");
        volume = Sequential(volume.Write("ONE", [1]));
        volume.Map().Sectors[17].Files.Should().Equal("ONE");
        volume = Sequential(volume.Delete("F30"));
        volume.Invoking(each => each.Write("BIG", new byte[600 * SectorSize])).Should().Throw<IOException>().WithMessage("*in one piece*");

        // An empty file has no sectors.
        volume = Sequential(volume.Write("EMPTY", []));
        volume.Read("EMPTY").Should().BeEmpty();
        Free(volume).Should().Be(640 - 7 - 47 + 1);
        VolumeCheck.Check(volume).Should().BeEmpty();
        foreach (string name in new[] { "", "ELEVENCHARS", "A B", "A*", "A#", "É" })
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>();
        }
    }

    /// <summary>
    ///  The free space map keeps at most 80 runs, so a change that needs more is refused.
    /// </summary>
    [TestMethod]
    public void AFullMapIsRefused()
    {
        AdfsVolume volume = Sequential(AdfsVolume.Format("", 2560));
        for (int directory = 0; directory < 4; directory++)
        {
            volume = Sequential(volume.MakeDirectory($"D{directory}"));
            for (int index = 0; index < 44; index++)
            {
                volume = Sequential(volume.Write($"D{directory}/F{index:00}", [1]));
            }
        }

        IEnumerable<string> apart = Enumerable.Range(0, 4)
            .SelectMany(directory => Enumerable.Range(0, 22).Select(index => $"D{directory}/F{index * 2:00}"));

        int deleted = 0;
        Action delete = () =>
        {
            foreach (string path in apart)
            {
                volume = Sequential(volume.Delete(path));
                deleted++;
            }
        };

        delete.Should().Throw<IOException>().WithMessage("*pieces*");
        deleted.Should().Be(79);
        volume.ReadSector(1)[0xFE].Should().Be(240);
        VolumeCheck.Check(volume).Should().BeEmpty();
    }

    /// <summary>
    ///  A two-sided image has the sides of each track in turn, or one after the other, and is saved as it was.
    /// </summary>
    [TestMethod]
    public void EitherOrderOfSidesReads()
    {
        AdfsVolume volume = Sequential(AdfsVolume.Format("", 2560));
        volume = Sequential(volume.Write("FILL", new byte[2000 * SectorSize]));
        byte[] sectors = volume.MakeDirectory("LAST");
        byte[] inTurn = AdfsDiskFormat.Reorder(sectors, toImage: true);
        inTurn.AsSpan(16 * SectorSize, 16 * SectorSize).ToArray().Should().Equal(sectors.AsSpan(1280 * SectorSize, 16 * SectorSize).ToArray());
        (byte[], string, string)[] images = [(inTurn, "ADL", ".adl"), (sectors, "ADF", ".adf"), (inTurn, "ADL", ".adf")];
        foreach ((byte[] image, string format, string extension) in images)
        {
            MediaReading reading = MediaRecognizer.Read(image, extension)[0];
            reading.Format.Should().Be(format);
            AdfsVolume read = (AdfsVolume)reading.Volumes.Single();
            byte[] changed = read.Write("LAST/X", [1, 2, 3]);
            changed.Should().HaveCount(image.Length);
            reading = MediaRecognizer.Read(changed, extension)[0];
            reading.Format.Should().Be(format);
            reading.Volumes[0].Read("LAST/X").Should().Equal(1, 2, 3);
        }
    }

    /// <summary>
    ///  An image that leaves the end of its disk off reads, and is whole once it is changed, unless a file is cut short.
    /// </summary>
    [TestMethod]
    public void AShortImageReads()
    {
        byte[] sectors = Blank().Write("A", [1, 2, 3]);
        AdfsVolume volume = Sequential(sectors[..(8 * SectorSize)]);
        volume.Read("A").Should().Equal(1, 2, 3);
        volume.Write("B", [4]).Should().HaveCount(640 * SectorSize);

        volume = Sequential(sectors[..(7 * SectorSize)]);
        volume.List().Single().Problem.Should().Contain("ends before");
        volume.Invoking(each => each.Write("B", [4])).Should().Throw<InvalidDataException>();

        // One with the sides in turn ends in the middle of the disk.
        volume = Sequential(AdfsVolume.Format("", 2560));
        volume = Sequential(volume.Write("FIRST", new byte[20 * SectorSize]));
        volume = Sequential(volume.Write("FILL", new byte[1253 * SectorSize]));
        byte[] inTurn = AdfsDiskFormat.Reorder(volume.Write("SIDE1", [1, 2, 3]), toImage: true);
        volume = Open(inTurn[..(40 * SectorSize)], ".adl");
        volume.List().Select(file => file.Problem is null).Should().Equal(false, false, true);
        volume.Read("SIDE1").Should().Equal(1, 2, 3);
        volume.Invoking(each => each.Write("B", [4])).Should().Throw<InvalidDataException>();
        volume.Invoking(each => each.WriteSector(2500, new byte[SectorSize])).Should().Throw<InvalidDataException>();
        byte[] cut = inTurn[..(40 * SectorSize)];
        RawDisk raw = RawDisk.Open(cut, ".adl");
        raw.WriteSector(10, new byte[SectorSize]).Should().HaveCount(cut.Length);
        byte[] ones = [.. Enumerable.Repeat((byte)1, SectorSize)];
        raw.Invoking(each => each.WriteSector(2500, ones)).Should().Throw<InvalidDataException>().WithMessage("*ends before*");
        ImageConverter.Convert(cut, ".adl", MediaRecognizer.Read(cut, ".adl")[0], "IMD").Image.Losses.Should().ContainMatch("*ends before*");
    }

    /// <summary>
    ///  A disk whose order of sides only its extension says is not changed as an ADF, and one that a change would make so
    ///  keeps the directory that says it.
    /// </summary>
    [TestMethod]
    public void AnUnknownOrderIsNotChanged()
    {
        AdfsVolume volume = Sequential(AdfsVolume.Format("", 2560));
        byte[] plain = volume.Write("FILL", new byte[2000 * SectorSize]);
        volume = Open(plain, ".adf");
        volume.Problems.Should().ContainSingle().Which.Should().Contain(".adl");
        volume.Invoking(each => each.Write("X", [1])).Should().Throw<InvalidDataException>();
        Open(plain, ".adl").Problems.Should().BeEmpty();

        byte[] told = Sequential(Sequential(plain).MakeDirectory("DIR")).SetLocked("DIR", locked: false);
        volume = Open(told, ".adl");
        volume.Invoking(each => each.Delete("DIR")).Should().Throw<IOException>().WithMessage("*order*");
        Open(volume.Delete("FILL"), ".adl").List().Single().Name.Should().Be("DIR");
    }

    /// <summary>
    ///  An image that ends within a directory's own directories is read in its own order.
    /// </summary>
    [TestMethod]
    public void ACutDiskKeepsItsOrder()
    {
        AdfsVolume volume = Sequential(AdfsVolume.Format("", 2560));
        volume = Sequential(volume.Write("FILL", new byte[20 * SectorSize]));
        volume = Sequential(volume.MakeDirectory("A"));
        volume = Sequential(volume.Write("MORE", new byte[100 * SectorSize]));
        volume = Sequential(volume.MakeDirectory("A/X"));
        byte[] image = AdfsDiskFormat.Reorder(volume.MakeDirectory("A/Y"), toImage: true)[..(80 * SectorSize)];
        MediaReading reading = MediaRecognizer.Read(image, ".adf")[0];
        reading.Format.Should().Be("ADL");
        reading.Volumes[0].Problems.Should().NotBeEmpty();
    }

    /// <summary>
    ///  What an image has after its disk stays, and does not keep the disk from its other uses.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("adfs", ".adl")]
    [DataRow("adfs-160", ".adf")]
    public void WhatFollowsTheDiskStays(string kind, string extension)
    {
        byte[] disk = NewImage.Create(Kind(kind), extension);
        byte[] image = [.. disk, 9, 8, 7];
        byte[] changed = Open(image, extension).Write("A", [1]);
        changed[disk.Length..].Should().Equal(9, 8, 7);
        RawDisk raw = RawDisk.Open(image, extension);
        raw.Sectors.Should().HaveCount(disk.Length / SectorSize);
        raw.WriteSector(20, new byte[SectorSize])[disk.Length..].Should().Equal(9, 8, 7);
        ImageConverter.Convert(image, extension, MediaRecognizer.Read(image, extension)[0], "IMD").Image.Bytes.Should().NotBeEmpty();
    }

    /// <summary>
    ///  A disk of one side is converted as one, though its image has sectors on the other.
    /// </summary>
    [TestMethod]
    public void ASecondSideIsNotTheFileSystems()
    {
        FloppyDisk disk = AdfsDiskFormat.Read(Blank().Write("FILL", new byte[100 * SectorSize]), "ADF");
        disk.Add(0, 1, new(0, 1, 0, new byte[SectorSize], doubleDensity: true));
        byte[] image = ImdFormat.Encode(disk).Bytes;
        MediaReading reading = MediaRecognizer.Read(image, ".imd")[0];
        ConvertedImage converted = ImageConverter.All(image, ".imd", reading).Single(each => each.Format is "ADF" or "ADL");
        converted.Format.Should().Be("ADF");
        Open(converted.Image.Bytes, ".adf").List().Single().Problem.Should().BeNull();
        Open(converted.Image.Bytes, ".adf").Read("FILL").Should().Equal(new byte[100 * SectorSize]);
    }

    /// <summary>
    ///  A hard disk's image has its sectors in order, and is changed too.
    /// </summary>
    [TestMethod]
    public void AHardDiskReadsAndChanges()
    {
        byte[] image = AdfsVolume.Format("Winchester", 40_000);
        MediaReading reading = MediaRecognizer.Read(image, ".dat")[0];
        reading.Format.Should().Be("ADFS hard disk");
        AdfsVolume volume = (AdfsVolume)reading.Volumes.Single();
        volume.Name.Should().Be("Winchester");
        volume = (AdfsVolume)MediaRecognizer.Read(volume.Write("BIG", new byte[1_000_000]), ".dat")[0].Volumes.Single();
        Free(volume).Should().Be(40_000 - 7 - 3907);
        RawDisk.Open(image, ".dat").Sectors.Should().HaveCount(40_000);
        ImageConverter.All(image, ".dat", reading).Should().BeEmpty();
    }

    /// <summary>
    ///  A damaged map or directory is said to be, keeps the disk as it is, and leaves the other files readable.
    /// </summary>
    [TestMethod]
    public void DamageIsSaid()
    {
        AdfsVolume volume = Sequential(Blank().MakeDirectory("DIR"));
        volume = Sequential(volume.Write("DIR/IN", [1]));
        byte[] disk = volume.Write("OUT", [2]);

        byte[] broken = [.. disk];
        broken[3]++;
        volume = Sequential(broken);
        volume.Problems.Should().ContainSingle().Which.Should().Contain("checksum");
        volume.Read("OUT").Should().Equal(2);
        volume.Invoking(each => each.Delete("OUT")).Should().Throw<InvalidDataException>();

        broken = [.. disk];
        broken[7 * SectorSize]++;
        volume = Sequential(broken);
        volume.List()[0].Problem.Should().Contain("not one directory's");
        volume.Read("OUT").Should().Equal(2);
        volume.Invoking(each => each.List("DIR")).Should().Throw<InvalidDataException>();

        // One that leads to the root is not followed.
        broken = [.. disk];
        broken[Root + 5 + 22] = 2;
        volume = Sequential(broken);
        volume.List()[0].Problem.Should().NotBeNull();
        VolumeCheck.Check(volume).Should().NotBeEmpty();

        // Nor is one with the root's own name, which no entry has.
        broken = [.. disk];
        "$\r"u8.CopyTo(broken.AsSpan(Root + 5));
        broken[Root + 5 + 3] |= 0x80;
        volume = Sequential(broken);
        volume.List()[0].Path.Should().Be("?");
        VolumeCheck.Check(volume).Should().BeEmpty();

        // An empty file has no first sector to be wrong.
        broken = Sequential(disk).Write("EMPTY", []);
        broken.AsSpan(Root + 5 + 26 + 22, 3).Fill(0xFF);
        Sequential(broken).Read("EMPTY").Should().BeEmpty();

        // A two-sided disk whose root does not read is still one.
        broken = NewImage.Create(Kind("adfs"), ".adl");
        broken[Root]++;
        Open(broken, ".adl").Problems.Should().ContainSingle().Which.Should().Contain("root directory");
    }

    /// <summary>
    ///  Sectors that a file has, but the map says are free, are marked as used by a repair.
    /// </summary>
    [TestMethod]
    public void AFilesFreeSectorsAreMarked()
    {
        AdfsVolume volume = Sequential(Blank().Write("ONE", [1]));
        volume = Sequential(volume.Mark([7], free: true));
        VolumeCheck.Check(volume).Should().NotBeEmpty();
        volume = Sequential(volume.Write("TWO", [2]));
        volume.Map().Sectors[8].Files.Should().Equal("TWO");
        volume = Sequential(volume.Mark([7], free: false));
        VolumeCheck.Check(volume).Should().BeEmpty();
    }

    /// <summary>
    ///  A sector that the image has with a bad checksum is given to no file, and a change to what is in it is refused.
    /// </summary>
    [TestMethod]
    public void ALostSectorIsNotWritten()
    {
        FloppyDisk disk = AdfsDiskFormat.Read(Blank().Write("ONE", [1]), "ADF");
        FloppySector sector = AdfsDiskFormat.Find(disk, 7, tracks: 40).Should().BeOfType<FloppySector>().Subject;
        disk.Write(sector, sector.Data, sector.DataAddressMark, crcError: true);
        byte[] image = ImdFormat.Encode(disk).Bytes;
        AdfsVolume volume = Open(image, ".imd");
        volume.List().Single().Problem.Should().Contain("damaged");
        volume.Read("ONE").Should().Equal(1);
        volume.CanSeparate("ONE").Should().BeFalse();
        volume = Open(volume.Write("ONE", [2], overwrite: true), ".imd");
        volume.Read("ONE").Should().Equal(2);
        volume.Map().Sectors[8].Files.Should().Equal("ONE");

        disk = AdfsDiskFormat.Read(Blank().MakeDirectory("DIR"), "ADF");
        sector = AdfsDiskFormat.Find(disk, 7, tracks: 40).Should().BeOfType<FloppySector>().Subject;
        disk.Write(sector, sector.Data, sector.DataAddressMark, crcError: true);
        volume = Open(ImdFormat.Encode(disk).Bytes, ".imd");
        volume.Invoking(each => each.Write("DIR/A", [1])).Should().Throw<InvalidDataException>().WithMessage("*sector 7 of track 0*");
    }

    /// <summary>
    ///  Every floppy format that keeps the disk gives the same files, and an image converted there and back is the same.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="format">The image's own format.</param>
    [TestMethod]
    [DataRow("adfs", "ADL")]
    [DataRow("adfs-320", "ADF")]
    public void ImagesConvert(string kind, string format)
    {
        string extension = $".{format.ToLowerInvariant()}";
        byte[] image = Open(NewImage.Create(Kind(kind), extension), extension).Write("FILE", [1, 2, 3]);
        IReadOnlyList<ConvertedImage> targets = ImageConverter.All(image, extension, MediaRecognizer.Read(image, extension)[0]);
        targets.Select(target => target.Format).Should().Contain(["DMK", "IMD"]).And.NotContain(format);
        foreach (ConvertedImage target in targets.Where(target => target.Format is "DMK" or "IMD"))
        {
            target.Image.Losses.Should().BeEmpty();
            MediaReading reading = MediaRecognizer.Read(target.Image.Bytes, target.Extension)[0];
            ConvertedImage back = ImageConverter.Convert(target.Image.Bytes, target.Extension, reading, format);
            back.Image.Losses.Should().BeEmpty();
            back.Image.Bytes.Should().Equal(image);
        }
    }

    /// <summary>
    ///  Files go between the DFS and the ADFS with their addresses and locks.
    /// </summary>
    [TestMethod]
    public void FilesGoBetweenAcornsSystems()
    {
        VolumeEditor dfs = Editor("dfs.ssd", "acorn");
        VolumeEditor adfs = Editor("adfs.adl", "adfs");
        AdfsVolume from = Blank();
        from = Sequential(from.Write("OWN", [1, 2, 3], new(Address: 0xFFFF1900, ExecutionAddress: 0xFFFF1903, Locked: true)));
        new VolumeImport(dfs, _ => NameTaken.Refuse).Files(from, from.List(), "");
        dfs.Volume.List().Single().Should().Be(from.List().Single() with { Name = "$.OWN", Path = "$.OWN" });
        new VolumeImport(adfs, _ => NameTaken.Refuse).Files(dfs.Volume, dfs.Volume.List(), "");
        adfs.Volume.List().Should().Equal(from.List());
        adfs.Volume.Read("OWN").Should().Equal(1, 2, 3);
    }

    /// <summary>
    ///  Files go through local ones, whose <c>.inf</c> files keep their names, addresses and locks.
    /// </summary>
    [TestMethod]
    public void FilesGoThroughLocalOnes()
    {
        string adfs = Path.Join(_folder, "adfs.adl");
        Run("new", adfs, "adfs", "Work").Should().Be(0);
        string file = Path.Join(_folder, "Notes.txt");
        File.WriteAllText(file, "One\nTwo\n");
        Run("mkdir", adfs, "TEXT").Should().Be(0);
        Run("put", adfs, file, "TEXT", "--text").Should().Be(0);
        Run("put", adfs, file).Should().Be(0);
        Open(File.ReadAllBytes(adfs), ".adl").List().Select(each => each.Name).Should().Equal("Notes:txt", "TEXT");

        string copies = Path.Join(_folder, "copies");
        Run("get", adfs, "--all", copies).Should().Be(0);
        File.ReadAllText(Path.Join(copies, "Notes%2Ftxt.inf")).Should().StartWith("Notes/txt 00000000 00000000 00000008");
        string again = Path.Join(_folder, "again.adf");
        Run("new", again, "adfs-160").Should().Be(0);
        Run("put", again, Path.Join(copies, "Notes%2Ftxt")).Should().Be(0);
        Open(File.ReadAllBytes(again), ".adf").List().Single().Name.Should().Be("Notes:txt");

        string game = Path.Join(_folder, "GAME");
        File.WriteAllBytes(game, [1, 2, 3]);
        File.WriteAllText($"{game}.inf", "$.GAME FF1900 FF8023 000003 Locked");
        Run("put", adfs, game).Should().Be(0);
        Open(File.ReadAllBytes(adfs), ".adl").List().Single(each => each.Name == "GAME").Should().Be(
            new MediaFile("GAME", "GAME", "", 3, Locked: true, Address: 0xFFFF1900, ExecutionAddress: 0xFFFF8023, Sectors: 1));

        File.WriteAllBytes(adfs, Open(File.ReadAllBytes(adfs), ".adl").MakeDirectory("LONGERNAME"));
        string name = Path.Join(_folder, "LONGERNAME.txt");
        File.WriteAllText(name, "x");
        Run("put", adfs, name).Should().NotBe(0);
        Open(File.ReadAllBytes(adfs), ".adl").List("LONGERNAME").Should().BeEmpty();
        Run("put", adfs, name, "HIGH", "--address", "$FFFF1900").Should().Be(0);
        Open(File.ReadAllBytes(adfs), ".adl").List().Single(each => each.Name == "HIGH").Address.Should().Be(0xFFFF1900);
    }

    /// <summary>
    ///  Every ADFS disk of a folder reads whole, and takes and gives back a file without another change to it.
    /// </summary>
    [TestMethod]
    public void RealDisksRead()
    {
        string[] paths = Directory.Exists(Disks)
            ? [.. Directory.EnumerateFiles(Disks, "*.ad?", SearchOption.AllDirectories)]
            : [];

        if (paths.Length == 0)
        {
            Assert.Inconclusive("Set RETROCORE_ADFS_DISKS to a folder with .adl or .adf images.");
        }

        foreach (string path in paths)
        {
            byte[] image = File.ReadAllBytes(path);
            if (!AdfsVolume.IsVolume(image)) { continue; }
            string name = Path.GetFileName(path);
            string extension = Path.GetExtension(path);
            AdfsVolume volume = Open(image, extension);
            volume.Problems.Should().BeEmpty(name);
            Dictionary<string, byte[]> files = Files(volume);
            files.Should().NotBeEmpty(name);
            if (Free(volume) < 2 || volume.List().Count == 47) { continue; }
            byte[] changed = volume.Write("Retrocore", new byte[100]);
            AdfsVolume added = Open(changed, extension);
            Files(added).Where(file => file.Key != "Retrocore").Should().BeEquivalentTo(files, name);
            AdfsVolume removed = Open(added.Delete("Retrocore"), extension);
            removed.Space.Should().Be(volume.Space, name);
            removed.List().Should().Equal(volume.List(), name);
        }
    }

    private static int Free(AdfsVolume volume) => volume.Space.Should().BeOfType<VolumeSpace>().Subject.Free;

    // The files, each with a hash of its contents.
    private static Dictionary<string, byte[]> Files(AdfsVolume volume)
    {
        Dictionary<string, byte[]> files = [];
        Queue<string> directories = new([""]);
        while (directories.TryDequeue(out string? directory))
        {
            foreach (MediaFile file in volume.List(directory))
            {
                file.Problem.Should().BeNull(file.Path);
                if (file.IsDirectory) { directories.Enqueue(file.Path); }
                files[file.Path] = file.IsDirectory ? [] : SHA256.HashData(volume.Read(file.Path));
            }
        }

        return files;
    }

    private VolumeEditor Editor(string name, string kind)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, NewImage.Create(Kind(kind), Path.GetExtension(name)));
        return new(new ImageEdit(path, File.ReadAllBytes(path)), 1);
    }

    private static int Run(params string[] arguments)
    {
        StringWriter output = new();
        return MediaCommand.Run(arguments, output, output);
    }

    private static byte Checksum(ReadOnlySpan<byte> bytes)
    {
        int sum = 0;
        for (int index = bytes.Length - 1; index >= 0; index--) { sum = (sum & 0xFF) + (sum >> 8) + bytes[index]; }
        return (byte)sum;
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static AdfsVolume Blank() => Sequential(AdfsVolume.Format("", 640));

    private static AdfsVolume Sequential(byte[] sectors) => AdfsVolume.Read(sectors, isFloppy: true, changed => changed);

    private static AdfsVolume Open(byte[] image, string extension) =>
        (AdfsVolume)MediaRecognizer.Read(image, extension)[0].Volumes.Single();
}
