// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of changing the files on TRS-80 and Color Computer disks.
/// </summary>
[TestClass]
public sealed class Trs80ChangeTests
{
    /// <summary>
    ///  Each change reads back from each system's images, and the original stays as it was.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("LDOS 5.1", ".dmk")]
    [DataRow("LDOS 5.1", ".jv3")]
    [DataRow("LDOS 5.1", ".imd")]
    [DataRow("RS-DOS", ".dsk")]
    [DataRow("RS-DOS", ".dmk")]
    public void ChangesReadBack(string system, string extension)
    {
        byte[] image = Blank(system, extension);
        byte[] before = [.. image];
        IEditableVolume volume = Open(image, extension);
        volume.FileSystem.Should().Be(system);
        char mark = system == "RS-DOS" ? '.' : '/';
        byte[] data = [.. Enumerable.Range(0, 5000).Select(index => (byte)(index * 7))];

        IEditableVolume changed = Open(volume.Write("maze.bin", data), extension);
        MediaFile maze = Named(changed, $"MAZE{mark}BIN");
        maze.Length.Should().Be(data.Length);
        maze.Locked.Should().BeFalse();
        changed.Read(maze.Path).Should().Equal(data);
        changed.Invoking(there => there.Write(maze.Path, [1])).Should().Throw<IOException>().WithMessage("*--overwrite*");

        // Contents of whole sectors, and of none, keep their length.
        foreach (int length in (int[])[256, 1, 0, 512])
        {
            changed = Open(changed.Write(maze.Path, data[..length], overwrite: true), extension);
            Named(changed, maze.Path).Type.Should().Be(maze.Type);
            changed.Read(maze.Path).Should().Equal(data[..length]);
        }

        changed = Open(changed.Rename(maze.Path, $"play{mark}cmd"), extension);
        changed = Open(changed.Write("NONE", [2]), extension);
        changed.Invoking(there => there.Rename("NONE", $"PLAY{mark}CMD")).Should().Throw<IOException>().WithMessage($"*already has 'PLAY{mark}CMD'*");
        changed.Invoking(there => there.Rename("NONE", "none")).Should().NotThrow();
        changed.Read($"PLAY{mark}CMD").Should().Equal(data[..512]);

        // Other ways to write a name are the same file's.
        char other = mark == '.' ? '/' : '.';
        changed.Invoking(there => there.Write($"play{other}cmd", [1])).Should().Throw<IOException>().WithMessage("*already has*");
        changed.Invoking(there => there.Write("NONE.", [1])).Should().Throw<IOException>().WithMessage("*already has*");
        changed.Invoking(there => there.Rename($"PLAY{other}CMD", "NONE/")).Should().Throw<IOException>().WithMessage("*already has 'NONE'*");
        changed.Read("none.").Should().Equal(2);
        changed = Open(Open(changed.Delete($"PLAY{mark}CMD"), extension).Delete("NONE"), extension);
        changed.List().Should().Equal(volume.List());
        changed.Space.Should().Be(volume.Space);
        image.Should().Equal(before);

        foreach (string name in (string[])["", ".BIN", "NINELETTR", "A.LONG", "A B", "A.B.C", "A:0", "\u00C9"])
        {
            changed.Invoking(there => there.Write(name, [1])).Should().Throw<ArgumentException>(name).WithMessage("* file name:*");
        }

        changed.Invoking(there => there.Delete("NONE")).Should().Throw<FileNotFoundException>();
        changed.Invoking(there => there.Write("A", [1], new(Address: 1))).Should().Throw<ArgumentException>().WithMessage("*no address*");
        changed.Invoking(there => there.Write("A", [1], new(Locked: true))).Should().Throw<NotSupportedException>();
        changed.Invoking(there => there.Write("A", new byte[200 * 1024])).Should().Throw<IOException>().WithMessage("*does not fit*");
    }

