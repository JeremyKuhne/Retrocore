// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Ti99;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Changes to the files of the TI-99/4A's disks.
/// </summary>
[TestClass]
public sealed class Ti99ChangeTests
{
    private const string Ti99 = "TI-99/4A disk";
    private const int Sector = 256;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-ti99-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A file is written, replaced, renamed, locked and deleted, and the index stays in the order of the names.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="sectors">The sectors that it has.</param>
    [TestMethod]
    [DataRow("ti99", 360)]
    [DataRow("ti99-double", 720)]
    public void FilesChange(string kind, int sectors)
    {
        byte[] image = NewImage.Create(NewImage.Kinds.First(each => each.Id == kind), ".dsk", "WORK");
        image.Should().HaveCount(sectors * Sector);
        Ti99Files volume = Open(image);
        volume.Name.Should().Be("WORK");
        volume.List().Should().BeEmpty();
        volume.Space.Should().Be(new VolumeSpace(sectors - 2, sectors, Sector, "sectors"));
        byte[] program = [0x00, 0x00, 0x02, 0x58, 0xA0, 0x00, .. Enumerable.Range(0, 600).Select(value => (byte)value)];
        volume = Open(volume.Write("GAME", program));
        byte[] records = Ti99Records.Write(Ti99FileType.Text(80), [.. Enumerable.Range(0, 4).Select(_ => new byte[80])]);
        volume = Open(volume.Write("NOTES", records, new("DIS/VAR 80")));
        volume = Open(volume.Write("DATA/1", new byte[Sector + 100], new("if50", Locked: true)));
        volume.List().Should().Equal(
            new MediaFile("DATA/1", "DATA/1", "INT/FIX 50", Sector + 100, Locked: true, Sectors: 3),
            new MediaFile("GAME", "GAME", "PROGRAM", 606, Address: 0xA000, Sectors: 4),
            new MediaFile("NOTES", "NOTES", "DIS/VAR 80", Sector + 81, Sectors: 3));

        volume.Space?.Free.Should().Be(sectors - 12);
        volume.Read("game").Should().Equal(program);
        volume.Read("NOTES").Should().Equal(records);
        volume.Map().Sectors[2].Files.Should().Equal("GAME");
        volume.Map().Sectors[34].Files.Should().Equal("GAME");
        volume.Map().Sectors[38].Files.Should().Equal("NOTES");

        // As the document's fields have them.
        byte[] index = volume.ReadSector(1);
        index[..8].Should().Equal(0, 4, 0, 2, 0, 3, 0, 0);
        byte[] record = volume.ReadSector(4);
        record[..20].Should().Equal([.. "DATA/1    "u8, 0, 0, 0x0A, 5, 0, 2, 0, 50, 7, 0]);
        record[28..34].Should().Equal(39, 0x10, 0, 0, 0, 0);
        record = volume.ReadSector(3);
        record[12..20].Should().Equal(0x80, 3, 0, 2, 81, 80, 2, 0);

        // One replaced keeps its name, type and place.
        volume.Invoking(each => each.Write("game", [1])).Should().Throw<IOException>();
        volume = Open(volume.Write("game", [1, 2], overwrite: true));
        volume.List()[1].Should().Be(new MediaFile("GAME", "GAME", "PROGRAM", 2, Sectors: 2));
        volume.Map().Sectors[35].Kind.Should().Be(SectorKind.Free);
        volume = Open(volume.Write("game", program, overwrite: true));
        volume.Read("GAME").Should().Equal(program);
        volume.Map().Sectors[2].Files.Should().Equal("GAME");

        volume.Invoking(each => each.Delete("data/1")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("data/1", "MINE")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("game", "NOTES")).Should().Throw<IOException>().WithMessage("*already has*");
        volume = Open(volume.SetLocked("DATA/1", locked: false));
        volume = Open(volume.Rename("DATA/1", "ZDATA"));
        volume.List().Select(file => file.Path).Should().Equal("GAME", "NOTES", "ZDATA");
        foreach (string path in volume.List().Select(file => file.Path))
        {
            volume = Open(volume.Delete(path));
        }

        volume.Space?.Free.Should().Be(sectors - 2);
    }

    /// <summary>
    ///  A name goes to one that the TI takes, and what a disk does not keep is refused.
    /// </summary>
    [TestMethod]
    public void NamesAndWhatIsRefused()
    {
        Ti99Files volume = Blank();
        volume.FitName("Read-Me").Should().Be("Read-Me");
        volume.FitName("readme.txt").Should().Be("README/TXT");
        volume.FitName("a long name.text").Should().Be("A_LON/TEXT");
        volume.FitName("a long name.text", 12).Should().Be("A_L12/TEXT");
        foreach (string name in new[] { "", "ELEVENCHARS", "A B", "A.B" })
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(name);
        }

