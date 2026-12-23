// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Changes to the files of Commodore disks, which the 1541 itself then uses.
/// </summary>
[TestClass]
public sealed class CommodoreChangeTests
{
    /// <summary>
    ///  A file is written, replaced, renamed, locked and deleted, and each time the disk has what it should and nothing is
    ///  wrong with it.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".d64")]
    [DataRow(".g64")]
    public void FilesChange(string extension)
    {
        IRecoverableVolume volume = Blank(extension);
        int free = volume.Space?.Free ?? 0;
        free.Should().Be(664);
        byte[] program = [0x01, 0x08, .. Enumerable.Range(0, 1000).Select(value => (byte)value)];
        volume = Open(volume.Write("Game", program), extension);
        volume = Open(volume.Write("NOTES", "HELLO\r"u8), extension);
        volume = Open(volume.Write("OWN", [1, 2, 3], new("usr", Locked: true)), extension);
        volume.List().Should().Equal(
            new MediaFile("GAME", "GAME", "PRG", 1002, Address: 0x0801, Sectors: 4, TypeCode: 2),
            new MediaFile("NOTES", "NOTES", "SEQ", 6, Sectors: 1, TypeCode: 1),
            new MediaFile("OWN", "OWN", "USR", 3, Locked: true, Sectors: 1, TypeCode: 3));

        volume.Space?.Free.Should().Be(free - 6);
        volume.Read("game").Should().Equal(program);

        // A file replaced keeps its type, and gives back what it no longer needs.
        volume.Invoking(each => each.Write("NOTES", [1])).Should().Throw<IOException>();
        volume = Open(volume.Write("notes", [1, 2, 3], overwrite: true), extension);
        volume.List()[1].Type.Should().Be("SEQ");
        volume = Open(volume.Write("GAME", [0, 0xC0, 1], overwrite: true), extension);
        volume.List()[0].Should().Be(new MediaFile("GAME", "GAME", "PRG", 3, Address: 0xC000, Sectors: 1, TypeCode: 2));
        volume.Space?.Free.Should().Be(free - 3);

        volume.Invoking(each => each.Delete("OWN")).Should().Throw<IOException>().WithMessage("*locked*");
        volume.Invoking(each => each.Rename("GAME", "notes")).Should().Throw<IOException>().WithMessage("*already has*");
        volume = Open(volume.SetLocked("OWN", locked: false), extension);
        volume = Open(volume.Rename("OWN", "My Own (2)/A"), extension);
        volume.List()[2].Path.Should().Be("MY OWN (2)/A");
        volume.Export("MY OWN (2)/A").Name.Should().Be("MY OWN (2)%2FA.usr");
        foreach (string path in volume.List().Select(file => file.Path))
        {
            volume = Open(volume.Delete(path), extension);
        }

        volume.List().Should().BeEmpty();
        volume.Space?.Free.Should().Be(free);
    }

    /// <summary>
    ///  Names and contents that the DOS does not take are refused, and a full disk and directory are said to be so.
    /// </summary>
    [TestMethod]
    public void WhatTheDosDoesNotTakeIsRefused()
    {
        IRecoverableVolume volume = Blank(".d64");
        string[] names = ["", "$", "@A", "A,B", "A:B", "A*", "A?", "A=B", "A\"", "12345678901234567", "A\u00A0"];
        foreach (string name in names)
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>(name);
            string fitted = volume.FitName(name);
            Open(volume.Write(fitted, [1]), ".d64").List().Should().ContainSingle().Which.Path.Should().Be(fitted);
        }

