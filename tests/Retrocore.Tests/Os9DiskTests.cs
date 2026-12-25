// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files of the disks of OS-9 for the 6809. <see cref="CocoOs9Tests"/> has OS-9 itself use them.
/// </summary>
[TestClass]
public sealed class Os9DiskTests
{
    private const int Sector = Os9Disk.SectorSize;

    /// <summary>
    ///  Files are written until the disk is full, read back, deleted and recovered, and nothing is ever wrong with it.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="sectors">The disk's sectors.</param>
    /// <param name="free">Those that are free on an empty one, as the systems' own <c>FORMAT</c> has them.</param>
    [TestMethod]
    [DataRow("os9", ".dsk", 630, 620)]
    [DataRow("os9-180", ".vdk", 720, 710)]
    [DataRow("os9-360", ".dsk", 1440, 1430)]
    [DataRow("os9-360", ".dmk", 1440, 1430)]
    [DataRow("os9-720", ".vdk", 2880, 2869)]
    public void FilesFillTheDisk(string id, string extension, int sectors, int free)
    {
        Os9Files volume = Open(NewImage.Create(Kind(id), extension, "WORK"), extension);
        volume.Name.Should().Be("WORK");
        volume.Space.Should().Be(new VolumeSpace(free, sectors, Sector, "sectors"));
        byte[] large = Bytes(500 * Sector);
        volume = Open(volume.Write("Large.bin", large), extension);
        volume = Open(volume.Write("empty", []), extension);
        int left = free - 503;
        volume.Invoking(each => each.Write("rest", Bytes((left * Sector) + 1)))
            .Should().Throw<IOException>().WithMessage("*full*");

        byte[] rest = Bytes((left * Sector) - 100);
        volume = Open(volume.Write("rest", rest), extension);
        volume.Space?.Free.Should().Be(0);
        volume.List().Select(file => file.Name).Should().Equal("Large.bin", "empty", "rest");
        volume.Read("LARGE.BIN").Should().Equal(large);
        volume.Read("empty").Should().BeEmpty();
        volume.Read("rest").Should().Equal(rest);

        volume = Open(volume.Delete("rest"), extension);
        volume.Space?.Free.Should().Be(left + 1);
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        (deleted.Path, deleted.Name, deleted.Length).Should().Be(("?est", "Xest", rest.Length));
        volume = Open(volume.Recover(deleted, "rest"), extension);
        volume.Read("rest").Should().Equal(rest);
        volume.Deleted().Should().BeEmpty();
    }

    /// <summary>
    ///  Directories hold files and other directories, grow as they fill, and are deleted once they are empty.
    /// </summary>
    [TestMethod]
    public void DirectoriesGrow()
    {
        Os9Files volume = Blank("os9");
        volume = Reopen(volume.MakeDirectory("SUB"));
        volume = Reopen(volume.MakeDirectory("sub/Inner"));
        for (int number = 0; number < 70; number++)
        {
            volume = Reopen(volume.Write($"SUB/Inner/f{number}", [(byte)number]));
        }


        volume.List("sub/inner").Should().HaveCount(70);
        volume.List().Should().ContainSingle().Which.IsDirectory.Should().BeTrue();
        volume.Read("SUB/Inner/f69").Should().Equal(69);
        volume.Invoking(each => each.MakeDirectory("sub")).Should().Throw<IOException>();
        volume.Invoking(each => each.Write("sub", [1], overwrite: true)).Should().Throw<IOException>();
        volume.Invoking(each => each.Write("nowhere/a", [1])).Should().Throw<FileNotFoundException>();
        volume.Invoking(each => each.Write("SUB/Inner/f1/a", [1])).Should().Throw<FileNotFoundException>();
        volume.Invoking(each => each.Delete("SUB/Inner")).Should().Throw<IOException>().WithMessage("*has files*");

        // A deleted file's entry is the next one's.
        volume = Reopen(volume.Rename("SUB/Inner/f1", "Second"));
        volume.List("SUB/Inner")[1].Name.Should().Be("Second");
        volume = Reopen(volume.Delete("SUB/Inner/f0"));
        volume.Deleted().Should().ContainSingle().Which.Path.Should().Be("SUB/Inner/?0");
        volume = Reopen(volume.Write("SUB/Inner/new", [1]));
        volume.List("SUB/Inner")[0].Name.Should().Be("new");
        volume.Deleted().Should().BeEmpty();

        volume.Invoking(each => each.Rename("SUB/Inner/new", "SECOND")).Should().Throw<IOException>();
        foreach (MediaFile file in volume.List("SUB/Inner")) { volume = Reopen(volume.Delete(file.Path)); }
        volume = Reopen(volume.Delete("SUB/Inner"));
        volume = Reopen(volume.Delete("SUB"));
        volume.List().Should().BeEmpty();
        volume.Space?.Free.Should().Be(620);
    }