    /// <summary>
    ///  A long run of random changes leaves every file as a copy of the disk's files has it, whatever pieces it is in,
    ///  and all of the disk free at the end.
    /// </summary>
    /// <param name="system">The file system.</param>
    [TestMethod]
    [DataRow("LDOS 5.1")]
    [DataRow("RS-DOS")]
    public void RandomChangesKeepEveryFile(string system)
    {
        Random random = new(1980);
        IEditableVolume volume = Open(Blank(system, ".dmk"), ".dmk");
        VolumeSpace? space = volume.Space;
        int first = volume.List().Count;
        string mark = system == "RS-DOS" ? "." : "/";
        Dictionary<string, byte[]> files = [];
        int pieces = 0;
        for (int change = 0; change < 200; change++)
        {
            string path = $"F{random.Next(16)}{mark}DAT";
            byte[] image;
            if (!files.ContainsKey(path) || random.Next(3) == 0)
            {
                byte[] data = new byte[random.Next(3) == 0 ? random.Next(40 * 1024) : random.Next(4000)];
                random.NextBytes(data);
                try
                {
                    image = volume.Write(path, data, overwrite: true);
                }
                catch (IOException)
                {
                    continue;
                }

                files[path] = data;
            }
            else if (random.Next(2) == 0)
            {
                image = volume.Delete(path);
                files.Remove(path);
            }
            else
            {
                string next = $"N{change}";
                image = volume.Rename(path, next);
                files[next] = files[path];
                files.Remove(path);
            }

            volume = Open(image, ".dmk");
            volume.List().Select(file => file.Problem).Should().OnlyContain(problem => string.IsNullOrEmpty(problem));
            volume.List().Skip(first).Select(file => file.Path).Should().BeEquivalentTo(files.Keys);
            foreach ((string name, byte[] data) in files)
            {
                volume.Read(name).AsSpan().SequenceEqual(data).Should().BeTrue(name);
            }

            if (mark == "/")
            {
                FloppyDisk disk = DmkFormat.Read(image);
                byte[] hit = LdosLayout.Of(disk).Read(7, 1);
                pieces = Math.Max(pieces, hit.Count(hash => hash != 0) - files.Count);
            }
        }

        // Some of LDOS's files went on in extension entries.
        if (mark == "/") { pieces.Should().BeGreaterThan(1); }
        foreach (string path in files.Keys) { volume = Open(volume.Delete(path), ".dmk"); }
        volume.Space.Should().Be(space);
    }