        volume.FitName(new string('\u30A2', 20)).Should().Be("A");
        volume.FitName("a:long file name.txt", 2).Should().Be("A.LONG FILE2.TXT");
        volume.Invoking(each => each.Write("A", [])).Should().Throw<ArgumentException>().WithMessage("*at least a byte*");
        volume.Invoking(each => each.Write("A", [1], new("REL"))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A", [1], new(Address: 0x0801))).Should().Throw<ArgumentException>();

        byte[] all = new byte[664 * 254];
        volume.Invoking(each => each.Write("A", new byte[all.Length + 1])).Should().Throw<IOException>().WithMessage("*665 blocks*");
        IRecoverableVolume full = Open(volume.Write("A", all), ".d64");
        full.Space?.Free.Should().Be(0);
        full.Read("A").Should().Equal(all);

        // A file's own sectors are there for what replaces it.
        Open(full.Write("A", all, overwrite: true), ".d64").Space?.Free.Should().Be(0);

        for (int index = 0; index < 144; index++)
        {
            volume = Open(volume.Write($"F{index}", [1]), ".d64");
        }

        volume.Invoking(each => each.Write("ONE MORE", [1])).Should().Throw<IOException>().WithMessage("*directory is full*");
    }

    /// <summary>
    ///  Copies' names give back every shifted character, also those that have capitals of their own here.
    /// </summary>
    [TestMethod]
    public void CopiesKeepShiftedNames()
    {
        const string Name = "A\u00B5\u00E1\u00FF";
        string copy = Open(Blank(".d64").Write(Name, [1], new("PRG")), ".d64").Export(Name).Name;
        HostFile.ParseCommodoreName(copy).Should().Be((Name, "PRG"));
        HostFile.ParseCommodoreName("game.v1").Should().Be(("GAME.V1", (string?)null));
        Blank(".d64").FitName($"{Name}:").Should().Be($"{Name}.");
    }

    /// <summary>
    ///  A sector that was cut short by the next one is not written over it, though nothing but zeros is there.
    /// </summary>
    [TestMethod]
    public void ANeighbourOnTheTrackIsNotWrittenOver()
    {
        CommodoreDisk disk = CbmDosDisk.Format("WORK", "RC").ToDisk();
        byte[] track = disk.Track(0).ToArray();

        // Takes 100 bytes out of the first sector's data, so that the second's header comes that much sooner.
        byte[] shorter = [.. track.AsSpan(0, 100), .. track.AsSpan(200)];
        disk.SetTrack(0, shorter, shorter.Length * 8, 3);
        IRecoverableVolume volume = Open(G64Format.Write(disk), ".g64");
        volume.Invoking(each => each.WriteSector(0, [1, .. new byte[255]])).Should().Throw<InvalidDataException>();
        Read(volume.WriteSector(1, [1, .. new byte[255]]), ".g64").ReadSector(1)[0].Should().Be(1);
    }

    /// <summary>
    ///  Shifted characters in a name, which are graphics, copy from one disk to another as they are.
    /// </summary>
    [TestMethod]
    public void ShiftedNamesCopy()
    {
        byte[] image = Blank(".d64").Write("ABC", [1]);
        MediaExplorerFixtures.D64Sector(image, 18, 1)[5] = 0xC1;
        MediaFile file = Open(image, ".d64").List()[0];
        file.Name.Should().Be("\u00C1BC");
        IRecoverableVolume other = Blank(".d64");
        other.FitName(file.Name).Should().Be(file.Name);
        Open(other.Write(file.Name, [1]), ".d64").List()[0].Name.Should().Be(file.Name);
    }

    /// <summary>
    ///  A D64's error codes stay, a sector they mark damaged is never taken, and a file that has one is damaged.
    /// </summary>
    [TestMethod]
    public void DamagedSectorsAreNotTaken()
    {
        byte[] codes = new byte[683];
        codes.AsSpan().Fill(1);

        // Track 17, sector 0, which a new disk's first file takes.
        int first = CbmDosDisk.IndexOf(17, 0);
        codes[first] = 5;
        byte[] image = [.. NewImage.Create(Kind, ".d64", "WORK"), .. codes];
        IRecoverableVolume volume = Open(image, ".d64");
        byte[] changed = volume.Write("A", new byte[600]);
        changed.AsSpan(174848).SequenceEqual(codes).Should().BeTrue();
        volume = Open(changed, ".d64");
        volume.Map().Sectors[first].Files.Should().BeEmpty();
        codes[CbmDosDisk.IndexOf(17, 1)] = 5;
        MediaFile file = Read([.. changed.AsSpan(0, 174848), .. codes], ".d64").List()[0];
        file.Problem.Should().Contain("did not read");
    }