    /// <summary>
    ///  A file on a disk with no long run of free sectors is in pieces, of which a descriptor holds 48.
    /// </summary>
    [TestMethod]
    public void AFileCanBeInPieces()
    {
        Os9Files volume = Blank("os9");
        for (int number = 0; number < 120; number++) { volume = Reopen(volume.Write($"f{number}", [1])); }
        MediaFile[] files = [.. volume.List()];
        volume = Reopen(volume.Write("fill", Bytes(((volume.Space?.Free ?? 0) - 1) * Sector)));
        for (int number = 0; number < 120; number += 2) { volume = Reopen(volume.Delete($"f{number}")); }
        volume.Space?.Free.Should().Be(120);
        byte[] pieces = Bytes((95 * Sector) - 3);
        volume = Reopen(volume.Write("pieces", pieces));
        volume.Read("pieces").Should().Equal(pieces);
        volume.List().Single(file => file.Name == "pieces").Sectors.Should().Be(96);
        volume = Reopen(volume.Delete("pieces"));
        volume.Invoking(each => each.Write("more", Bytes(100 * Sector))).Should().Throw<IOException>().WithMessage("*pieces*");
        files.Should().HaveCount(120);
    }

    /// <summary>
    ///  A module gets the attributes that let it run, a locked file is not changed, and one that is replaced keeps what it has.
    /// </summary>
    [TestMethod]
    public void AttributesAndDates()
    {
        FixedClock clock = new(new(1987, 2, 3, 4, 5, 0, TimeSpan.Zero));
        Os9Files volume = Blank("os9", clock);
        volume = Reopen(volume.Write("date", [0x87, 0xCD, 0, 13]), clock);
        volume = Reopen(volume.Write("note", "Hi"u8), clock);
        MediaFile[] files = [.. volume.List()];
        files.Select(file => (file.Type, file.Length, file.Modified)).Should().Equal(
            ("module", 4, new DateTime(1987, 2, 3, 4, 5, 0)),
            ("data", 2, new DateTime(1987, 2, 3, 4, 5, 0)));

        volume.ReadSector(10)[..16].Should().Equal(0x2F, 0, 0, 87, 2, 3, 4, 5, 1, 0, 0, 0, 4, 87, 2, 3);
        volume.ReadSector(12)[0].Should().Be(0x0B);
        volume = Reopen(volume.SetLocked("note", locked: true), clock);
        volume.ReadSector(12)[0].Should().Be(0x09);
        volume.Invoking(each => each.Write("note", [1], overwrite: true)).Should().Throw<IOException>();
        volume.Invoking(each => each.Delete("note")).Should().Throw<IOException>().WithMessage("*locked*");
        volume = Reopen(volume.SetLocked("note", locked: false), clock);
        clock = new(new(1988, 1, 1, 0, 0, 0, TimeSpan.Zero));
        volume.Clock = clock;
        volume = Reopen(volume.Write("DATE", "x"u8, overwrite: true), clock);
        volume.List()[0].Name.Should().Be("date");
        volume.ReadSector(10)[..16].Should().Equal(0x2F, 0, 0, 88, 1, 1, 0, 0, 1, 0, 0, 0, 1, 87, 2, 3);
        volume.Invoking(each => each.Write("a", [1], new() { Address = 1 })).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("a", [1], new("module"))).Should().Throw<ArgumentException>().WithMessage("*data*");
        foreach (string name in (string[])["", "1a", "a-b", "a b", new('a', 30), ".a"])
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>();
        }

        volume.FitName("Read-Me first.text").Should().Be("Read_Me_first.text");
        volume.FitName("9.txt", 2).Should().Be("A92.txt");
    }

    /// <summary>
    ///  On a disk whose map has a bit for two sectors, a file's contents start in its descriptor's cluster, as OS-9 has them.
    /// </summary>
    [TestMethod]
    public void ClustersOfTwoSectors()
    {
        byte[] image = NewImage.Create(Kind("os9"), ".dsk");
        image[5] = 40;
        image[7] = 2;
        Span<byte> map = image.AsSpan(Sector, Sector);
        map.Clear();
        map[0] = 0xF8;
        map[39] = 0x1F;
        map[40..].Fill(0xFF);
        Os9Files volume = Reopen(image);
        volume.Space?.Free.Should().Be(620);
        volume = Reopen(volume.Write("errmsg", Bytes(3649)));
        volume = Reopen(volume.Write("startup", Bytes(192)));
        volume = Reopen(volume.MakeDirectory("sub"));
        volume = Reopen(volume.Write("sub/one", Bytes(257)));
        volume.ReadSector(10)[0x10..0x1A].Should().Equal(0, 0, 11, 0, 15, 0, 0, 0, 0, 0);
        volume.ReadSector(26)[0x10..0x1A].Should().Equal(0, 0, 27, 0, 1, 0, 0, 0, 0, 0);
        volume.Read("sub/one").Should().Equal(Bytes(257));
        volume.Map().Sectors.Count(use => use.Files.Contains("sub/one")).Should().Be(4);
        volume = Reopen(volume.Delete("errmsg"));
        volume.Space?.Free.Should().Be(620 - 2 - 10 - 4);
    }

    /// <summary>
    ///  The file that the disk starts from stays in one piece, and the first sector says where it is.
    /// </summary>
    [TestMethod]
    public void TheBootFileIsFollowed()
    {
        byte[] image = Blank("os9").Write("OS9Boot", Bytes(1000));
        image[0x17] = 11;
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(0x18), 1000);
        Os9Files volume = Reopen(image);
        volume = Reopen(volume.Write("next", [1]));
        volume = Reopen(volume.Write("OS9Boot", Bytes(5000), overwrite: true));
        volume.ReadSector(0)[0x15..0x1A].Should().Equal(0, 0, 18, 5000 >> 8, 5000 & 0xFF);
        volume.Read("OS9Boot").Should().Equal(Bytes(5000));
        volume.Invoking(each => each.Write("OS9Boot", Bytes(0x10000), overwrite: true)).Should().Throw<IOException>().WithMessage("*64K*");

        // While another entry has the file, the disk starts from it.
        image = volume.Write("other", [1]);
        int entries = 3 * Sector;
        int last = Enumerable.Range(2, 6).First(index => image[entries + (index * 32)] == (byte)'o');
        image.AsSpan(entries + (2 * 32) + 29, 3).CopyTo(image.AsSpan(entries + (last * 32) + 29));
        ((Os9Files)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0]).Delete("other")[0x15..0x1A]
            .Should().Equal(image[0x15..0x1A]);

        // That entry's own contents are not what it starts from.
        byte[] changed = ((Os9Files)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0]).Write("other", [7], overwrite: true);
        Os9Files other = (Os9Files)MediaRecognizer.Read(changed, ".dsk")[0].Volumes[0];
        other.ReadSector(0)[0x15..0x1A].Should().Equal(image[0x15..0x1A]);
        other.Read("OS9Boot").Should().Equal(Bytes(5000));

        volume = Reopen(volume.Delete("OS9Boot"));
        volume.ReadSector(0)[0x15..0x1A].Should().OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  A hard disk's sectors alone, with more tracks than a floppy has, read and change, and what is past the disk's end stays.
    /// </summary>
    [TestMethod]
    public void AHardDiskReads()
    {
        byte[] image = [.. Os9Disk.Create(tracks: 400, sides: 2, "HARD", new(1990, 1, 1, 0, 0, 0), id: 1), .. "end"u8];
        MediaReading reading = MediaRecognizer.Read(image, ".img").Should().ContainSingle().Subject;
        reading.Format.Should().Be("OS-9 sectors");
        Os9Files volume = reading.Volumes[0].Should().BeOfType<Os9Files>().Subject;
        byte[] large = Bytes(2_000_000);
        byte[] changed = volume.Write("large", large);
        changed[^3..].Should().Equal("end"u8.ToArray());
        volume = (Os9Files)MediaRecognizer.Read(changed, ".img")[0].Volumes[0];
        volume.Read("large").Should().Equal(large);
        VolumeCheck.Check(volume).Should().BeEmpty();
    }

    /// <summary>
    ///  Damage is said of the file that has it, and directories that lead back to themselves end.
    /// </summary>
    [TestMethod]
    public void DamageIsListed()
    {
        Os9Files volume = Blank("os9");
        volume = Reopen(volume.MakeDirectory("a"));
        volume = Reopen(volume.Write("b", [1, 2]));
        volume = Reopen(volume.Write("c", [3]));
        volume = Reopen(volume.Write("d", [4]));
        byte[] image = volume.Write("a/e", [5]);

        // The directory's own file is the directory, one's descriptor is past the disk, and another is longer than its sectors.
        const int Root = 3 * Sector;
        int inner = BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(Root + (2 * 32) + 30));
        image[((inner + 1) * Sector) + (2 * 32) + 31] = (byte)inner;
        image[Root + (3 * 32) + 29] = 0x7F;
        int third = BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(Root + (4 * 32) + 30));
        image[(third * Sector) + 0x0B] = 0x10;
        IRecoverableVolume damaged = (IRecoverableVolume)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0];
        damaged.List().Select(file => file.Problem is null).Should().Equal(true, false, false, true);
        damaged.List("a").Should().ContainSingle().Which.Problem.Should().Contain("another place");
        damaged.Read("d").Should().Equal(4);
        damaged.Invoking(each => each.Read("b")).Should().Throw<InvalidDataException>();
        VolumeCheck.Check(damaged).Should().NotBeEmpty();
        damaged.KnowsEveryFile(exactly: true).Should().BeFalse();

        damaged.Deleted().Should().BeEmpty();

        // Another file still goes on the disk, and a damaged one can be replaced or deleted, as the directory's second entry.
        Os9Files next = Volume(damaged.Write("f", [6]));
        Os9Files replaced = Volume(next.Write("b", [7], overwrite: true));
        replaced.Read("b").Should().Equal(7);
        MediaFile file = replaced.List().Single(file => file.Name == "b");
        (file.Locked, file.Problem).Should().Be((false, null));
        next = Volume(next.Delete("b"));
        next = Volume(next.Delete("a/e"));
        next.List("a").Should().BeEmpty();
        next = Volume(next.Delete("a"));
        next.Read("f").Should().Equal(6);

        static Os9Files Volume(byte[] image) => (Os9Files)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0];
    }

    /// <summary>
    ///  A directory that is not followed is not deleted, as its files would be lost.
    /// </summary>
    [TestMethod]
    public void ADeepDirectoryStays()
    {
        Os9Files volume = Blank("os9");
        string path = "d";
        volume = Reopen(volume.MakeDirectory(path));
        for (int depth = 2; depth <= Os9Disk.DeepestDirectory; depth++)
        {
            path += "/d";
            volume = Open(volume.MakeDirectory(path), ".dsk", isWhole: depth < Os9Disk.DeepestDirectory);
        }

        volume.Invoking(each => each.Delete(path)).Should().Throw<IOException>().WithMessage("*not listed*");
    }

    /// <summary>
    ///  A disk's boot track is the system's, with all of the clusters that it has some of.
    /// </summary>
    [TestMethod]
    public void TheBootTrackHasWholeClusters()
    {
        byte[] image = NewImage.Create(Kind("os9-180"), ".dsk");
        image[5] = 23;
        image[7] = 4;
        Span<byte> map = image.AsSpan(Sector, Sector);
        map.Fill(0xFF);
        map[..23].Clear();

        // The first 12 sectors are the system's and the directory's, and the boot track is sectors 612 to 629, in clusters 153 to 157.
        map[0] = 0xE0;
        map[19] = 0x7C;
        "OS"u8.CopyTo(image.AsSpan(612 * Sector));
        Os9Files volume = Reopen(image);
        volume.Space?.Free.Should().Be(720 - 12 - 20);
        volume.Map().Sectors.Skip(612).Take(20).Should().OnlyContain(use => use.Kind == SectorKind.System);
    }

    /// <summary>
    ///  A file with what the boot track starts with, where that track is, is a file like any other.
    /// </summary>
    [TestMethod]
    public void AFileIsNotTheBootTrack()
    {
        byte[] text = Bytes(619 * Sector);
        "OS-9"u8.CopyTo(text.AsSpan(((34 * 18) - 11) * Sector));
        Os9Files volume = Reopen(Blank("os9").Write("all", text));
        volume.ReadSector(34 * 18)[..4].Should().Equal("OS-9"u8.ToArray());
        volume = Reopen(volume.Delete("all"));
        volume.Space?.Free.Should().Be(620);
    }

    /// <summary>
    ///  A first sector whose numbers cannot be so is not OS-9's, and entries that are all for one long file end.
    /// </summary>
    [TestMethod]
    public void OddDisksEnd()
    {
        byte[] image = NewImage.Create(Kind("os9-360"), ".vdk");
        const int Header = 12;
        image[Header] = 0x80;
        image.AsSpan(Header + 4, 2).Fill(0xFF);
        image[Header + 7] = 32;
        image.AsSpan(Header + 0x11, 2).Fill(0xFF);
        MediaRecognizer.Read(image, ".vdk").SelectMany(reading => reading.Volumes).Should().NotContain(each => each is Os9Files);

        image = Blank("os9").Write("long", Bytes(300 * Sector));
        byte[] entry = image[((3 * Sector) + 64)..((3 * Sector) + 96)];
        for (int index = 3; index < 56; index++) { entry.CopyTo(image, (3 * Sector) + (index * 32)); }
        image[(2 * Sector) + 11] = 7;
        image[(2 * Sector) + 12] = 0;
        Os9Files tangled = (Os9Files)MediaRecognizer.Read(image, ".dsk")[0].Volumes[0];
        tangled.List().Count(file => file.Problem is null).Should().Be(8);
        tangled.Problems.Should().ContainSingle();
        tangled.Invoking(each => each.Delete("long")).Should().Throw<InvalidDataException>();

        // A directory in which every byte is what an empty sector has, so that every entry has one name.
        image = NewImage.Create(Kind("os9-720"), ".dsk");
        int root = image[10];
        image[(root * Sector) + 0x10 + 5 + 2] = 100;
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan((root * Sector) + 0x10 + 5 + 3), 2700);
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan((root * Sector) + 9), 2707 * Sector);
        image.AsSpan(100 * Sector).Fill(0xE5);
        IMediaVolume odd = MediaRecognizer.Read(image, ".dsk")[0].Volumes[0];
        odd.List().Should().HaveCount(2700 * 8).And.OnlyHaveUniqueItems(file => file.Path);
    }

    /// <summary>
    ///  A sector that did not read is not given to a file.
    /// </summary>
    [TestMethod]
    public void ABadSectorIsNotUsed()
    {
        FloppyDisk disk = DmkFormat.Read(NewImage.Create(Kind("os9"), ".dmk"));
        FloppySector bad = disk.Track(0, 0).First(sector => sector.Sector == 12);
        disk.Write(bad, bad.Data, bad.DataAddressMark, crcError: true);
        Os9Files volume = Open(DmkFormat.Write(disk), ".dmk");
        volume = Open(volume.Write("a", Bytes(3 * Sector)), ".dmk");
        volume.Map().Sectors[11].Files.Should().BeEmpty();
        volume.Read("a").Should().Equal(Bytes(3 * Sector));
    }

    /// <summary>
    ///  Text has a carriage return after each line, and a module's listing says where it starts.
    /// </summary>
    [TestMethod]
    public void TextAndCode()
    {
        byte[]? text = TextConversion.FromLocal("OS-9", "Read Me.txt", "one\ntwo\n"u8.ToArray())?.Contents;
        text.Should().Equal("one\rtwo\r"u8.ToArray());

        // A header, whose name is after it, and then RTS.
        byte[] module = [0x87, 0xCD, 0, 19, 0, 13, 0x11, 0x81, 0, 0, 14, 0, 0, 0xC1, 0x39, 0, 0, 0, 0];
        Os9Files volume = Reopen(Blank("os9").Write("a", module));
        MediaFile file = volume.List()[0];
        CodeListing.Knows("OS-9", file).Should().BeTrue();
        CodeListing.Of("OS-9", file, module).Text.Should().Contain("000E").And.Contain("RTS");
    }

    /// <summary>
    ///  Real disks of Level One and Two and the Dragon's list, and only what is marked for no file is found by a check.
    /// </summary>
    /// <param name="name">The disk's image, in the external test data.</param>
    /// <param name="files">The files in its root directory.</param>
    /// <param name="lost">How many sectors no file has.</param>
    [TestMethod]
    [DataRow("coco-os9/OS9LVL2A.DSK", "OS9Boot CMDS SYS startup window.t38s window.t80s window.glr4", 0)]
    [DataRow("coco-os9/227DA_01.OS9", "OS9Boot CMDS SYS MODULES BuildMV boot96k startup window7", 0)]
    [DataRow("dragon-os9/OS-9 Level 1 v1.2 (1983)(Dragon Data Ltd)[OS-9][!].VDK", "", 0)]
    public void RealDisksRead(string name, string files, int lost)
    {
        string path = Path.Join(ExternalTestData.Root, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"The OS-9 disk ({path}) is missing."); }
        MediaReading reading = MediaRecognizer.Read(File.ReadAllBytes(path), Path.GetExtension(path)).Should().ContainSingle().Subject;
        Os9Files volume = reading.Volumes.Should().ContainSingle().Subject.Should().BeOfType<Os9Files>().Subject;
        VolumeCheck.Check(volume).Should().HaveCount(lost);
        if (files.Length != 0) { string.Join(' ', volume.List().Select(file => file.Name)).Should().Be(files); }
        volume.List("CMDS").Should().OnlyContain(file => file.Type == "module");
    }

    private static byte[] Bytes(int count) =>
        [.. Enumerable.Range(0, count).Select(value => (byte)((value * 7) + (value >> 8)))];

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static Os9Files Blank(string id, TimeProvider? clock = null) => Reopen(NewImage.Create(Kind(id), ".dsk"), clock);

    private static Os9Files Reopen(byte[] image, TimeProvider? clock = null) => Open(image, ".dsk", clock);

    // Reads a disk that has nothing wrong with it, unless it is said to.
    private static Os9Files Open(byte[] image, string extension, TimeProvider? clock = null, bool isWhole = true)
    {
        Os9Files volume = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject
            .Volumes.Should().ContainSingle().Subject
            .Should().BeOfType<Os9Files>().Subject;

        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        if (clock is not null) { volume.Clock = clock; }
        return volume;
    }
}