    /// <summary>
    ///  A file someone needs a password to delete is locked until it is unlocked, and the system's files are not changed.
    /// </summary>
    [TestMethod]
    public void LdosPasswordsLockFiles()
    {
        FloppyDisk disk = TrsdosMediaTests.Blank();
        LdosDisk.Add(disk, "GAME", "CMD", [1, 2]);
        LdosLayout layout = LdosLayout.Of(disk);
        byte[] entry = layout.Entry(8);
        (byte Level, byte Owner, byte User, bool Locked)[] cases =
        [
            (6, 0x96, 0x96, false),
            (0, 0x11, 0x96, false),
            (1, 0x11, 0x96, false),
            (2, 0x11, 0x96, true),
            (6, 0x11, 0x96, true),
            (0, 0x11, 0x11, true)
        ];

        foreach ((byte level, byte owner, byte user, bool locked) in cases)
        {
            entry[0] = (byte)(0x18 | level);
            (entry[16], entry[18]) = (owner, user);
            layout.WriteEntry(8, entry);
            IEditableVolume volume = Open(DmkFormat.Write(disk), ".dmk");
            MediaFile file = Named(volume, "GAME/CMD");
            (file.Locked, file.Hidden).Should().Be((locked, true));
            if (!locked) { continue; }
            volume.Invoking(there => there.Delete("GAME/CMD")).Should().Throw<IOException>().WithMessage("*is locked*");
            volume.Invoking(there => there.Rename("GAME/CMD", "A")).Should().Throw<IOException>().WithMessage("*is locked*");
            volume.Invoking(there => there.Write("GAME.CMD", [1], overwrite: true)).Should().Throw<IOException>().WithMessage("*is locked*");
            volume = Open(volume.SetLocked("GAME.CMD", locked: false), ".dmk");
            Named(volume, "GAME/CMD").Should().Be(file with { Locked = false });
            volume.Invoking(there => there.SetLocked("GAME/CMD", locked: true)).Should().Throw<NotSupportedException>().WithMessage("*password*");
        }

        // A replaced file stays invisible, and has no date.
        entry[1] = 0x8B;
        entry[2] = 0x77;
        (entry[0], entry[4], entry[18]) = (0x18, 64, 0x96);
        layout.WriteEntry(8, entry);
        byte[] replaced = LdosLayout.Of(DmkFormat.Read(Open(DmkFormat.Write(disk), ".dmk").Write("GAME/CMD", [3], overwrite: true))).Entry(8);
        replaced[..5].Should().Equal(0x18, 0xC0, 0, 1, 64);

        // One that CREATE made keeps its room, too, here three granules.
        LdosChanges.Replace(layout, LdosDisk.Entries(layout)[0], new byte[13 * 256]);
        LdosChanges.Replace(layout, LdosDisk.Entries(layout)[0], [5]);
        entry = layout.Entry(8);
        entry[20..24].Should().Equal(1, 0, 0, 0x22);
        layout.Read(7, 0)[..2].Should().Equal(0xFF, 0xF9);

        entry[0] = 0x58;
        layout.WriteEntry(8, entry);
        IEditableVolume system = Open(DmkFormat.Write(disk), ".dmk");
        system.Invoking(there => there.Delete("GAME/CMD")).Should().Throw<IOException>().WithMessage("*system's files*");
        system.Invoking(there => there.SetLocked("GAME/CMD", locked: false)).Should().Throw<IOException>().WithMessage("*system's files*");
    }