    /// <summary>
    ///  Changing a G64 changes the tracks that it must and leaves the rest of the image byte for byte.
    /// </summary>
    [TestMethod]
    public void OtherTracksOfAG64StayAsTheyWere()
    {
        CommodoreDisk disk = CbmDosDisk.Format("WORK", "RC").ToDisk();

        // Track 1 as a protection could leave it, and a half-track.
        byte[] odd = [.. Enumerable.Range(0, 7000).Select(value => (byte)(value * 7))];
        disk.SetTrack(0, odd, odd.Length * 8, 2);
        disk.SetTrack(3, odd, odd.Length * 8, 1);
        byte[] image = G64Format.Write(disk);
        byte[] changed = Open(image, ".g64").Write("A", [1, 2, 3]);
        changed.Should().HaveSameCount(image);
        CommodoreDisk after = G64Format.Read(changed);
        int[] differ =
        [
            .. Enumerable.Range(0, CommodoreDisk.Positions)
                .Where(position => after.BitCount(position) != 0 && !after.Track(position).SequenceEqual(disk.Track(position)))
        ];

        // Tracks 17 and 18.
        differ.Should().Equal(32, 34);
        IRecoverableVolume volume = Open(changed, ".g64");
        volume.Read("A").Should().Equal(1, 2, 3);

        // A sector that is not there is not written.
        volume.Invoking(each => each.WriteSector(0, new byte[256])).Should().NotThrow("nothing changes in it");
        volume.Invoking(each => each.WriteSector(0, [1, .. new byte[255]])).Should().Throw<InvalidDataException>().WithMessage("Track 1, sector 0*");
    }

    /// <summary>
    ///  The map has each track's own count of sectors.
    /// </summary>
    [TestMethod]
    public void TheMapHasEachTracksSectors()
    {
        IRecoverableVolume volume = Open(Blank(".d64").Write("A", new byte[300]), ".d64");
        SectorMap map = volume.Map();
        (map.Sectors.Count, map.Tracks, map.PerTrack).Should().Be((683, 35, 21));
        int header = CbmDosDisk.IndexOf(18, 0);
        map.Sectors[header].Kind.Should().Be(SectorKind.Directory);
        map.NameOf(header).Should().Be("track 18, sector 0");
        map.NameOf(682).Should().Be("track 35, sector 16");
        map.PlaceOf(682).Should().Be((34, 16));
        map.IndexOf(34, 16).Should().Be(682);
        map.IndexOf(34, 17).Should().Be(-1);
        map.IndexOf(35, 0).Should().Be(-1);
        for (int index = 0; index < 683; index++)
        {
            (int track, int place) = map.PlaceOf(index);
            map.IndexOf(track, place).Should().Be(index);
        }

        map.Sectors.Count(use => use.Files.Count != 0).Should().Be(2);
        map.Sectors.Count(use => use.Kind == SectorKind.Directory).Should().Be(19);
        map.Sectors.Count(use => use.Kind == SectorKind.Free).Should().Be(volume.Space?.Free);
        volume.ReadSector(header)[0].Should().Be(18);
        byte[] changed = volume.ReadSector(header);
        changed[0x90] = (byte)'X';
        Open(volume.WriteSector(header, changed), ".d64").Name.Should().Be("XORK");
    }