        foreach (string type in new[] { "TXT", "DIS/VAR", "DIS/VAR 0", "DIS/VAR 255", "INT/FIX 256", "DV-1", " " })
        {
            volume.Invoking(each => each.Write("A", [], new(type))).Should().Throw<ArgumentException>(type);
        }

        volume.Invoking(each => each.Write("A", [1], new(Address: 0xA000))).Should().Throw<ArgumentException>().WithMessage("*in its contents*");
        (string, byte[])[] wrong =
        [
            ("DIS/VAR 80", "plain text"u8.ToArray()),
            ("DIS/VAR 80", new byte[Sector]),
            ("DIS/VAR 2", [3, 1, 2, 3]),
            ("DIS/FIX 80", new byte[81])
        ];

        foreach ((string type, byte[] contents) in wrong)
        {
            volume.Invoking(each => each.Write("A", contents, new(type))).Should().Throw<ArgumentException>().WithMessage($"*not records of {type}*");
        }

        volume = Open(volume.Write("EMPTY", []));
        volume.Read("EMPTY").Should().BeEmpty();
        volume.Invoking(each => each.Write("MANY", new byte[65536], new("DIS/FIX 1"))).Should().Throw<IOException>().WithMessage("*65,536 records*");
        volume.List()[0].Sectors.Should().Be(1);
        volume = Open(volume.Write("FULL", new byte[Sector]));
        volume.List()[1].Should().Be(new MediaFile("FULL", "FULL", "PROGRAM", Sector, Sectors: 2));
        Action system = () => NewImage.Create(Kind, ".dsk", system: volume);
        system.Should().Throw<ArgumentException>().WithMessage("*controller card's ROM*");
    }

    /// <summary>
    ///  Records of each kind go to sectors and come back, none in two of them.
    /// </summary>
    [TestMethod]
    public void RecordsStayInTheirSectors()
    {
        Ti99FileType variable = Ti99FileType.Text(Ti99FileType.LongestVariable);
        byte[][] records = [new byte[254], [], new byte[100], new byte[152], new byte[1]];
        byte[] contents = Ti99Records.Write(variable, records);

        // The longest has a sector to itself, with its length and the end; the next three leave no room for another.
        contents[255].Should().Be(0xFF);
        contents.Should().HaveCount((2 * Sector) + 2);
        contents[Sector + 255].Should().Be(0xFF);
        Ti99Records.Read(variable, contents)?.Select(record => record.Length).Should().Equal(254, 0, 100, 152, 1);

        Ti99FileType padded = Ti99FileType.Parse("DF80");
        contents = Ti99Records.Write(padded, ["A"u8.ToArray(), "B"u8.ToArray(), "C"u8.ToArray(), "D"u8.ToArray()]);
        contents.Should().HaveCount(Sector + 80);
        Ti99Records.Read(padded, contents)?.Select(record => (char)record.Span[0]).Should().Equal('A', 'B', 'C', 'D');
        Ti99Records.Read(padded, contents)?[3].Span[79].Should().Be((byte)' ');

        // A last sector that a program left with no records in it.
        Ti99Files volume = Open(Blank().Write("A", [1, 65], new("DIS/VAR 80")));
        byte[] whole = [1, 65, 0xFF, .. new byte[Sector - 3]];
        Open(volume.Write("A", whole, overwrite: true)).Read("A").Should().Equal(1, 65);
    }

    /// <summary>
    ///  Files fill a disk, the last in pieces, and then no more fit.
    /// </summary>
    [TestMethod]
    public void AFullDiskRefuses()
    {
        Ti99Files volume = Blank();
        for (int file = 0; file < 32; file++)
        {
            volume = Open(volume.Write($"F{file:D2}", new byte[10 * Sector]));
        }

        // Every other one's room, and the 6 sectors at the end.
        for (int file = 0; file < 32; file += 2) { volume = Open(volume.Delete($"F{file:D2}")); }
        volume.Space?.Free.Should().Be(182);
        byte[] large = [.. Enumerable.Range(0, 165 * Sector).Select(value => (byte)(value / 7))];
        volume = Open(volume.Write("LARGE", large));
        volume.Read("LARGE").Should().Equal(large);
        volume.List()[^1].Sectors.Should().Be(166);

        // The rest is where descriptor records go.
        volume.Space?.Free.Should().Be(16);
        volume.Invoking(each => each.Write("MORE", new byte[16 * Sector])).Should().Throw<IOException>().WithMessage("*17 sectors*16 are free*");
        volume = Open(volume.Write("MORE", new byte[15 * Sector]));
        volume.Space?.Free.Should().Be(0);
        volume.Invoking(each => each.Write("NONE", [])).Should().Throw<IOException>().WithMessage("*full*");

        // The index has room for 127.
        volume = Blank();
        for (int file = 0; file < 127; file++) { volume = Open(volume.Write($"F{file}", [])); }
        volume.Invoking(each => each.Write("MORE", [])).Should().Throw<IOException>().WithMessage("*127 files*");

        // A file has up to 76 pieces.
        volume = Blank();
        for (int file = 0; file < 80; file++)
        {
            volume = Open(volume.Write($"F{file:D3}", new byte[Sector]));
        }

        volume = Open(volume.Write("REST", new byte[((volume.Space?.Free ?? 0) - 1) * Sector]));
        for (int file = 0; file < 80; file += 2) { volume = Open(volume.Delete($"F{file:D3}")); }
        volume = Open(volume.Write("PIECES", new byte[60 * Sector]));
        volume.List().Should().Contain(new MediaFile("PIECES", "PIECES", "PROGRAM", 60 * Sector, Sectors: 61));
    }

    /// <summary>
    ///  A deleted file comes back while its sectors are its own.
    /// </summary>
    [TestMethod]
    public void DeletedFilesComeBack()
    {
        Ti99Files volume = Blank();
        volume = Open(volume.Write("ONE", new byte[1000]));
        volume = Open(volume.Write("TWO", [1, 65, 1, 66], new("DIS/VAR 80")));
        volume = Open(volume.Delete("TWO"));
        volume = Open(volume.Delete("ONE"));
        volume.Deleted().Should().Equal(
            new DeletedFile("ONE", "ONE", "PROGRAM", 1000, 5, 2),
            new DeletedFile("TWO", "TWO", "DIS/VAR 80", 4, 2, 3));

        Ti99Files back = Open(volume.Recover(volume.Deleted()[1]));
        back.List().Select(file => file.Path).Should().Equal("TWO");
        back.Read("TWO").Should().Equal(1, 65, 1, 66);
        Open(back.Recover(back.Deleted()[0], "ZERO")).List().Select(file => file.Path).Should().Equal("TWO", "ZERO");
        back.Invoking(each => each.Recover(back.Deleted()[0], "A B")).Should().Throw<ArgumentException>();

        // Another file's contents over some of it.
        volume = Open(volume.Write("NEW", new byte[Sector]));
        volume.Deleted().Select(file => file.Name).Should().Equal("TWO");
    }

    /// <summary>
    ///  Damage is said, and the files that share sectors are not written over.
    /// </summary>
    [TestMethod]
    public void DamageIsFound()
    {
        Ti99Files volume = Blank();
        volume = Open(volume.Write("ONE", new byte[3 * Sector]));
        volume = Open(volume.Write("TWO", new byte[2 * Sector]));

        // TWO from ONE's last sector.
        byte[] record = volume.ReadSector(3);
        record[28].Should().Be(37);
        record[28] = 36;
        volume = Open(volume.WriteSector(3, record), isWhole: false);
        VolumeCheck.Check(volume).Select(fault => fault.Text).Should().Contain(text => text.Contains("ONE and TWO both have sector 36"));
        Ti99Files apart = Open(volume.Write("TWO", new byte[2 * Sector], overwrite: true), isWhole: false);
        apart.Map().Sectors[36].Files.Should().Equal("ONE");
        apart.Read("ONE").Should().Equal(new byte[3 * Sector]);
        apart = Open(volume.Delete("TWO"), isWhole: false);
        apart.Map().Sectors[36].Kind.Should().Be(SectorKind.Used);

        // Sectors that the map says are free are still the file's, and the map is put right.
        volume = Open(Blank().Write("ONE", new byte[3 * Sector]));
        byte[] map = volume.ReadSector(0);
        map[56 + 4] = 0;
        volume = Open(volume.WriteSector(0, map), isWhole: false);
        Ti99Files more = Open(volume.Write("TWO", [1]), isWhole: false);
        more.Map().Sectors[37].Files.Should().Equal("TWO");
        VolumeRepair repair = VolumeCheck.Check(volume).Should().ContainSingle().Which.Repair ?? throw new AssertFailedException("No repair.");
        Open(repair.Apply(volume)).Space?.Free.Should().Be(354);

        // A cluster past the disk's end, and an entry of the index too.
        record = volume.ReadSector(2);
        record[29] |= 0x0F;
        Ti99Files lost = Open(volume.WriteSector(2, record), isWhole: false);
        lost.List()[0].Problem.Should().Contain("descriptor record is damaged");
        lost.Invoking(each => each.Read("ONE")).Should().Throw<InvalidDataException>();
        lost.KnowsEveryFile(exactly: false).Should().BeFalse();
        byte[] index = volume.ReadSector(1);
        index[2] = 9;
        lost = Open(volume.WriteSector(1, index), isWhole: false);
        lost.Problems.Should().ContainSingle();
        lost.Invoking(each => each.Write("TWO", [1])).Should().Throw<InvalidDataException>();

        // A program of no sectors that ends inside its last one, and a file with a sector twice.
        volume = Open(Blank().Write("ONE", new byte[2 * Sector]));
        record = volume.ReadSector(2);
        record[15] = 0;
        record[16] = 10;
        Open(volume.WriteSector(2, record), isWhole: false).Read("ONE").Should().BeEmpty();
        byte[] copy = volume.Export("ONE").Contents;
        (copy[9], copy[12]) = (0, 10);
        TiFilesFile.Read(copy).Contents.Should().BeEmpty();
        record = volume.ReadSector(2);
        new byte[] { 34, 0, 0, 34, 0x10, 0 }.CopyTo(record, 28);
        lost = Open(volume.WriteSector(2, record), isWhole: false);
        lost.List()[0].Problem.Should().Contain("a sector twice");

        // Records of a length that no file has are bytes, and are not edited as text.
        volume = Open(Blank().Write("ONE", Encoding.ASCII.GetBytes(new string('A', Sector)), new("DIS/FIX 64")));
        record = volume.ReadSector(2);
        record[17] = 0;
        lost = Open(volume.WriteSector(2, record), isWhole: false);
        Action edit = () => FileText.Open(Ti99, lost.List()[0], lost.Read("ONE"));
        edit.Should().Throw<NotSupportedException>();

        // Without its mark it is no TI's disk.
        map[13] = 0;
        MediaRecognizer.Read(volume.WriteSector(0, map), ".dsk").SelectMany(reading => reading.Volumes).Should().NotContain(each => each.FileSystem == Ti99);
    }

    /// <summary>
    ///  An image that ends before its disk does reads, and what it lacks is not written.
    /// </summary>
    [TestMethod]
    public void AShortImageReads()
    {
        byte[] image = Blank().Write("ONE", new byte[320 * Sector]);
        Ti99Files volume = Open(image[..(324 * Sector)], isWhole: false);
        volume.List()[0].Problem.Should().Contain("past the end of the image");
        volume.Write("ONE", new byte[300 * Sector], overwrite: true).Should().HaveCount(324 * Sector);
        volume = Open(Blank().Write("ONE", [1]));
        volume = Open(volume.Write("TWO", [2])[..(324 * Sector)]);
        volume.Space.Should().Be(new VolumeSpace(318, 360, Sector, "sectors"));
        volume.Invoking(each => each.Write("BIG", new byte[319 * Sector])).Should().Throw<IOException>();
        volume.Write("BIG", new byte[300 * Sector]).Should().HaveCount(324 * Sector);
    }

    /// <summary>
    ///  A disk in a format that has each sector by itself reads and changes too.
    /// </summary>
    [TestMethod]
    public void OtherFormatsRead()
    {
        byte[] image = Open(NewImage.Create(NewImage.Kinds.First(each => each.Id == "ti99-double"), ".dsk")).Write("ONE", new byte[500 * Sector]);
        byte[] track = DmkFormat.Encode(Ti99DiskFormat.Read(image)).Bytes;
        Ti99Files volume = MediaRecognizer.Read(track, ".dmk").SelectMany(reading => reading.Volumes).Should().ContainSingle().Which.Should().BeOfType<Ti99Files>().Subject;
        byte[] changed = volume.Write("TWO", Enumerable.Repeat((byte)7, 100 * Sector).ToArray());
        IMediaVolume again = MediaRecognizer.Read(changed, ".dmk")[0].Volumes[0];
        again.List().Select(file => file.Path).Should().Equal("ONE", "TWO");
        again.Read("TWO").Should().HaveCount(100 * Sector).And.OnlyContain(value => value == 7);
        MediaRecognizer.Read(changed, ".dmk")[0].Format.Should().Be("DMK");

        // Without the index, its files are not known.
        FloppyDisk disk = Ti99DiskFormat.Read(image);
        FloppySector index = disk.Track(0, 0).First(sector => sector.Sector == 1);
        disk.Write(index, new byte[Sector], index.DataAddressMark, crcError: true);
        volume = MediaRecognizer.Read(DmkFormat.Encode(disk).Bytes, ".dmk")[0].Volumes[0].Should().BeOfType<Ti99Files>().Subject;
        volume.Problems.Should().ContainSingle().Which.Should().Contain("files can be missing");
        VolumeCheck.Check(volume).Where(fault => fault.Repair is not null).Should().BeEmpty();

        // One that says 18 sectors on a track, and has 9, has them in an order that is not known.
        disk = Ti99DiskFormat.Read(image);
        byte[] first = image[..Sector];
        first[12] = 18;
        FloppySector zero = disk.Track(0, 0).First(sector => sector.Sector == 0);
        disk.Write(zero, first, zero.DataAddressMark);
        MediaRecognizer.Read(DmkFormat.Encode(disk).Bytes, ".dmk").SelectMany(reading => reading.Volumes).Should().NotContain(each => each.FileSystem == Ti99);
    }

    /// <summary>
    ///  A double-density disk of the later controllers reads and changes.
    /// </summary>
    /// <param name="sectorsPerTrack">The sectors on each track.</param>
    /// <param name="tracks">The tracks on each side.</param>
    /// <param name="sides">The sides.</param>
    [TestMethod]
    [DataRow(18, 40, 2)]
    [DataRow(16, 40, 2)]
    [DataRow(18, 80, 1)]
    public void DoubleDensityDisksChange(int sectorsPerTrack, int tracks, int sides)
    {
        int count = sides * tracks * sectorsPerTrack;
        byte[] image = new byte[count * Sector];
        NewImage.Create(NewImage.Kinds.First(each => each.Id == "ti99-double"), ".dsk").AsSpan(0, Sector).CopyTo(image);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(10), (ushort)count);
        image[12] = (byte)sectorsPerTrack;
        image[17] = (byte)tracks;
        image[18] = (byte)sides;
        image[19] = 2;

        // Free, but for the first two sectors.
        image.AsSpan(56, count / 8).Clear();
        image[56] = 3;
        byte[] track = DmkFormat.Encode(Ti99DiskFormat.Read(image)).Bytes;
        Ti99Files volume = Read(track).Should().BeOfType<Ti99Files>().Subject;
        byte[] contents = [.. Enumerable.Range(0, (count - 40) / 2 * Sector).Select(value => (byte)(value / 251))];
        volume = Read(volume.Write("ONE", contents)).Should().BeOfType<Ti99Files>().Subject;
        byte[] both = volume.Write("TWO", contents);
        IMediaVolume again = Read(both);
        again.List().Select(file => file.Path).Should().Equal("ONE", "TWO");
        again.Read("ONE").Should().Equal(contents);
        again.Read("TWO").Should().Equal(contents);

        // Without the count of a track's sectors, where they go is not known.
        image[12] = 0;
        MediaRecognizer.Read(DmkFormat.Encode(Ti99DiskFormat.Read(image)).Bytes, ".dmk")
            .SelectMany(reading => reading.Volumes)
            .Should().NotContain(each => each.FileSystem == Ti99);

        static IMediaVolume Read(byte[] bytes) => MediaRecognizer.Read(bytes, ".dmk").SelectMany(reading => reading.Volumes).Should().ContainSingle().Which;
    }

    /// <summary>
    ///  A copy is a TIFILES file, which goes back with its name, type and lock.
    /// </summary>
    [TestMethod]
    public void CopiesComeBackWhole()
    {
        Ti99Files volume = Blank();
        volume = Open(volume.Write("READ/ME", [1, 65, 2, 66, 67], new("DIS/VAR 80")));
        volume = Open(volume.Write("PROG", [.. Enumerable.Range(0, 300).Select(value => (byte)value)], new(Locked: true)));
        volume = Open(volume.Write("DATA*", new byte[Sector + 128], new("INT/FIX 128")));
        HostFile copy = volume.Export("READ/ME");
        copy.Name.Should().Be("READ.ME.tfi");
        copy.Contents.Should().HaveCount(128 + Sector);
        copy.Contents[..26].Should().Equal([7, .. "TIFILES"u8, 0, 1, 0x80, 3, 5, 80, 1, 0, .. "READ/ME   "u8]);
        copy.Contents[128..134].Should().Equal(1, 65, 2, 66, 67, 0xFF);

        List<string> copies = [];
        foreach (MediaFile file in volume.List())
        {
            copy = volume.Export(file.Path);
            string path = Path.Join(_folder, copy.Name);
            File.WriteAllBytes(path, copy.Contents);
            copies.Add(path);
        }

        VolumeEditor editor = Editor("into.dsk");
        VolumeImport import = new(editor, _ => NameTaken.Refuse);
        import.Files(copies, "");
        import.Problems.Should().BeEmpty();
        editor.Volume.List().Should().Equal(volume.List());
        editor = Editor("other.dsk");
        new VolumeImport(editor, _ => NameTaken.Refuse).Files(volume, volume.List(), "");
        editor.Volume.List().Should().Equal(volume.List());
        editor.Volume.Read("PROG").Should().Equal(volume.Read("PROG"));

        // One renamed here has its new name, and a file that is no copy says no type.
        TiFilesFile.FromLocal("OTHER.tfi", copy.Contents).Name.Should().Be("OTHER");
        TiFilesFile.FromLocal("OTHER", copy.Contents).Name.Should().Be("READ/ME");
        TiFilesFile.FromLocal("OTHER", [1, 2]).Should().BeEquivalentTo(new TiFilesFile("OTHER", Type: null, IsLocked: false, [1, 2]));
        Action cut = () => TiFilesFile.Read(copy.Contents[..129]);
        cut.Should().Throw<InvalidDataException>();

        string disk = Path.Join(_folder, "disk.dsk");
        string plain = Path.Join(_folder, "code.bin");
        File.WriteAllBytes(disk, Blank().WriteSector(359, new byte[Sector]));
        File.WriteAllBytes(plain, [1, 2, 3]);
        using StringWriter output = new();
        MediaCommand.Run(["put", disk, copies[^1]], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, plain], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, plain, "FIX", "--type", "DIS/FIX 1"], output, output).Should().Be(0, output.ToString());

        // A name is not shortened, as the file would be another's.
        string wide = Path.Join(_folder, "CHAPTER-ONE1.bin");
        File.WriteAllBytes(wide, [1]);
        MediaCommand.Run(["put", disk, wide, "--overwrite"], output, output).Should().NotBe(0);

        // It keeps its type when it is replaced.
        MediaCommand.Run(["put", disk, plain, "FIX", "--overwrite"], output, output).Should().Be(0, output.ToString());
        Open(File.ReadAllBytes(disk)).List().Should().Equal(
            new MediaFile("CODE/BIN", "CODE/BIN", "PROGRAM", 3, Sectors: 2),
            new MediaFile("FIX", "FIX", "DIS/FIX 1", 3, Sectors: 2),
            new MediaFile("READ/ME", "READ/ME", "DIS/VAR 80", 5, Sectors: 2));
    }

    /// <summary>
    ///  Text goes to records and back, and BASIC programs to the console's form.
    /// </summary>
    [TestMethod]
    public void TextAndProgramsConvert()
    {
        ConvertedFile text = TextConversion.FromLocal(Ti99, "notes.txt", "One\n\nTwo \u00A3\n"u8.ToArray()) ?? throw new AssertFailedException("No text.");
        (text.Name, text.Type).Should().Be(("notes", "DIS/VAR 80"));
        text.Contents.Should().Equal([3, .. "One"u8, 0, 5, .. "Two ?"u8]);
        text.Problem.Should().Contain("line 3");
        string wide = new('x', 100);
        TextConversion.FromLocal(Ti99, "wide.txt", Encoding.UTF8.GetBytes(wide))?.Type.Should().Be("DIS/VAR 254");
        Action longer = () => TextConversion.FromLocal(Ti99, "wide.txt", Encoding.UTF8.GetBytes(wide + wide + wide));
        longer.Should().Throw<InvalidDataException>().WithMessage("*254*");

        Ti99Files volume = Open(Blank().Write("NOTES", text.Contents, new(text.Type)));
        MediaFile file = volume.List()[0];
        FilePreview.Of(Ti99, file, volume.Read("NOTES")).Text.Should().Be("One\n\nTwo ?\n");
        HostFile copy = TextConversion.Readable(volume, file);
        copy.Name.Should().Be("NOTES.txt");
        copy.Contents.Should().Equal("One\n\nTwo ?\n"u8.ToArray());
        TextConversion.Between(Ti99, file, volume.Read("NOTES"), "DOS 3.3", "READ/ME")?.Name.Should().Be("READ.ME");
        FileText edited = FileText.Open(Ti99, file, volume.Read("NOTES"));
        edited.Text.Should().Be("One\n\nTwo ?\n");
        edited.ToContents("A\\x0D\nB", out _).Should().Equal(2, 65, 13, 1, 66);
        edited.ToContents($"A\n{wide}\n", out IReadOnlyList<BasicDiagnostic> problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Line.Should().Be(1);

        // Records of fixed length are filled with spaces, which the text leaves out.
        byte[] source = Ti99Records.Write(Ti99FileType.Parse("DIS/FIX 80"), ["LABEL"u8.ToArray(), [], " END"u8.ToArray()]);
        volume = Open(volume.Write("SOURCE", source, new("DIS/FIX 80")));
        edited = FileText.Open(Ti99, volume.List()[1], source);
        edited.Text.Should().Be("LABEL\n\n END\n");
        edited.ToContents("LABEL\n\n END\n\n", out _).Should().HaveCount(Sector + 80);

        // TI-Writer's last record has its margins and tabs, which are no part of what tells text.
        byte[] writer = Ti99Records.Write(Ti99FileType.Parse("DIS/VAR 80"), ["Short.\r"u8.ToArray(), [0x80, 0x86, 0x80, 0xD0, 0x86, 0x8B, 0xD5]]);
        volume = Open(volume.Write("WRITER", writer, new("DIS/VAR 80")));
        file = volume.List().First(each => each.Path == "WRITER");
        FilePreview.Of(Ti99, file, writer).Kind.Should().Be(FilePreviewKind.Text);
        edited = FileText.Open(Ti99, file, writer);
        edited.ToContents(edited.Text, out _).Should().Equal(writer);

        // A record for the computer is no text.
        volume = Open(volume.Write("INTERNAL", [3, 65, 66, 67], new("INT/VAR 80")));
        FilePreview.Of(Ti99, volume.List()[0], volume.Read("INTERNAL")).Kind.Should().Be(FilePreviewKind.Bytes);

        ConvertedFile program = TextConversion.FromLocal(Ti99, "sums.bas", "10 PRINT 2+2\n20 GOTO 10\n"u8.ToArray()) ?? throw new AssertFailedException("No program.");
        (program.Name, program.Type, program.Problem).Should().Be(("sums", "PROGRAM", null));
        volume = Open(volume.Write("SUMS", program.Contents, new(program.Type)));
        file = volume.List().First(each => each.Path == "SUMS");
        FilePreview.Of(Ti99, file, volume.Read("SUMS")).Text.Should().Be("10 PRINT 2+2\n20 GOTO 10\n");
        edited = FileText.Open(Ti99, file, program.Contents);
        byte[] changed = edited.ToContents("10 PRINT 2+3\n20 GOTO 10\n", out _) ?? throw new AssertFailedException("No program.");
        changed[6..8].Should().Equal(program.Contents[6..8]);
        changed.Should().HaveCount(program.Contents.Length);

        volume = Open(volume.Write("CODE", [0, 0, 0, 4, 0xA0, 0, 0x04, 0x60, 0x00, 0x70]));
        string listing = CodeListing.Of(Ti99, volume.List()[0], volume.Read("CODE")).Text;
        listing.Should().Contain("A000").And.ContainEquivalentOf("b ");
    }

    /// <summary>
    ///  Extended BASIC's programs read and change in each form that it saves, and a listing goes to its form when only it
    ///  has what the listing says.
    /// </summary>
    [TestMethod]
    public void ExtendedBasicProgramsConvert()
    {
        const string Listing = "100 FOR I=1 TO 3 :: PRINT I :: NEXT I ! COUNT\n110 IF I THEN PRINT \"DONE\"\n";
        ConvertedFile program = Local(Listing);
        program.Type.Should().Be("PROGRAM");
        (string Path, string Type, byte[] Contents)[] files =
        [
            ("SHORT", "PROGRAM", program.Contents),
            ("LONG", "INT/VAR 254", Local(Long()).Contents),
            ("LINES", "DIS/VAR 163", Ti99Programs.Write("DIS/VAR 163", BasicProgram.FromImage(BasicDialect.TiExtendedBasic, program.Contents), 0))
        ];

        Local(Long()).Type.Should().Be("INT/VAR 254");
        files[1].Contents[..3].Should().Equal(10, 0xAB, 0xCD);
        files[1].Contents[9..11].Should().Equal(0xFF, 0xE7);
        files[2].Contents[^3..].Should().Equal(2, 0xFF, 0xFF);
        foreach ((string path, string type, byte[] saved) in files)
        {
            Ti99Files volume = Open(Blank().Write(path, saved, new(type)));
            MediaFile file = volume.List()[0];
            byte[] contents = volume.Read(path);
            FilePreview preview = FilePreview.Of(Ti99, file, contents);
            (preview.Kind, preview.Dialect).Should().Be((FilePreviewKind.Listing, "TI Extended BASIC"), path);
            string listing = path == "LONG" ? Long() : Listing;
            preview.Text.Should().Be(listing);
            FileText edited = FileText.Open(Ti99, file, contents);
            edited.Warning.Should().BeNull();
            byte[] changed = edited.ToContents($"{listing}32000 END\n", out _) ?? throw new AssertFailedException(path);
            FilePreview.Of(Ti99, file, changed).Text.Should().Be($"{listing}32000 END\n");
            Open(volume.Write(path, changed, new(type), overwrite: true)).List()[0].Type.Should().Be(type);
            Encoding.UTF8.GetString(TextConversion.Readable(volume, file).Contents).Should().StartWith("REM retrocore tiextendedbasic").And.EndWith(listing);
        }

        // One that both have, but only the expansion has room for.
        Local(string.Concat(Enumerable.Range(1, 400).Select(line => $"{line} PRINT \"{new string('X', 40)}\"\n"))).Type.Should().Be("INT/VAR 254");

        // What only one of the two BASICs has decides, and a name that is a word of the other's does not.
        string[] extended = ["10 PRINT 1 :: PRINT 2", "10 IF A THEN STOP", "10 DISPLAY AT(1,1):A", "10 ACCEPT A", "10 A=1 ! NOTE", "10 IF (A>1)AND(B<2)THEN 10", "10 IF RND AND(A>1)THEN 10"];
        foreach (string each in extended)
        {
            FilePreview.Of(Ti99, new("A", "A", "PROGRAM"), Local(each).Contents).Dialect.Should().Be("TI Extended BASIC", each);
        }

        string[] either = ["10 PRINT \"::\"", "10 IF A THEN 10 ELSE 10", "10 MAX=1", "10 REM A :: B ! C"];
        foreach (string each in either)
        {
            FilePreview.Of(Ti99, new("A", "A", "PROGRAM"), Local(each).Contents).Dialect.Should().Be("TI BASIC", each);
        }

        // One that SAVE's PROTECTED marked, with the check word negated.
        int check = -((program.Contents[0] << 8) | program.Contents[1]);
        byte[] locked = [(byte)(check >> 8), (byte)check, .. program.Contents[2..]];
        FileText.Open(Ti99, new("A", "A", "PROGRAM"), locked).Warning.Should().Contain("protected");

        static ConvertedFile Local(string text) =>
            TextConversion.FromLocal(Ti99, "a.bas", Encoding.UTF8.GetBytes(text)) ?? throw new AssertFailedException(text);

        // More than video memory holds beside the disk's buffers.
        static string Long() =>
            string.Concat(Enumerable.Range(1, 400).Select(line => $"{line} PRINT \"{new string('X', 40)}\" :: PRINT\n"));
    }

    /// <summary>
    ///  The disk in a running machine's drive is read, and changed by swapping it for the changed one.
    /// </summary>
    [TestMethod]
    public void AMachinesDriveIsChanged()
    {
        string roms = Ti99DebugTargetTests.RomFolder(subfolder: null);
        try
        {
            string path = Path.Join(_folder, "work.dsk");
            File.WriteAllBytes(path, Blank().Write("ONE", [1, 2, 3]));
            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = roms,
                ["sound"] = "off",
                ["controllers"] = false,
                ["disks"] = new JsonArray(path)
            });

            IDevice drive = target.InstalledDevices.First(each => each.Id == "dsk1");
            DriveImage read = MediaActions.ImageOf(drive)?.Invoke() ?? throw new AssertFailedException("No image.");
            read.IsWhole.Should().BeTrue();
            read.Bytes.Should().Equal(File.ReadAllBytes(path));
            byte[] changed = Open(read.Bytes).Write("TWO", [4, 5]);
            MediaActions.Rewrite(drive, changed, read.Extension, read.Stamp, path, (action, args) => target.DeviceAction(drive, action, args))
                .String("outcome").Should().Be("rewritten");

            MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
            Open(File.ReadAllBytes(path)).List().Select(file => file.Path).Should().Equal("ONE", "TWO");
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    private static NewImageKind Kind => NewImage.Kinds.First(kind => kind.Id == "ti99");

    private static Ti99Files Blank() => Open(NewImage.Create(Kind, ".dsk", "WORK"));

    // Reads a disk that has nothing wrong with it.
    private static Ti99Files Open(byte[] image, bool isWhole = true)
    {
        Ti99Files volume = MediaRecognizer.Read(image, ".dsk").SelectMany(reading => reading.Volumes)
            .Should().ContainSingle().Which.Should().BeOfType<Ti99Files>().Subject;

        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        return volume;
    }

    // Starts changing a new disk that is a file.
    private VolumeEditor Editor(string name)
    {
        string file = Path.Join(_folder, name);
        byte[] image = NewImage.Create(Kind, Path.GetExtension(name));
        File.WriteAllBytes(file, image);
        return new(new ImageEdit(file, image), 1);
    }
}