    /// <summary>
    ///  A file with no type given has its extension's, and a flag for whether it is text; a replaced one keeps them.
    /// </summary>
    [TestMethod]
    public void RsDosFilesHaveTypes()
    {
        IEditableVolume volume = Open(Blank("RS-DOS", ".dsk"), ".dsk");
        (string Name, string? Type, byte[] Contents, string Listed)[] files =
        [
            ("A.BAS", null, [.. "10 PRINT\r"u8], "BASIC ASCII"),
            ("B.BAS", null, [0xFF, 0, 2, 0, 0], "BASIC"),
            ("C.BIN", null, [.. "TEXT"u8], "machine"),
            ("D.TXT", null, [.. "TEXT"u8], "text ASCII"),
            ("E", null, [.. "TEXT"u8], "data ASCII"),
            ("F", "machine", [.. "TEXT"u8], "machine"),
            ("G", "DATA ascii", [1], "data ASCII"),
            ("H", "$04", [1], "text ASCII")
        ];

        foreach ((string name, string? type, byte[] contents, _) in files)
        {
            volume = Open(volume.Write(name, contents, new(type)), ".dsk");
        }

        volume.List().Select(file => file.Type).Should().Equal(files.Select(file => file.Listed));
        volume = Open(volume.Write("A.BAS", [0xFF, 0, 2, 0, 0], new("BASIC"), overwrite: true), ".dsk");
        volume = Open(volume.Write("H", [2], overwrite: true), ".dsk");
        volume.List().Select(file => (file.Name, file.Type)).Should().Contain([("A.BAS", "BASIC"), ("H", "text ASCII")]);
        volume.Invoking(there => there.Write("I", [1], new("SYS"))).Should().Throw<ArgumentException>().WithMessage("*no file type 'SYS'*");
        volume.Invoking(there => there.SetLocked("A.BAS", locked: true)).Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  A replaced file keeps its name's own bytes, among them one that is no ASCII character.
    /// </summary>
    [TestMethod]
    public void AReplacedRsDosFileKeepsItsName()
    {
        byte[] image = Open(Blank("RS-DOS", ".dsk"), ".dsk").Write("GAMEX", [1]);
        int name = image.AsSpan().IndexOf("GAMEX"u8);
        image[name + 4] = 0x80;
        image = Open(image, ".dsk").Write("GAME?", [2, 3], overwrite: true);
        image[name..(name + 11)].Should().Equal([.. "GAME"u8, 0x80, .. "      "u8]);
        Open(image, ".dsk").Read("GAME?").Should().Equal(2, 3);
    }

    /// <summary>
    ///  A damaged file's extents are kept from other files as far as they lead, though the table says they are free, and
    ///  a sector with a bad checksum is not written over.
    /// </summary>
    [TestMethod]
    public void DamageDoesNotSpread()
    {
        FloppyDisk disk = TrsdosMediaTests.Blank();
        LdosDisk.Add(disk, "GAME", "CMD", new byte[3000]);
        LdosLayout layout = LdosLayout.Of(disk);
        byte[] entry = layout.Entry(8);
        (entry[22], entry[23]).Should().Be((0, 0x21), "GAME has cylinder 0's last two granules");
        (entry[24], entry[25]) = (0xFE, 9);
        layout.WriteEntry(8, entry);
        byte[] gat = layout.Read(7, 0);
        gat[0] = 0xF9;
        layout.Write(7, 0, gat);
        byte[] changed = Open(DmkFormat.Write(disk), ".dmk").Write("NEW", [1]);
        LdosLayout.Of(DmkFormat.Read(changed)).Entry(9)[22].Should().Be(1, "the next cylinder's granules are free");

        FloppySector table = disk.Track(7, 0)[0];
        disk.Write(table, table.Data, table.DataAddressMark, crcError: true);
        foreach ((byte[] image, string extension) in (ReadOnlySpan<(byte[], string)>)[(DmkFormat.Write(disk), ".dmk"), (ImdFormat.Encode(disk).Bytes, ".imd")])
        {
            Open(image, extension).Invoking(there => there.Write("NEW", [1])).Should().Throw<InvalidDataException>().WithMessage("*sector 0 of track 7*bad checksum*");
        }
    }

    /// <summary>
    ///  A file whose link leads to another file's extension entry is neither read, deleted nor written over, as that would
    ///  take the entry from the other.
    /// </summary>
    [TestMethod]
    public void AnotherFilesExtensionIsKept()
    {
        FloppyDisk disk = TrsdosMediaTests.Blank();
        LdosDisk.Add(disk, "MINE", "DAT", [1]);
        LdosDisk.Add(disk, "OTHER", "DAT", [2]);
        LdosLayout layout = LdosLayout.Of(disk);

        // OTHER goes on in the entry at 10, and MINE's damaged link leads there too.
        byte[] extension = new byte[32];
        (extension[0], extension[1]) = (0x90, 9);
        extension.AsSpan(22).Fill(0xFF);
        layout.WriteEntry(10, extension);
        foreach (int position in (ReadOnlySpan<int>)[8, 9])
        {
            byte[] entry = layout.Entry(position);
            entry[20] = 7;
            (entry[24], entry[25]) = (0xFE, 10);
            layout.WriteEntry(position, entry);
        }

        IEditableVolume volume = Open(DmkFormat.Write(disk), ".dmk");
        volume.List().Single(file => file.Name == "MINE/DAT").Problem.Should().Contain("not its extension");
        volume.List().Single(file => file.Name == "OTHER/DAT").Problem.Should().Contain("end before");
        volume.Invoking(there => there.Delete("MINE/DAT")).Should().Throw<InvalidDataException>().WithMessage("*not its extension*");
        volume.Invoking(there => there.Write("MINE/DAT", [3], overwrite: true)).Should().Throw<InvalidDataException>().WithMessage("*not its extension*");
        LdosLayout.Of(DmkFormat.Read(volume.Delete("OTHER/DAT"))).Entry(10)[0].Should().Be(0);
    }

    /// <summary>
    ///  A data disk keeps only two places of its directory from users' files, and a system disk 16.
    /// </summary>
    /// <param name="configuration">The bit of the GAT's byte <c>$CD</c> that says which it is.</param>
    /// <param name="position">The first place a file takes.</param>
    [TestMethod]
    [DataRow(0x80, 2)]
    [DataRow(0, 8)]
    public void ADataDiskKeepsTwoPlaces(int configuration, int position)
    {
        FloppyDisk disk = TrsdosMediaTests.Blank();
        byte[] gat = LdosLayout.Of(disk).Read(7, 0);
        gat[0xCD] = (byte)((gat[0xCD] & 0x7F) | configuration);
        LdosLayout.Of(disk).Write(7, 0, gat);
        LdosDisk.Add(disk, "NEW", "", [1]);
        LdosDisk.Entries(LdosLayout.Of(disk)).Should().ContainSingle().Which.Position.Should().Be(position);
    }

    /// <summary>
    ///  An entry after the one that ends the directory does not become a file when the ending one does.
    /// </summary>
    [TestMethod]
    public void AnRsDosDirectoryStaysEnded()
    {
        byte[] image = Blank("RS-DOS", ".dsk");
        int directory = ((17 * 18) + 2) * 256;
        "STALE   BIN"u8.CopyTo(image.AsSpan(directory + 32));
        image = Open(image, ".dsk").Write("NEW", [1]);
        Open(image, ".dsk").List().Should().ContainSingle();
        image[directory + 32].Should().Be(0xFF);
    }

    /// <summary>
    ///  Each TRS-80 system lists, copies, renames and removes what was put on its disk, a file in more pieces than its
    ///  entry holds among them.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The disk's file name, in <c>trs80-disks</c>.</param>
    /// <param name="remove">The system's command to delete a file.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "KILL")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "REMOVE")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "REMOVE")]
    public void LdosTakesAChangedDisk(Trs80Model3Variant variant, string image, string remove)
    {
        string path = Path.Join(ExternalTestData.Root, "trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        string extension = Path.GetExtension(image);
        IEditableVolume volume = Open(File.ReadAllBytes(path), extension);

        // Room, in single granules between ten files.
        foreach (MediaFile file in volume.List().Where(file => file.Name is "DOS/HLP" or "MODELA/III" or "ALASM/CMD" or "BASIC/HLP"))
        {
            volume = Open(volume.Delete(file.Path), extension);
        }

        int granule = volume.Space?.UnitBytes ?? 0;
        for (int file = 0; file < 12; file++)
        {
            volume = Open(volume.Write($"F{file}/DAT", new byte[granule]), extension);
        }

        for (int file = 0; file < 12; file += 2) { volume = Open(volume.Delete($"F{file}/DAT"), extension); }
        byte[] big = Encoding.ASCII.GetBytes(string.Concat(Enumerable.Range(0, 6 * granule / 8).Select(line => $"{line:D7}\r")));
        volume = Open(volume.Write("BIG/TXT", big), extension);
        volume = Open(volume.Write("OLD/TXT", [.. "PUT HERE\r"u8]), extension);
        byte[] changed = volume.Rename("OLD/TXT", "HELLO/TXT");

        (FloppyDisk disk, string format) = Trs80DiskImage.Read(changed, extension);
        int extensions = Enumerable.Range(0, 256).Count(position => (position & 0x1F) < 16 && (LdosLayout.Of(disk).Entry(position)[0] & 0x90) == 0x90);
        extensions.Should().BeGreaterThan(0);
        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(variant, disk, image, format);
        Trs80Model3OracleTests.Run(
            machine,
            [
                (15, "11/14/86\r"),
                (18, "\r"),
                (22, "COPY BIG/TXT:0 COPY/TXT:0\r"),
                (47, "RENAME F1/DAT:0 TO G1/DAT\r"),
                (58, $"{remove} F3/DAT:0\r"),
                (69, $"{remove} BIG/TXT:0\r"),
                (80, "LIST HELLO/TXT:0\r")
            ],
            finish: 88);

        int columns = machine.Bus.Video.Eighty ? 80 : 64;
        string screen = new([.. Enumerable.Range(0, columns * machine.Bus.Video.Rows).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F))]);
        screen.Should().Contain("PUT HERE", string.Join('\n', screen.Chunk(columns).Select(row => new string(row))));

        IMediaVolume after = Trs80Volumes.Ldos(disk, image: null) ?? throw new InvalidOperationException("The disk is LDOS's.");
        after.List().Select(file => file.Path).Should().Contain(["G1/DAT", "HELLO/TXT", "COPY/TXT"], screen);
        after.List().Select(file => file.Path).Should().NotContain(["F1/DAT", "F3/DAT", "BIG/TXT"], screen);
        after.Read("COPY/TXT").Should().Equal(big);
        after.Space?.Free.Should().Be(volume.Space?.Free + 1);
    }

