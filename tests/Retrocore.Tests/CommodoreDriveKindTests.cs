// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files of a 1571's disks of two sides and of a 2040's of DOS 1, which the drives themselves then use.
/// </summary>
[TestClass]
public sealed class CommodoreDriveKindTests
{
    /// <summary>
    ///  Files are written until the disk is full, read back and deleted, and nothing is ever wrong with the disk.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="blocks">The blocks that it has for files.</param>
    [TestMethod]
    [DataRow("commodore-1571", ".d71", 1328)]
    [DataRow("commodore-1571", ".g71", 1328)]
    [DataRow("commodore-2040", ".d67", 670)]
    [DataRow("commodore-2040", ".g64", 670)]
    public void FilesFillTheDisk(string id, string extension, int blocks)
    {
        IRecoverableVolume volume = Blank(id, extension);
        volume.Name.Should().Be("WORK");
        volume.Space.Should().Be(new VolumeSpace(blocks, blocks, 254, "blocks"));
        byte[] large = Bytes(600 * 254);
        volume = Open(volume.Write("LARGE", large), extension);
        byte[] rest = Bytes((blocks - 600) * 254);
        volume.Invoking(each => each.Write("REST", [.. rest, 1])).Should().Throw<IOException>().WithMessage("*full*");
        volume = Open(volume.Write("REST", rest), extension);
        volume.Space?.Free.Should().Be(0);
        volume.Read("LARGE").Should().Equal(large);
        volume.Read("REST").Should().Equal(rest);
        volume.Map().Sectors.Count(use => use.Files.Count != 0).Should().Be(blocks);

        volume = Open(volume.Delete("LARGE"), extension);
        volume.Space?.Free.Should().Be(600);
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        volume = Open(volume.Recover(deleted), extension);
        volume.Read("LARGE").Should().Equal(large);
    }

    /// <summary>
    ///  DOS 1 has no locks. DOS 2 on a 1571's disk has.
    /// </summary>
    [TestMethod]
    public void OnlyDos1HasNoLocks()
    {
        IRecoverableVolume old = Open(Blank("commodore-2040", ".d67").Write("ONE", [1]), ".d67");
        old.Invoking(volume => volume.SetLocked("ONE", locked: true)).Should().Throw<NotSupportedException>();
        IRecoverableVolume two = Open(Blank("commodore-1571", ".d71").Write("ONE", [1]), ".d71");
        Open(two.SetLocked("ONE", locked: true), ".d71").List()[0].Locked.Should().BeTrue();
    }

    /// <summary>
    ///  The map has the second side's tracks after the first's, and all of its directory track is the system's own.
    /// </summary>
    [TestMethod]
    public void TheMapHasBothSides()
    {
        ISectorVolume volume = Blank("commodore-1571", ".d71");
        SectorMap map = volume.Map();
        map.Sectors.Should().HaveCount(1366);
        map.NameOf(683).Should().Be("track 36, sector 0");
        map.Sectors.Skip(683 + 357).Take(19).Should().OnlyContain(use => use.Kind == SectorKind.Directory);
        map.Sectors.Count(use => use.Kind == SectorKind.Free).Should().Be(1328);

        // A disk that a 1541 formatted has files on one side only.
        byte[] single = [.. NewImage.Create(Kind("commodore"), ".d64", "ONE"), .. new byte[D64Format.Size]];
        IRecoverableVolume first = Open(single, ".d71");
        first.Space?.Total.Should().Be(664);
        first.Map().Sectors.Skip(683).Should().OnlyContain(use => use.Kind == SectorKind.Outside);
        Open(first.Write("HELLO", Bytes(5000)), ".d71").Read("HELLO").Should().Equal(Bytes(5000));
    }

    /// <summary>
    ///  Sectors that a D71's codes mark damaged are named by the disk's tracks.
    /// </summary>
    [TestMethod]
    public void ADamagedSectorOfTheSecondSideIsNamed()
    {
        byte[] codes = [.. Enumerable.Repeat((byte)1, 1366)];
        codes[683] = 5;
        MediaReading reading = MediaRecognizer.Read([.. NewImage.Create(Kind("commodore-1571"), ".d71", "WORK"), .. codes], ".d71")[0];
        reading.Format.Should().Be("D71");
        reading.Notes.Should().ContainSingle().Which.Should().StartWith("Track 36, sector 0 is marked damaged");
    }

