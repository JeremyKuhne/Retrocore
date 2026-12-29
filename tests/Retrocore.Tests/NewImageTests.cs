// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  New formatted disks read as their systems' own, take files, start their machines when they are given a system, and
///  are used by the systems themselves.
/// </summary>
[TestClass]
public sealed class NewImageTests
{
    /// <summary>
    ///  Every kind of disk, in every format it is made in, is empty and takes a file.
    /// </summary>
    [TestMethod]
    public void EveryKindTakesFiles()
    {
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            foreach (string extension in kind.Extensions)
            {
                string? name = kind.LongestName == 0 ? null : "work";
                byte[] image = NewImage.Create(kind, extension, name);
                MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle($"{kind.Id}{extension}").Subject;
                reading.Notes.Should().BeEmpty();
                IEditableVolume volume = Open(image, extension);
                volume.Problems.Should().BeEmpty();
                volume.List()
                    .Where(file => !file.Name.EndsWith("/SYS", StringComparison.Ordinal) && file.Name is not ("SysDir" or "DiskDescriptor"))
                    .Should().BeEmpty();

                if (name is not null)
                {
                    volume.Name.Should().Be(kind.Id[..3] is "mac" or "adf" or "lis" ? "work" : "WORK");
                }

                string file = volume.FitName("HELLO.TXT");
                volume = Open(volume.Write(file, [1, 2, 3]), extension);
                volume.Read(file).AsSpan(0, 3).ToArray().Should().Equal(1, 2, 3);
            }
        }
    }

    /// <summary>
    ///  A ProDOS disk is made in any size, up to a hard disk's.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="kilobytes">The size.</param>
    [TestMethod]
    [DataRow(".po", 800)]
    [DataRow(".2mg", 1600)]
    [DataRow(".hdv", 32767)]
    public void ProDosDisksHaveSizes(string extension, int kilobytes)
    {
        IEditableVolume volume = Open(NewImage.Create(Kind("prodos"), extension, "BIG", kilobytes), extension);
        volume.Space?.Total.Should().Be(kilobytes * 2);
        byte[] contents = [.. Enumerable.Range(0, 200_000).Select(index => (byte)(index / 3))];
        Open(volume.Write("FILE", contents), extension).Read("FILE").Should().Equal(contents);
    }

    /// <summary>
    ///  An Apple II's 5.25-inch disks are WOZ images unless asked otherwise, and a larger ProDOS disk one of blocks.
    /// </summary>
    [TestMethod]
    public void AppleFloppiesAreWozImagesFirst()
    {
        foreach (string id in (string[])["dos33", "dos32", "prodos", "pascal", "cpm-softcard"])
        {
            NewImage.ExtensionsOf(Kind(id), kilobytes: null)[0].Should().Be(".woz", id);
        }

        NewImage.ExtensionsOf(Kind("dos33"), kilobytes: null).Should().BeEquivalentTo(".dsk", ".po", ".do", ".2mg", ".woz");
        NewImage.ExtensionsOf(Kind("dos32"), kilobytes: null).Should().Equal(".woz", ".d13");
        NewImage.ExtensionsOf(Kind("prodos"), 140)[0].Should().Be(".woz");
        NewImage.ExtensionsOf(Kind("prodos"), 800).Should().Equal(".po", ".2mg", ".woz", ".hdv");
        NewImage.ExtensionsOf(Kind("prodos"), 1600).Should().Equal(".po", ".2mg", ".hdv");
    }

    /// <summary>
    ///  An Atari ST's hard disk has the fewest partitions that are under 16 MB, up to four, and larger ones after that,
    ///  whose sectors are larger so that there are fewer than 32,768.
    /// </summary>
    /// <param name="kilobytes">The size.</param>
    /// <param name="partitions">The partitions.</param>
    /// <param name="cluster">The bytes in a cluster, two sectors.</param>
    [TestMethod]
    [DataRow(1024, 1, 1024)]
    [DataRow(1440, 1, 1024)]
    [DataRow(1548, 1, 1024)]
    [DataRow(16 * 1024, 1, 1024)]
    [DataRow(20 * 1024, 2, 1024)]
    [DataRow(64 * 1024, 4, 1024)]
    [DataRow((64 * 1024) + 1, 4, 2048)]
    [DataRow(102398, 4, 2048)]
    [DataRow(200 * 1024, 4, 4096)]
    [DataRow(256 * 1024, 4, 4096)]
    public void AtariHardDisksHavePartitions(int kilobytes, int partitions, int cluster)
    {
        byte[] image = NewImage.Create(Kind("atarist-hd"), ".img", kilobytes: kilobytes);
        image.Length.Should().Be(kilobytes * 1024);

        // TOS would run a root sector whose words add up to $1234, as 102,398K's would without its serial number.
        int sum = 0;
        for (int at = 0; at < 512; at += 2) { sum += BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(at)); }
        (sum & 0xFFFF).Should().NotBe(0x1234);

        MediaReading reading = MediaRecognizer.Read(image, ".img").Single();
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Should().HaveCount(partitions);
        foreach (IMediaVolume volume in reading.Volumes)
        {
            volume.FileSystem.Should().Be("FAT16");
            VolumeSpace space = volume.Space ?? throw new AssertFailedException("It has no size.");
            space.UnitBytes.Should().Be(cluster);
            space.Free.Should().Be(space.Total);
            ((long)space.Total * cluster * partitions).Should().BeInRange(image.Length * 95L / 100, image.Length);
        }
    }

    /// <summary>
    ///  What a disk cannot be is refused with the reason.
    /// </summary>
    /// <param name="kind">The kind.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="name">The volume's name.</param>
    /// <param name="kilobytes">The size.</param>
    /// <param name="reason">What the refusal says.</param>
    [TestMethod]
    [DataRow("dos33", ".dmk", null, null, "*.woz, .dsk, .po, .do or .2mg, not '.dmk'*")]
    [DataRow("dos33", ".dsk", "WORK", null, "*has no name*")]
    [DataRow("pascal", ".dsk", "TOOLONGNAME", null, "*1 to 7 letters, digits and periods*")]
    [DataRow("ldos", ".dmk", "MY DISK", null, "*1 to 8 letters and digits*")]
    [DataRow("prodos", ".po", null, 100, "*holds 140 to 32767K*")]
    [DataRow("prodos", ".woz", null, 720, "*.woz disk is of 140K, 400K or 800K*")]
    [DataRow("prodos", ".do", null, 800, "*.do holds 140K*")]
    [DataRow("rsdos", ".dsk", null, 160, "*has one size*")]
    [DataRow("atarist-hd", ".img", null, 1000, "*holds 1024 to 262144K*")]
    public void RefusesWhatItCannotMake(string kind, string extension, string? name, int? kilobytes, string reason)
    {
        Action make = () => NewImage.Create(Kind(kind), extension, name, kilobytes);
        make.Should().Throw<ArgumentException>().WithMessage(reason);
    }

    /// <summary>
    ///  A system comes only from a disk of the same kind that has one.
    /// </summary>
    [TestMethod]
    public void SystemsComeFromTheirOwnDisks()
    {
        IEditableVolume dos = Open(NewImage.Create(Kind("dos33"), ".dsk"), ".dsk");
        IEditableVolume proDos = Open(NewImage.Create(Kind("prodos"), ".po"), ".po");
        Refused("dos33", ".dsk", dos, "*no system to copy*");
        Refused("dos32", ".d13", dos, "*does not take its system*");
        Refused("prodos", ".po", proDos, "*no system to copy*");
        Refused("pascal", ".dsk", proDos, "*does not take its system*");
        Refused("cpm-altair", ".dsk", dos, "*does not take its system*");
        Refused("lsdos", ".dmk", dos, "*own BACKUP*");
        Refused("rsdos", ".dsk", dos, "*in ROM*");

        // ProDOS's first system program goes with it, in place of BASIC.SYSTEM, and nothing else does.
        (string, string)[] files = [("NOTES", "TXT"), ("PRODOS", "SYS"), ("A.SYSTEM", "SYS"), ("B.SYSTEM", "SYS")];
        foreach ((string name, string type) in files)
        {
            proDos = Open(proDos.Write(name, [(byte)name.Length], new(type, 0x2000, Locked: name == "PRODOS")), ".po");
        }

        Refused("prodos", ".po", proDos, "*no system to copy*");
        byte[] boots = proDos.SetLocked("NOTES", locked: true);
        boots[0] = 0x01;
        proDos = Open(boots, ".po");
        IEditableVolume made = Open(NewImage.Create(Kind("prodos"), ".2mg", system: proDos), ".2mg");
        made.List().Select(file => (file.Name, file.Type, file.Address, file.Locked))
            .Should().Equal(("PRODOS", "SYS", 0x2000L, true), ("A.SYSTEM", "SYS", 0x2000L, false));

        static void Refused(string kind, string extension, IMediaVolume system, string reason)
        {
            Action make = () => NewImage.Create(Kind(kind), extension, system: system);
            make.Should().Throw<ArgumentException>(kind).WithMessage(reason);
        }
    }

    /// <summary>
    ///  ProDOS starts only with a system program, and SOS only with all three of its files; a disk with both gives both.
    /// </summary>
    [TestMethod]
    public void ProDosAndSosAreCopiedWhole()
    {
        byte[] image = NewImage.Create(Kind("prodos"), ".po");

        // Something to start, which an empty disk's first block lacks.
        image[0] = 0x01;
        IEditableVolume disk = Open(image, ".po");
        Add("PRODOS", "$FF");
        Add("NOTES.SYSTEM", "TXT");
        Add("SOS.KERNEL", "$0C");
        Add("SOS.INTERP", "$0C");
        Action make = () => NewImage.Create(Kind("prodos"), ".po", system: disk);
        make.Should().Throw<ArgumentException>().WithMessage("*no system to copy*");
        Add("SOS.DRIVER", "$0C");
        Copied().Should().Equal("SOS.KERNEL", "SOS.INTERP", "SOS.DRIVER");
        Add("REAL.SYSTEM", "$FF");
        Copied().Should().Equal("PRODOS", "REAL.SYSTEM", "SOS.KERNEL", "SOS.INTERP", "SOS.DRIVER");

        void Add(string name, string type) => disk = Open(disk.Write(name, [1], new(type)), ".po");

        IEnumerable<string> Copied() => Open(NewImage.Create(Kind("prodos"), ".po", system: disk), ".po").List().Select(file => file.Name);
    }

    /// <summary>
    ///  A SoftCard III's system goes with the file of user 31 that keeps others off its tracks.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void SoftCard3SystemKeepsItsTracks()
    {
        byte[] image = Startable("cpm-softcard", ".dsk", "softcard3/Apple Softcard III CPM Master Diskette (076-0002) Apple 1982.dsk");
        Open(image, ".dsk").List().Should().ContainSingle().Which.Path.Should().Be("31:cp/m.sys");
        Open(Startable("cpm-softcard", ".dsk", "softcard-disks/CPM2.2(56k).dsk"), ".dsk").List().Should().BeEmpty();
    }

    /// <summary>
    ///  A DOS 3.2 disk's system is its first three tracks, of 13 sectors, and the rest of the new disk stays free.
    /// </summary>
    [TestMethod]
    public void Dos32TakesItsSystemTracks()
    {
        const int System = 3 * 13 * 256;
        byte[] master = NewImage.Create(Kind("dos32"), ".d13");
        for (int index = 0; index < System; index++) { master[index] = (byte)(index / 7); }
        byte[] made = NewImage.Create(Kind("dos32"), ".d13", system: Open(Open(master, ".d13").Write("HELLO", [1, 2]), ".d13"));
        made.AsSpan(0, System).SequenceEqual(master.AsSpan(0, System)).Should().BeTrue();
        Open(made, ".d13").List().Should().BeEmpty();
        Open(made, ".d13").Space.Should().Be(Open(master, ".d13").Space);
    }

    /// <summary>
    ///  An Apple II starts from a new disk that was given its system, and saves a program to it.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The new image's extension.</param>
    /// <param name="system">The system's disk.</param>
    /// <param name="prompt">What the system shows once it has started.</param>
    /// <param name="saves">Whether it is BASIC, which saves a program.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("dos33", ".dsk", "iie-disks/DOS 3.3 System Master - 680-0210-A (1982).dsk", "]", true)]
    [DataRow("pascal", ".dsk", "apple2-pascal-disks/UCSD Pascal 1.3_APPLE1.woz", "Welcome BLANK, to Apple II Pascal 1.3", false)]
    [DataRow("cpm-softcard", ".dsk", "softcard-disks/CPM2.2(56k).dsk", "A>", false)]
    public void AppleIIStartsFromANewDisk(string kind, string extension, string system, string prompt, bool saves)
    {
        Start(Startable(kind, extension, system), prompt, saves);
    }

    /// <summary>
    ///  An Apple II starts ProDOS and BASIC from a new disk that was given them.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void AppleIIStartsProDosFromANewDisk()
    {
        IEditableVolume disk = Open(Real("disks/a2desktop/A2DeskTop-1.5-en_800k.po"), ".po");
        byte[] basic = disk.Read("EXTRAS/BASIC.SYSTEM");
        disk = Open(disk.Write("BASIC.SYSTEM", basic, new("SYS", 0x2000)), ".po");
        Start(NewImage.Create(Kind("prodos"), ".dsk", "WORK", system: disk), "]", saves: true);
    }

    /// <summary>
    ///  An Altair starts CP/M from a new disk that was given it, and saves a file to it.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void AltairStartsFromANewDisk()
    {
        AltairMachine machine = AltairDiskTests.Booted(Startable("cpm-altair", ".dsk", "altair-disk/cpm22b-56k.dsk"), "new");
        AltairDiskTests.Type(machine, "DIR");
        AltairDiskTests.Screen(machine).Should().Contain("56K CP/M 2.2b v2.3").And.Contain("No file");
        AltairDiskTests.Type(machine, "SAVE 4 TEST.COM");
        AltairDiskTests.Type(machine, "DIR");
        AltairDiskTests.Screen(machine).Should().Contain("A: TEST     COM");
    }

    /// <summary>
    ///  An IMSAI starts CP/M from a new disk that was given it, whose <c>PROFILE.SUB</c> is not there to run.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ImsaiStartsFromANewDisk()
    {
        byte[] system = ImsaiTestFiles.DiskOrSkip("cpm22.dsk");
        byte[] image = NewImage.Create(Kind("cpm-8inch"), ".dsk", system: Open(system, ".dsk"));
        ImsaiMachine machine = ImsaiDiskSoftwareTests.Boot(Ibm3740Format.Read(image));
        ImsaiDiskSoftwareTests.Type(machine, "DIR", seconds: 5);
        ImsaiDiskSoftwareTests.Screen(machine).Should().Contain("54K CP/M 2.2").And.Contain("NO FILE");
    }

    private static void Start(byte[] image, string prompt, bool saves)
    {
        Apple2Machine machine = Apple2CpmTests.Boot(image, "new", Apple2Model.IIeEnhanced);
        Apple2CpmTests.RunUntil(machine, prompt, seconds: 60);
        if (!saves) { return; }
        Apple2CpmTests.Type(machine, "NEW\r10 PRINT 1\rSAVE MADE\rPRINT 6*7\r");
        Apple2CpmTests.RunUntil(machine, "42", seconds: 30);
        WozDisk disk = machine.Drives[0].Eject() ?? throw new InvalidOperationException("The disk left the drive.");
        Open(disk.Export(), ".woz").List().Select(file => file.Name).Should().Contain("MADE");
    }

    /// <summary>
    ///  An Apple III starts Business BASIC from a new disk that was given SOS.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void AppleIIIStartsFromANewDisk()
    {
        byte[] image = Startable("prodos", ".dsk", "apple3-disks/Apple3BusBasic1.23.dsk");
        Open(image, ".dsk").FileSystem.Should().Be("SOS");
        Apple3Machine machine = Apple3MachineTests.Machine();
        machine.Drives[0].Insert(SectorDiskConverter.Convert(image, proDosOrder: false), "new", "DSK");
        SosBootDiskTests.RunUntil(machine, "Business BASIC", seconds: 60);
    }

    /// <summary>
    ///  A Kaypro II starts CP/M from a new disk that was given it.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void KayproStartsFromANewDisk()
    {
        KayproMachine machine = KayproTests.Create();
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadKaypro(Startable("cpm-kaypro2", ".img", "kaypro/cpm22-rom149.img"), ".img");
        machine.Drives[0].Insert(disk, "new.img", format);
        machine.Reset();
        KayproTests.RunUntil(machine, "A>", seconds: 10);
        KayproTests.Type(machine, "DIR\r");
        KayproTests.RunUntil(machine, "NO FILE", seconds: 10);
    }

    /// <summary>
    ///  LDOS, TRSDOS 6 and LS-DOS list, copy to and delete from a new disk in their second drive.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="system">The system's disk, in <c>trs80-disks</c>.</param>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="remove">The command that deletes a file.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "ldos", "KILL")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "ldos-360", "KILL")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "ldos-720", "KILL")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "trsdos6-360", "REMOVE")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "trsdos6-720", "REMOVE")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "lsdos-360", "REMOVE")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "lsdos-720", "REMOVE")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "trsdos6", "REMOVE")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "lsdos", "REMOVE")]
    public void LdosUsesANewDisk(Trs80Model3Variant variant, string system, string kind, string remove)
    {
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(Real($"trs80-disks/{system}"), Path.GetExtension(system));
        IEditableVolume volume = Open(NewImage.Create(Kind(kind), ".dmk", "WORK"), ".dmk");
        FloppyDisk made = DmkFormat.Read(volume.Write("FIRST/TXT", "MADE BY RETROCORE\r"u8));
        Trs80Model3Machine machine = Trs80Model3OracleTests.Create(variant, disk, system, format);
        machine.Drives[1].Insert(made, "new.dmk", "DMK");
        Trs80Model3OracleTests.Run(
            machine,
            [
                (15, "11/14/86\r"),
                (18, "\r"),
                (22, "COPY FIRST/TXT:1 SECOND/TXT:1\r"),
                (42, "COPY FIRST/TXT:1 THIRD/TXT:1\r"),
                (58, $"{remove} FIRST/TXT:1\r"),
                (66, "DIR :1\r"),
                (74, "LIST SECOND/TXT:1\r")
            ],
            finish: 82);

        int columns = machine.Bus.Video.Eighty ? 80 : 64;
        string screen = string.Concat(Enumerable.Range(0, columns * machine.Bus.Video.Rows).Select(cell => (char)(machine.Bus.Video.Read(cell) & 0x7F)));
        screen.Should().Contain("WORK").And.Contain("MADE BY RETROCORE");
        IMediaVolume after = Trs80Volumes.Ldos(made, image: null) ?? throw new InvalidOperationException("The disk is LDOS's.");
        after.Problems.Should().BeEmpty();
        after.List().Select(file => file.Path).Should().BeEquivalentTo(["BOOT/SYS", "DIR/SYS", "SECOND/TXT", "THIRD/TXT"], screen);
        after.Read("SECOND/TXT").Should().Equal([.. "MADE BY RETROCORE\r"u8]);
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static byte[] Startable(string kind, string extension, string system) =>
        NewImage.Create(Kind(kind), extension, system: Open(Real(system), Path.GetExtension(system)));

    private static byte[] Real(string name)
    {
        string path = TestMedia.PathOf(name);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        return File.ReadAllBytes(path);
    }

    private static IEditableVolume Open(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes[0].Should().BeAssignableTo<IEditableVolume>().Subject;
}