    /// <summary>
    ///  Disk BASIC runs, copies, renames and deletes what was put on its disk.
    /// </summary>
    [TestMethod]
    public void DiskBasicTakesAChangedDisk()
    {
        IEditableVolume volume = Open(Blank("RS-DOS", ".dsk"), ".dsk");
        for (int file = 0; file < 6; file++) { volume = Open(volume.Write($"F{file}.DAT", new byte[2304]), ".dsk"); }
        for (int file = 0; file < 6; file += 2) { volume = Open(volume.Delete($"F{file}.DAT"), ".dsk"); }
        byte[] big = [.. Enumerable.Range(0, 5 * 2304).Select(index => (byte)(index * 7 / 3))];
        volume = Open(volume.Write("BIG.DAT", big, new("data")), ".dsk");
        FloppyDisk disk = JvcFormat.Read(volume.Write("HELLO.BAS", "10 PRINT \"PUT\";\" HERE\"\r"u8));

        CocoMachine machine = CocoDiskTests.Create(CocoModel.Coco2);
        machine.Bus.DiskController?.Drives[0].Insert(disk, "changed", "dsk");
        foreach (string command in (string[])["copy\"big.dat\"to\"copy.dat\"", "kill\"big.dat\"", "rename\"f1.dat\"to\"g1.dat\"", "run\"hello"])
        {
            CocoMachineTests.Type(machine, $"cls:{command}\r");
            CocoDiskTests.WaitForOk(machine, limit: 60);
        }

        CocoMachineTests.Screen(machine).Should().Contain("PUT HERE");
        IEditableVolume after = Open(JvcFormat.Write(disk), ".dsk");
        after.List().Select(file => file.Path).Should().BeEquivalentTo(["G1.DAT", "F3.DAT", "F5.DAT", "COPY.DAT", "HELLO.BAS"]);
        after.Read("COPY.DAT").Should().Equal(big);
    }