    /// <summary>
    ///  The 128 lists a new disk of two sides, loads a file that reaches the second, and saves and validates, after which
    ///  the disk still has nothing wrong with it.
    /// </summary>
    [TestMethod]
    public void The1571UsesTheDisk()
    {
        // The program ends in what nothing reads, long enough to be on both sides.
        byte[] basic = [0x01, 0x1C, 0x0B, 0x1C, 0x0A, 0x00, 0x99, (byte)'4', (byte)'2', 0x00, 0x00, 0x00];
        IRecoverableVolume volume = Blank("commodore-1571", ".g71");
        volume = Open(volume.Write("FILL", Bytes(650 * 254)), ".g71");
        volume = Open(volume.Write("PROG", [.. basic, .. Bytes(20 * 254)], new("PRG")), ".g71");
        byte[] image = volume.Write("NOTES", "HELLO\r"u8);
        volume = Open(image, ".g71");
        volume.Map().Sectors.Skip(683).Should().Contain(use => use.Files.Contains("PROG"));

        C128Machine machine = C128MachineTests.Machine();
        Cbm1571 drive = machine.AddDisk(Cbm1571Tests.Roms());
        CommodoreDisk disk = G64Format.Read(image);
        drive.Drive.Insert(disk, "work.g71", "G71");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "DIRECTORY\r");
        C128TapeTests.WaitForReady(machine);
        string screen = C128TapeTests.Screen(machine);
        screen.Should().Contain("WORK").And.Contain($"{volume.Space?.Free} BLOCKS FREE");
        C128TapeTests.Type(machine, "LOAD\"PROG\",8\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "RUN\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Screen(machine).Should().Contain(" 42");

        C128TapeTests.Type(machine, "NEW\r");
        C128TapeTests.Type(machine, "10 PRINT 5\rSAVE\"MORE\",8\r");
        C128TapeTests.WaitForReady(machine);
        byte[] before = D71Format.Write(disk).Image;
        C128TapeTests.Type(machine, "COLLECT\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Type(machine, "SCNCLR\r");

        // The drive's status is there only once it has followed every file, which READY after COLLECT does not wait for.
        C128TapeTests.Type(machine, "PRINT DS$\r");
        C128TapeTests.WaitForReady(machine);
        C128TapeTests.Screen(machine).Should().Contain("00, OK,00,00");
        byte[] after = D71Format.Write(disk).Image;
        after.Should().Equal(before, "the drive finds the same sectors in use");
        volume = Open(G64Format.Write(disk), ".g71");
        volume.List().Select(file => file.Name).Should().Equal("FILL", "PROG", "NOTES", "MORE");
        volume.Read("FILL").Should().Equal(Bytes(650 * 254));
    }

    /// <summary>
    ///  The 2040 lists a new disk of DOS 1, loads and saves, and validates it with nothing to change. A disk that it
    ///  formatted, on which sectors have no data yet, takes files too.
    /// </summary>
    [TestMethod]
    public void The2040UsesTheDisk()
    {
        byte[] basic = [0x01, 0x04, 0x0B, 0x04, 0x0A, 0x00, 0x99, (byte)'4', (byte)'2', 0x00, 0x00, 0x00];
        IRecoverableVolume volume = Blank("commodore-2040", ".g64");
        volume = Open(volume.Write("PROG", [.. basic, .. Bytes(60 * 254)], new("PRG")), ".g64");
        byte[] image = volume.Write("NOTES", "HELLO\r"u8);
        volume = Open(image, ".g64");

        PetMachine machine = Pet2040DiskTests.Machine();
        CommodoreDisk disk = G64Format.Read(image);
        machine.Disks[0].Drive0.Insert(disk, "work", "G64");
        CommodoreDisk own = CommodoreDisk.Blank();
        machine.Disks[0].Drive1.Insert(own, "own", "G64", changed: true);
        PetMachineTests.RunToReady(machine);
        PetDiskTests.DiskCommand(machine, "I0").Should().Be(" 0 OK 0  0");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "LOAD\"$0\",8");
        string text = string.Join('\n', PetDiskTests.Command(machine, "LIST"));
        text.Should().Contain("\"WORK").And.Contain($"{volume.Space?.Free} BLOCKS FREE");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "LOAD\"0:PROG\",8");
        string.Join('\n', PetDiskTests.Command(machine, "RUN")).Should().Contain(" 42");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "10 PRINT 5");
        PetDiskTests.Command(machine, "SAVE\"0:MORE\",8");
        byte[] before = D67Format.Write(disk).Image;
        PetDiskTests.DiskCommand(machine, "V0", seconds: 120).Should().Be(" 0 OK 0  0");
        D67Format.Write(disk).Image.Should().Equal(before, "the drive finds the same sectors in use");
        Open(G64Format.Write(disk), ".g64").List().Select(file => file.Name).Should().Equal("PROG", "NOTES", "MORE");

        PetDiskTests.DiskCommand(machine, "N1:OWN,RC", seconds: 120).Should().Be(" 0 OK 0  0");
        volume = Open(G64Format.Write(own), ".g64");
        volume.Space?.Free.Should().Be(670);

        // Zeros on a sector that has no data yet give it a block of them.
        RawDisk raw = RawDisk.Open(G64Format.Write(own), ".g64");
        raw.Sectors.Should().HaveCount(690);
        CommodoreDisk zeros = G64Format.Read(raw.WriteSector(raw.Find("1/0"), new byte[256]));
        Unwritten(zeros).Should().Be(Unwritten(own) - 1);

        byte[] added = volume.Write("PROG", [.. basic, .. Bytes(60 * 254)], new("PRG"));
        Open(added, ".g64").List().Should().ContainSingle(file => file.Name == "PROG").Which.Problem.Should().BeNull();
        machine.Disks[0].Drive1.Insert(G64Format.Read(added), "added", "G64");
        machine.RunFor(TimeSpan.FromSeconds(1));
        PetDiskTests.DiskCommand(machine, "I1").Should().Be(" 0 OK 0  0");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "LOAD\"1:PROG\",8");
        string.Join('\n', PetDiskTests.Command(machine, "RUN")).Should().Contain(" 42");
    }

    /// <summary>
    ///  Its own files of a real disk of DOS 1 all read.
    /// </summary>
    [TestMethod]
    public void ARealDiskOfDos1Reads()
    {
        IRecoverableVolume volume = Open(Pet2040DiskTests.DemoImage(), ".g64", isWhole: false);
        volume.FileSystem.Should().Be("Commodore DOS 1");
        volume.Space?.Free.Should().Be(401);
        volume.List().Should().Contain(file => file.Name == "PERFORMANCE TEST" && file.Sectors == 11);
        volume.List().Select(file => file.Problem).Should().OnlyContain(problem => string.IsNullOrEmpty(problem));
    }

    /// <summary>
    ///  A twentieth sector on a track of DOS 2's disk, as a copy protection has, does not make it DOS 1's.
    /// </summary>
    [TestMethod]
    public void AnExtraSectorDoesNotChangeTheDos()
    {
        byte[] image = Blank("commodore-2040", ".d67").Write("OLD", [1]);
        image[(357 * 256) + 2] = (byte)'A';
        CommodoreDisk disk = D67Format.Read(image);
        GcrSectors read = GcrSectors.Read(G64Format.Write(disk));
        read.Layout.Dos.Should().Be(CommodoreDos.Dos2);
        Open(G64Format.Write(disk), ".g64", isWhole: false).FileSystem.Should().Be("Commodore DOS 2");

        // Without a header it is what says so.
        image.AsSpan(357 * 256, 256).Clear();
        GcrSectors.Read(G64Format.Write(D67Format.Read(image))).Layout.Dos.Should().Be(CommodoreDos.Dos1);
    }

    private static int Unwritten(CommodoreDisk disk)
    {
        D64Format.WriteSectors(disk, CommodoreDos.Dos1, out IReadOnlyList<string> unwritten);
        return unwritten.Count;
    }

    private static byte[] Bytes(int count) => [.. Enumerable.Range(0, count).Select(value => (byte)((value * 7) + (value >> 8)))];

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static IRecoverableVolume Blank(string id, string extension) => Open(NewImage.Create(Kind(id), extension, "WORK"), extension);

    // Reads a disk, one that has nothing wrong with it unless it says otherwise.
    private static IRecoverableVolume Open(byte[] image, string extension, bool isWhole = true)
    {
        IRecoverableVolume volume = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject
            .Volumes.Should().ContainSingle().Subject
            .Should().BeAssignableTo<IRecoverableVolume>().Subject;

        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        return volume;
    }
}