    /// <summary>
    ///  What the table of free sectors has wrong is found and repaired, and a file that shares a sector gets its own.
    /// </summary>
    [TestMethod]
    public void FaultsAreRepaired()
    {
        byte[] image = Open(Blank(".d64").Write("A", [1, 2, 3]), ".d64").Write("B", [4, 5, 6]);
        IRecoverableVolume volume = Open(image, ".d64");
        volume = Read(volume.Mark([0, 1], free: false), ".d64");
        VolumeFault lost = VolumeCheck.Check(volume).Should().ContainSingle().Subject;
        lost.Repair?.Kind.Should().Be(VolumeRepairKind.MarkFree);
        volume = Open(volume.Mark([0, 1], free: true), ".d64");
        int first = CbmDosDisk.IndexOf(17, 0);
        volume = Read(volume.Mark([first], free: true), ".d64");
        VolumeCheck.Check(volume).Should().ContainSingle().Which.Repair?.Kind.Should().Be(VolumeRepairKind.MarkUsed);

        // B's entry leads to A's sector.
        (byte Track, byte Sector) own = (MediaExplorerFixtures.D64Sector(image, 18, 1)[3], MediaExplorerFixtures.D64Sector(image, 18, 1)[4]);
        (MediaExplorerFixtures.D64Sector(image, 18, 1)[35], MediaExplorerFixtures.D64Sector(image, 18, 1)[36]) = own;
        volume = Read(image, ".d64");
        VolumeCheck.Check(volume)[0].Repair.Should().Be(new VolumeRepair("Give B Its Own Copy", VolumeRepairKind.Separate, "B"));
        volume = Read(volume.Separate("B"), ".d64");
        volume.Read("A").Should().Equal(1, 2, 3);
        volume.Read("B").Should().Equal(1, 2, 3);
        volume.Map().Sectors.Should().OnlyContain(use => use.Files.Count < 2);

        // One with nothing in it has no copy to make.
        byte[] empty = [.. image];
        MediaExplorerFixtures.D64Sector(empty, own.Track, own.Sector)[1] = 1;
        Read(empty, ".d64").CanSeparate("B").Should().BeFalse();

        // Deleting one leaves what the other has.
        volume = Open(Read(image, ".d64").Delete("B"), ".d64", isWhole: false);
        volume.Read("A").Should().Equal(1, 2, 3);
        volume.Map().Sectors[first].Kind.Should().Be(SectorKind.Used);
    }

    /// <summary>
    ///  A deleted file comes back with a type that its contents look like, unless its sectors are another's.
    /// </summary>
    [TestMethod]
    public void DeletedFilesComeBack()
    {
        byte[] program = [0x01, 0x08, .. new byte[600]];
        IRecoverableVolume volume = Open(Blank(".d64").Write("GAME", program), ".d64");
        volume = Open(volume.Write("TEXT", "HELLO"u8), ".d64");
        volume = Open(volume.Delete("GAME"), ".d64");
        volume = Open(volume.Delete("TEXT"), ".d64");
        IReadOnlyList<DeletedFile> deleted = volume.Deleted();
        deleted.Select(file => (file.Path, file.Type, file.Length, file.Sectors)).Should().Equal(("GAME", "PRG", 602, 3), ("TEXT", "SEQ", 5, 1));
        deleted.Should().AllSatisfy(file => file.Doubt.Should().Contain("type"));
        volume = Open(volume.Recover(deleted[0]), ".d64");
        volume.Read("GAME").Should().Equal(program);
        volume = Open(volume.Recover(volume.Deleted().Should().ContainSingle().Subject, "BACK"), ".d64");
        volume.Read("BACK").Should().Equal("HELLO"u8.ToArray());

        // A new file takes the first deleted one's entry and sectors.
        volume = Open(Open(volume.Delete("GAME"), ".d64").Write("NEW", [1]), ".d64");
        volume.Deleted().Should().BeEmpty();
    }

    /// <summary>
    ///  A file that GEOS gave an icon is not deleted or replaced, and one that was never closed only loses its entry.
    /// </summary>
    [TestMethod]
    public void OtherSystemsFilesAreKept()
    {
        byte[] image = Open(Blank(".d64").Write("A", [1, 2, 3]), ".d64").Write("B", [4, 5, 6]);
        Span<byte> entries = MediaExplorerFixtures.D64Sector(image, 18, 1);
        (entries[0x15], entries[0x16], entries[0x18]) = (17, 5, 2);
        entries[32 + 2] = 0x02;
        IRecoverableVolume volume = Read(image, ".d64");
        volume.Invoking(each => each.Delete("A")).Should().Throw<NotSupportedException>().WithMessage("*GEOS*");
        volume.Invoking(each => each.Write("A", [1], overwrite: true)).Should().Throw<NotSupportedException>();
        Read(volume.Rename("A", "C"), ".d64").Read("C").Should().Equal(1, 2, 3);
        int free = volume.Space?.Free ?? 0;
        Read(volume.Delete("B"), ".d64").Space?.Free.Should().Be(free);
    }