    /// <summary>
    ///  Files go on from one side of a disk to the other, and fill it.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="cylinders">Its cylinders.</param>
    /// <param name="version">The system's version.</param>
    [TestMethod]
    [DataRow("ldos-360", 40, 0x51)]
    [DataRow("trsdos6-360", 40, 0x62)]
    [DataRow("lsdos-720", 80, 0x63)]
    public void BothSidesHaveFiles(string kind, int cylinders, int version)
    {
        const int Granule = 6 * 256;
        byte[] image = NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), ".dmk", "SIDES");
        FloppyDisk made = DmkFormat.Read(image);
        (made.Cylinders, made.Sides).Should().Be((cylinders, 2));

        // As FORMAT leaves the table: the version, the cylinders past 35, two sides of three granules each, and none in use
        // but for BOOT/SYS's and the directory's.
        ReadOnlySpan<byte> gat = made.Track(cylinders / 2, 0).Single(sector => sector.Sector == 0).Data;
        (gat[0], gat[1], gat[cylinders / 2]).Should().Be((0xC1, 0xC0, 0xFF));
        (gat[0xCB], gat[0xCC], gat[0xCD] & 0x27).Should().Be(((byte)version, (byte)(cylinders - 35), 0x22));
        made.Track(cylinders / 2, 1).Should().HaveCount(18).And.OnlyContain(sector => sector.DataAddressMark == 0xF8);

        IEditableVolume volume = Open(image, ".dmk");
        int free = (cylinders * 6) - 7;
        (volume.Space?.Total, volume.Space?.Free).Should().Be((cylinders * 6, free));
        byte[] large = [.. Enumerable.Range(0, (20 * Granule) - 5).Select(value => (byte)(value * 11 / 7))];
        int count = 0;
        while (free >= 20)
        {
            volume = Open(volume.Write($"F{count++}/DAT", large), ".dmk");
            free -= 20;
            volume.Space?.Free.Should().Be(free);
        }

        volume.Invoking(each => each.Write("LAST/DAT", large)).Should().Throw<IOException>();
        volume = Open(volume.Write("LAST/DAT", new byte[free * Granule]), ".dmk");
        volume.Space?.Free.Should().Be(0);
        VolumeCheck.Check(volume).Should().BeEmpty();
        for (int file = 0; file < count; file++) { volume.Read($"F{file}/DAT").Should().Equal(large); }

        // One in the places of two others, which have a third between them.
        volume = Open(volume.Delete("F0/DAT"), ".dmk");
        volume = Open(volume.Delete("F2/DAT"), ".dmk");
        byte[] larger = [.. large, .. large];
        volume = Open(volume.Write("PARTS/DAT", larger), ".dmk");
        volume.Read("PARTS/DAT").Should().Equal(larger);
        volume.Read("F1/DAT").Should().Equal(large);
        VolumeCheck.Check(volume).Should().BeEmpty();

        // The map has a cylinder's sectors in a row, and sector 18 is the second side's first.
        SectorMap map = ((ISectorVolume)volume).Map();
        (map.PerTrack, map.Sectors.Count).Should().Be((36, cylinders * 36));
        byte[] second = [.. Enumerable.Repeat((byte)0x5A, 256)];
        FloppyDisk changed = DmkFormat.Read(((ISectorVolume)volume).WriteSector(36 + 18, second));
        changed.Track(1, 1).Single(sector => sector.Sector == 0).Data.ToArray().Should().Equal(second);

        // A table with more granules to a cylinder than its bytes have bits is no such disk's.
        byte[] damaged = made.Track(cylinders / 2, 0).Single(sector => sector.Sector == 0).Data.ToArray();
        damaged[0xCD] = 0x25;
        made.Write(made.Track(cylinders / 2, 0).Single(sector => sector.Sector == 0), damaged, 0xF8);
        Trs80Volumes.Ldos(made, image: null).Should().BeNull();
    }

    private static MediaFile Named(IMediaVolume volume, string path) => volume.List().Single(file => file.Path == path);

    private static IEditableVolume Open(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes[0].Should().BeAssignableTo<IEditableVolume>().Subject;

    /// <summary>
    ///  Makes a disk of a file system. LDOS's has a small file, since a directory with none is not known for one.
    /// </summary>
    /// <param name="system">The file system: <c>RS-DOS</c>, or any other for LDOS.</param>
    /// <param name="extension">The image's extension.</param>
    /// <returns>The image.</returns>
    internal static byte[] Blank(string system, string extension)
    {
        if (system == "RS-DOS")
        {
            byte[] image = RsDosDisk.Create([]);
            return extension == ".dmk" ? DmkFormat.Write(JvcFormat.Read(image)) : image;
        }

        FloppyDisk disk = TrsdosMediaTests.Blank();
        LdosDisk.Add(disk, "FIRST", "TXT", [1]);
        return extension switch
        {
            ".jv3" => Jv3Format.Write(disk),
            ".imd" => ImdFormat.Encode(disk).Bytes,
            _ => DmkFormat.Write(disk)
        };
    }
}