    /// <summary>
    ///  A deleted entry that is listed and counts no blocks is a line of the directory, not a file with the header's
    ///  sector, and goes without freeing anything.
    /// </summary>
    [TestMethod]
    public void LinesOfTheDirectoryHaveNoSectors()
    {
        byte[] image = Open(Blank(".d64").Write("A", [1, 2, 3]), ".d64").Write("-------", [4]);
        Span<byte> entry = MediaExplorerFixtures.D64Sector(image, 18, 1)[32..];
        image = Read(image, ".d64").Mark([CbmDosDisk.IndexOf(entry[3], entry[4])], free: true);
        entry = MediaExplorerFixtures.D64Sector(image, 18, 1)[32..];
        (entry[2], entry[3], entry[4], entry[0x1E]) = (0xC0, 18, 0, 0);
        IRecoverableVolume volume = Open(image, ".d64");
        volume.List()[1].Should().Be(new MediaFile("-------", "-------", "DEL", 0, Locked: true, Sectors: 0, TypeCode: 0));
        int free = volume.Space?.Free ?? 0;
        volume = Open(volume.SetLocked("-------", locked: false), ".d64");
        volume = Open(volume.Delete("-------"), ".d64");
        volume.Space?.Free.Should().Be(free);
        volume.List().Should().ContainSingle();

        // One that led off the disk is nothing to recover, and does not stop the others.
        image = volume.Delete("A");
        entry = MediaExplorerFixtures.D64Sector(image, 18, 1)[32..];
        (entry[3], entry[4]) = (40, 0);
        Open(image, ".d64").Deleted().Should().ContainSingle().Which.Path.Should().Be("A");
    }

    /// <summary>
    ///  The 1541 loads, reads and scratches what is written here, finds its own table of what is free the same when it
    ///  makes one from the files, and has back what it scratched.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".d64")]
    [DataRow(".g64")]
    public void TheDriveUsesWhatIsWritten(string extension)
    {
        IRecoverableVolume volume = Blank(extension);
        ConvertedFile program = TextConversion.FromLocal(
            volume.FileSystem,
            "show.bas",
            "10 OPEN 2,8,2,\"NOTES,S,R\"\n20 GET#2,A$:PRINT A$;:IF ST=0 THEN 20\n30 CLOSE 2:PRINT \"END\"\n"u8.ToArray())
            ?? throw new InvalidOperationException();

        program.Problem.Should().BeNull();
        volume = Open(volume.Write("FILLER", new byte[5000]), extension);
        volume = Open(volume.Write(program.Name.ToUpperInvariant(), program.Contents, new(program.Type)), extension);
        string text = string.Concat(Enumerable.Range(0, 60).Select(line => $"LINE {line}\r"));
        volume = Open(volume.Write("NOTES", System.Text.Encoding.ASCII.GetBytes(text), new("SEQ")), extension);
        volume = Open(volume.Write("KEEP", [1, 2, 3], new(Locked: true)), extension);
        volume = Open(volume.Delete("FILLER"), extension);
        volume = Open(volume.Write("LONG", new byte[3000]), extension);
        byte[] image = volume.Write("NOTES", System.Text.Encoding.ASCII.GetBytes($"{text}DONE\r"), overwrite: true);
        volume = Open(image, extension);

        (C64Machine machine, Cbm1541 drive) = C64DiskTests.Machine();
        CommodoreDisk disk = extension == ".d64" ? D64Format.Read(image) : G64Format.Read(image);
        drive.Drive.Insert(disk, $"work{extension}", extension == ".d64" ? "D64" : "G64");
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "LOAD\"SHOW\",8\r");
        C64DiskTests.WaitForReady(machine);
        C64MachineTests.Type(machine, "RUN\r");
        C64DiskTests.WaitForReady(machine);
        string screen = C64DiskTests.Screen(machine);
        screen.Should().Contain("LINE 59").And.Contain("DONE").And.Contain("END");

        // The drive's VALIDATE makes the table again from the files.
        byte[] before = D64Format.Write(disk).Image;
        C64DiskTests.Command(machine, "V0").Should().Contain("RESULT 0 OK");
        D64Format.Write(disk).Image.AsSpan().SequenceEqual(before).Should().BeTrue("the drive finds the same sectors in use");
        C64DiskTests.Command(machine, "S0:KEEP").Should().Contain("RESULT 1 FILES SCRATCHED");
        C64DiskTests.Command(machine, "S0:LONG").Should().Contain("RESULT 1 FILES SCRATCHED");

        volume = Open(G64Format.Write(disk), ".g64");
        volume.List().Select(file => file.Name).Should().Equal("SHOW", "NOTES", "KEEP");
        DeletedFile deleted = volume.Deleted().Should().ContainSingle(file => file.Path == "LONG").Subject;
        volume = Open(volume.Recover(deleted), ".g64");
        volume.Read("LONG").Should().Equal(new byte[3000]);
    }

    /// <summary>
    ///  A relative file that the 1541 makes is renamed, deleted with its side sectors, and recovered, and the drive then
    ///  finds its records.
    /// </summary>
    [TestMethod]
    public void RelativeFilesAreKeptWhole()
    {
        (C64Machine machine, Cbm1541 drive) = C64DiskTests.Machine();
        CommodoreDisk disk = G64Format.Read(NewImage.Create(Kind, ".g64", "WORK"));
        drive.Drive.Insert(disk, "work.g64", "G64");
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "NEW\r10 OPEN 15,8,15:OPEN 2,8,2,\"REC,L,\"+CHR$(50)\r20 FOR I=1 TO 20:PRINT#15,\"P\"+CHR$(98)+CHR$(I)+CHR$(0)+CHR$(1)\r");
        C64MachineTests.Type(machine, "30 PRINT#2,\"RECORD\";I:NEXT:CLOSE 2:CLOSE 15\rRUN\r");
        C64DiskTests.WaitForReady(machine);

        IRecoverableVolume volume = Open(G64Format.Write(disk), ".g64");
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        file.Problem.Should().BeNull();
        file.Type.Should().Be("REL");
        int free = volume.Space?.Free ?? 0;
        volume.Map().Sectors.Count(use => use.Files.Count != 0).Should().Be(664 - free);
        volume.Invoking(each => each.Write("REC", [1], overwrite: true)).Should().Throw<NotSupportedException>().WithMessage("*relative*");
        volume = Open(volume.Rename("REC", "CARDS"), ".g64");
        volume = Open(volume.Delete("CARDS"), ".g64");
        volume.Space?.Free.Should().Be(664);
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        deleted.Doubt.Should().BeNull();
        deleted.Type.Should().Be("REL");
        byte[] image = volume.Recover(deleted);
        Open(image, ".g64").Space?.Free.Should().Be(free);

        drive.Drive.Insert(G64Format.Read(image), "again.g64", "G64");
        machine.RunFor(TimeSpan.FromSeconds(1));
        C64MachineTests.Type(machine, "NEW\r10 OPEN 15,8,15,\"I0\":OPEN 2,8,2,\"CARDS\"\r20 PRINT#15,\"P\"+CHR$(98)+CHR$(17)+CHR$(0)+CHR$(1)\r");
        C64MachineTests.Type(machine, "30 INPUT#2,A$:PRINT \"GOT \";A$:CLOSE 2:CLOSE 15\rRUN\r");
        C64DiskTests.WaitForReady(machine);
        C64DiskTests.Screen(machine).Should().Contain("GOT RECORD 17");
    }

    private static NewImageKind Kind => NewImage.Kinds.First(kind => kind.Id == "commodore");

    private static IRecoverableVolume Blank(string extension) => Open(NewImage.Create(Kind, extension, "WORK"), extension);

    private static IRecoverableVolume Read(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject
            .Volumes.Should().ContainSingle().Subject
            .Should().BeAssignableTo<IRecoverableVolume>().Subject;

    // Reads a disk that has nothing wrong with it.
    private static IRecoverableVolume Open(byte[] image, string extension, bool isWhole = true)
    {
        IRecoverableVolume volume = Read(image, extension);
        if (isWhole) { VolumeCheck.Check(volume).Should().BeEmpty(); }
        return volume;
    }
}
