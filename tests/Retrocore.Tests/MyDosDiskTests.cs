// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of MyDOS's disks: their sizes, their directories, and the files on them.
/// </summary>
[TestClass]
public sealed class MyDosDiskTests
{
    /// <summary>
    ///  A formatted disk's table says what the one that MyDOS 4.53 formats on an emulated Atari 800 does.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <param name="size">Their size.</param>
    /// <param name="kind">The table's first byte.</param>
    /// <param name="total">How many sectors files can have.</param>
    /// <param name="first">The table's first sector.</param>
    [TestMethod]
    [DataRow(720, 128, 2, 708, 360)]
    [DataRow(900, 128, 2, 888, 360)]
    [DataRow(943, 128, 2, 931, 360)]
    [DataRow(944, 128, 3, 931, 359)]
    [DataRow(1024, 128, 3, 1011, 359)]
    [DataRow(1040, 128, 3, 1027, 359)]
    [DataRow(5000, 128, 5, 4983, 355)]
    [DataRow(512, 256, 2, 500, 360)]
    [DataRow(720, 256, 2, 708, 360)]
    [DataRow(1023, 256, 2, 1011, 360)]
    [DataRow(1024, 256, 3, 1012, 360)]
    [DataRow(1440, 256, 3, 1428, 360)]
    [DataRow(1967, 256, 3, 1955, 360)]
    [DataRow(1968, 256, 4, 1955, 359)]
    [DataRow(65535, 256, 0x23, 65491, 328)]
    public void TheTableIsMyDoss(int sectors, int size, int kind, int total, int first)
    {
        AtariDosDisk disk = AtariDosDisk.Format(AtariDisk.Create(sectors, size), myDos: true);
        byte[] table = new byte[size];
        disk.Disk.ReadSector(AtariDosDisk.TableSector, table);
        table[..5].Should().Equal([(byte)kind, (byte)total, (byte)(total >> 8), (byte)total, (byte)(total >> 8)]);
        table[10].Should().Be(0x0F, "files have sectors from 4");

        AtariDosDisk again = AtariDosDisk.Read(AtariDisk.Load(disk.Disk.ToAtr())) ?? throw new AssertFailedException("It does not read.");
        (again.IsMyDos, again.Total, again.FreeSectors, again.FirstTableSector).Should().Be((true, total, total, first));
        again.SaysFree(sectors).Should().BeTrue("MyDOS uses the last sector");
        again.SaysFree(first).Should().BeFalse();
        again.SaysFree(first - 1).Should().BeTrue();
    }

    /// <summary>
    ///  Files and directories go on every kind of new disk, read back, and leave it as it was when they are deleted.
    /// </summary>
    /// <param name="kind">The kind.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="total">How many sectors files can have.</param>
    /// <param name="flags">The flags of a file.</param>
    [TestMethod]
    [DataRow("mydos", ".atr", 708, 0x42)]
    [DataRow("mydos", ".xfd", 708, 0x42)]
    [DataRow("mydos-enhanced", ".atr", 1027, 0x46)]
    [DataRow("mydos-enhanced", ".xfd", 1027, 0x46)]
    [DataRow("mydos-double", ".atr", 708, 0x42)]
    [DataRow("mydos-360", ".atr", 1428, 0x46)]
    [DataRow("mydos-720", ".atr", 2867, 0x46)]
    public void FilesGoInDirectories(string kind, string extension, int total, int flags)
    {
        MyDosFiles volume = Open(New(kind, extension), extension);
        (volume.FileSystem, volume.Space?.Total, volume.Space?.Free).Should().Be(("MyDOS", total, total));
        volume.List().Should().BeEmpty();

        byte[] large = [.. Enumerable.Range(0, 60_000).Select(value => (byte)(value * 7 / 3))];
        volume = Open(volume.Write("FIRST.DAT", large[..1000]), extension);
        volume = Open(volume.MakeDirectory("GAMES"), extension);
        volume = Open(volume.MakeDirectory("games/OLD"), extension);
        volume = Open(volume.Write("GAMES/OLD/LARGE.DAT", large), extension);
        volume = Open(volume.Write("GAMES/first.dat", large[..10]), extension);

        volume.Problems.Should().BeEmpty();
        volume.List().Select(file => (file.Path, file.IsDirectory)).Should().Equal(("FIRST.DAT", false), ("GAMES", true));
        volume.List("GAMES").Select(file => (file.Path, file.Name)).Should().Equal(("GAMES/OLD", "OLD"), ("GAMES/FIRST.DAT", "FIRST.DAT"));
        volume.List("/games/old/").Select(file => file.Path).Should().Equal("GAMES/OLD/LARGE.DAT");
        volume.Read("GAMES/OLD/LARGE.DAT").Should().Equal(large);
        volume.Read("GAMES/FIRST.DAT").Should().Equal(large[..10]);

        // The first directory is after the disk's own, with its entries' flags.
        volume.ReadSector(361 - 1)[16..21].Should().Equal([0x10, 8, 0, 369 & 0xFF, 369 >> 8]);
        volume.ReadSector(369 - 1)[16].Should().Be((byte)flags);
        VolumeCheck.Check(volume).Should().BeEmpty();
        SectorMap map = volume.Map();
        map.Sectors.Count(sector => sector.Kind == SectorKind.Free).Should().Be(volume.Space?.Free);
        map.Sectors.Count(sector => sector.Files.Contains("GAMES/OLD")).Should().Be(8);
        map.Sectors[361 - 1].Kind.Should().Be(SectorKind.Directory);

        volume = Open(volume.Rename("GAMES/OLD", "NEWER"), extension);
        volume = Open(volume.Write("GAMES/NEWER/LARGE.DAT", large[..500], overwrite: true), extension);
        volume.Read("GAMES/NEWER/LARGE.DAT").Should().Equal(large[..500]);
        volume = Open(volume.Delete("GAMES/NEWER/LARGE.DAT"), extension);
        volume.Deleted().Select(file => (file.Path, file.Name, file.Length)).Should().Equal(("GAMES/NEWER/LARGE.DAT", "LARGE.DAT", 500));
        MyDosFiles recovered = Open(volume.Recover(volume.Deleted()[0], "BACK.DAT"), extension);
        recovered.Read("GAMES/NEWER/BACK.DAT").Should().Equal(large[..500]);
        volume = Open(volume.Delete("GAMES/NEWER"), extension);
        volume = Open(volume.Delete("GAMES/FIRST.DAT"), extension);
        volume = Open(volume.Delete("GAMES"), extension);
        volume = Open(volume.Delete("FIRST.DAT"), extension);
        volume.Space?.Free.Should().Be(total);
    }

    /// <summary>
    ///  A hard disk's files go past sector 1,023, and its last sectors.
    /// </summary>
    [TestMethod]
    public void AHardDiskFills()
    {
        MyDosFiles volume = Open(NewImage.Create(Kind("mydos-hd"), ".atr", kilobytes: 1024));
        volume.Space?.Total.Should().Be(4096 - 3 - 8 - 3);
        byte[] large = [.. Enumerable.Range(0, 253 * 2000).Select(value => (byte)(value >> 5))];
        volume = Open(volume.Write("ONE.DAT", large));
        volume = Open(volume.Write("TWO.DAT", large));
        FluentActions.Invoking(() => volume.Write("THREE.DAT", large)).Should().Throw<IOException>().WithMessage("*disk is full*");
        volume = Open(volume.Write("REST.DAT", new byte[253 * 82]));
        volume.Space?.Free.Should().Be(0);
        volume.Read("TWO.DAT").Should().Equal(large);
        FluentActions.Invoking(() => volume.MakeDirectory("NONE")).Should().Throw<IOException>().WithMessage("*in a row*");
        VolumeCheck.Check(volume).Should().BeEmpty();

        // With only low sectors free, a directory goes there.
        volume = Open(volume.Delete("ONE.DAT"));
        volume = Open(volume.Write("LATE.DAT", new byte[253 * 1990]));
        volume = Open(volume.Delete("LATE.DAT"));
        Open(volume.MakeDirectory("SOME")).List("SOME").Should().BeEmpty();

        // The least that is offered, and the most that MyDOS takes.
        Open(NewImage.Create(Kind("mydos-hd"), ".atr", kilobytes: 128)).Space?.Free.Should().Be(512 - 12);
        MyDosFiles largest = Open(NewImage.Create(Kind("mydos-hd"), ".atr"));
        largest = Open(largest.Write("FILE", new byte[100_000]));
        largest.Read("FILE").Should().HaveCount(100_000);
        largest.Map().Sectors.Should().HaveCount(65535 / 4 * 4);
    }

    /// <summary>
    ///  Changes that MyDOS would refuse are refused.
    /// </summary>
    [TestMethod]
    public void WhatIsRefused()
    {
        MyDosFiles volume = Open(New("mydos-360"));
        volume = Open(volume.MakeDirectory("A"));
        volume = Open(volume.Write("A/B", [1]));
        volume = Open(volume.Write("C", [1]));
        FluentActions.Invoking(() => volume.Delete("A")).Should().Throw<IOException>().WithMessage("*has files*");
        FluentActions.Invoking(() => volume.Write("A", [1], overwrite: true)).Should().Throw<IOException>();
        FluentActions.Invoking(() => volume.Read("A")).Should().Throw<InvalidDataException>().WithMessage("*is a directory*");
        FluentActions.Invoking(() => volume.Write("NONE/B", [1])).Should().Throw<FileNotFoundException>();
        FluentActions.Invoking(() => volume.Write("C/B", [1])).Should().Throw<FileNotFoundException>();
        FluentActions.Invoking(() => volume.List("C")).Should().Throw<FileNotFoundException>();
        FluentActions.Invoking(() => volume.MakeDirectory("C")).Should().Throw<IOException>();
        FluentActions.Invoking(() => volume.MakeDirectory("1ST")).Should().Throw<ArgumentException>();
        volume = Open(volume.SetLocked("A", locked: true));
        FluentActions.Invoking(() => volume.Rename("A", "D")).Should().Throw<IOException>().WithMessage("*locked*");

        // Atari's DOS does not know MyDOS's disks.
        MediaRecognizer.Read(NewImage.Create(Kind("atari"), ".atr"), ".atr")[0].Volumes[0].Should().NotBeAssignableTo<IDirectoryVolume>();
    }

    /// <summary>
    ///  A directory has 64 files, and another has as many more.
    /// </summary>
    [TestMethod]
    public void ADirectoryFills()
    {
        MyDosFiles volume = Open(New("mydos-360"));
        volume = Open(volume.MakeDirectory("MORE"));
        for (int file = 0; file < 64; file++) { volume = Open(volume.Write($"MORE/F{file}", [(byte)file])); }
        FluentActions.Invoking(() => volume.Write("MORE/LAST", [1])).Should().Throw<IOException>().WithMessage("*directory is full*");
        volume = Open(volume.Write("LAST", [1]));
        volume.List("MORE").Should().HaveCount(64);
        volume.Read("MORE/F63").Should().Equal([63]);
    }

    /// <summary>
    ///  A directory that MyDOS makes on a disk of Atari's DOS makes it one of MyDOS's, and one that its own entry is in
    ///  reads once.
    /// </summary>
    [TestMethod]
    public void ADirectoryOnAnAtariDisk()
    {
        AtariDisk disk = AtariDosDisk.Format(AtariDisk.Create()).Disk;
        byte[] entry = [0x10, 8, 0, 369 & 0xFF, 369 >> 8, .. "LOOP       "u8, .. new byte[112]];
        disk.WriteSector(361, entry);
        disk.WriteSector(369, entry);
        IMediaVolume volume = MediaRecognizer.Read(disk.ToAtr(), ".atr")[0].Volumes[0];
        (volume.FileSystem, volume.Space?.Total).Should().Be(("MyDOS", 707));
        volume.List("LOOP").Select(file => file.Path).Should().Equal("LOOP/LOOP");
        volume.List("LOOP/LOOP").Should().BeEmpty();

        // A 1050's disk with sector 720 for files too, as one that MyDOS's authors sent out is.
        AtariDisk enhanced = AtariDosDisk.Format(AtariDisk.Create(1040)).Disk;
        byte[] table = new byte[128];
        enhanced.ReadSector(360, table);
        table[1]++;
        enhanced.WriteSector(360, table);
        AtariDosDisk read = AtariDosDisk.Read(enhanced) ?? throw new AssertFailedException("It does not read.");
        (read.IsEnhanced, read.Total, read.IsForFiles(720)).Should().Be((true, 1011, true));
    }

    /// <summary>
    ///  A DOS 2.5 disk with a directory has it in the sectors that MyDOS uses of one, and files past them.
    /// </summary>
    [TestMethod]
    public void ADirectoryOnAnEnhancedDisk()
    {
        AtariFiles flat = MediaRecognizer.Read(New("atari-enhanced"), ".atr")[0].Volumes[0].Should().BeOfType<AtariFiles>().Subject;
        AtariDisk disk = AtariDisk.Load(flat.Write("LARGE", new byte[125 * 700]));
        disk.WriteSector(361, [.. Sector(disk, 361)[..16], 0x10, 8, 0, 377 & 0xFF, 377 >> 8, .. "SUB        "u8, .. new byte[96]]);

        // LARGE has that place, so the two share sectors, and nothing is changed until that is put right.
        VolumeCheck.Check(Open(disk.ToAtr())).Should().NotBeEmpty();

        AtariDosDisk dos = AtariDosDisk.Format(AtariDisk.Create(1040));
        dos.Disk.WriteSector(361, [0x10, 8, 0, 377 & 0xFF, 377 >> 8, .. "SUB        "u8, .. new byte[112]]);
        dos.Mark(Enumerable.Range(377, 8), free: false);
        MyDosFiles volume = Open(dos.Disk.ToAtr());
        volume = Open(volume.Write("SUB/LARGE", new byte[125 * 800]));
        volume = Open(volume.Write("SMALL", [1]));
        volume.Space?.Free.Should().Be(1010 - 8 - 801);

        // The free sectors are all past 719.
        FluentActions.Invoking(() => volume.MakeDirectory("SUB/IN")).Should().Throw<IOException>().WithMessage("*in a row*");
        volume.Read("SUB/LARGE").Should().HaveCount(125 * 800);
        volume.Space?.Total.Should().Be(1010);
        VolumeCheck.Check(volume).Should().BeEmpty();
        FluentActions.Invoking(() => volume.Delete("SUB")).Should().Throw<IOException>();
    }

    /// <summary>
    ///  A disk formatted to fewer sectors than its image has keeps to those, and one of 1,024 sectors has no table of DOS
    ///  2.5's.
    /// </summary>
    [TestMethod]
    public void SectorsPastTheTableAreNotUsed()
    {
        AtariDisk small = AtariDosDisk.Format(AtariDisk.Create(1023, 256), myDos: true).Disk;
        byte[] image = small.ToAtr();
        int paragraphs = (image.Length - 16 + (417 * 256)) / 16;
        (image[2], image[3], image[6]) = ((byte)paragraphs, (byte)(paragraphs >> 8), (byte)(paragraphs >> 16));
        MyDosFiles volume = Open([.. image, .. new byte[417 * 256]]);
        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.Map().Sectors[1100].Kind.Should().Be(SectorKind.Outside);
        FluentActions.Invoking(() => volume.Write("LARGE", new byte[253 * 1012])).Should().Throw<IOException>();

        // Another size of sector that comes to the same number of bytes is not the disk's.
        AtariDisk single = AtariDosDisk.Format(AtariDisk.Create(1021), myDos: true).Disk;
        ImageFormatter.Kinds(single.ToAtr(), ".atr").Should().BeEmpty();
        ImageFormatter.Kinds(AtariDosDisk.Format(AtariDisk.Create(1437), myDos: true).Disk.ToAtr(), ".atr").Should().BeEmpty();
        ImageFormatter.Kinds(AtariDosDisk.Format(AtariDisk.Create(512, 256), myDos: true).Disk.ToAtr(), ".atr").Should().Equal(Kind("mydos-hd"));

        volume = Open(AtariDosDisk.Format(AtariDisk.Create(1024), myDos: true).Disk.ToAtr());
        byte[] large = [.. Enumerable.Range(0, 125 * 1011).Select(value => (byte)(value >> 3))];
        volume = Open(volume.Write("LARGE", large));
        volume.Read("LARGE").Should().Equal(large);
        volume.Space?.Free.Should().Be(0);
        VolumeCheck.Check(volume).Should().BeEmpty();
    }

    /// <summary>
    ///  Names with a slash, entries that are no real directory, and directories too deep to be real do no harm.
    /// </summary>
    [TestMethod]
    public void OddEntriesDoNoHarm()
    {
        // A line of text with slashes is listed, and one with a directory's flag is no directory.
        MyDosFiles volume = Open(New("mydos"));
        AtariDisk disk = AtariDisk.Load(volume.Write("FILE", [1]));
        byte[] first = Sector(disk, 361)[..16];
        byte[] entries = [.. first, 0x42, 0, 0, 0, 0, .. "12/05/88   "u8, 0x10, 0, 0, 0, 0, .. "NONE       "u8, .. new byte[80]];
        disk.WriteSector(361, entries);
        volume = Open(disk.ToAtr());
        volume.List().Select(file => (file.Path, file.IsDirectory)).Should().Equal(("FILE", false), ("12?05?88", false), ("NONE", false));
        FluentActions.Invoking(() => volume.MakeDirectory("NONE/IN")).Should().Throw<FileNotFoundException>();
        FluentActions.Invoking(() => volume.Write("/FILE", [2])).Should().Throw<IOException>();
        Open(volume.Write("/FILE", [2], overwrite: true)).List().Should().HaveCount(3);
        IEditableVolume flat = (IEditableVolume)MediaRecognizer.Read(New("atari"), ".atr")[0].Volumes[0];
        FluentActions.Invoking(() => flat.Write("/FILE", [2])).Should().Throw<ArgumentException>();

        // Two directories of one name each have their own files.
        disk = AtariDosDisk.Format(AtariDisk.Create(), myDos: true).Disk;
        byte[] same = [.. "SAME       "u8];
        disk.WriteSector(361, [0x10, 8, 0, 369 & 0xFF, 1, .. same, 0x10, 8, 0, 377 & 0xFF, 1, .. same, .. new byte[96]]);
        AtariDosDisk marked = AtariDosDisk.Read(disk) ?? throw new AssertFailedException("It does not read.");
        marked.Mark(Enumerable.Range(369, 16), free: false);
        volume = Open(disk.ToAtr());
        volume = Open(volume.Write("SAME#2/ONE", [1]));
        volume.List("SAME").Should().BeEmpty();
        volume.List("SAME#2").Select(file => file.Path).Should().Equal("SAME#2/ONE");
        FluentActions.Invoking(() => volume.Delete("SAME#2")).Should().Throw<IOException>().WithMessage("*has files*");
        Open(volume.Delete("SAME")).List().Should().ContainSingle();

        // A directory that would be too deep to read is not made.
        volume = Open(New("mydos-360"));
        string path = "D";
        for (int depth = 0; depth < 32; depth++, path += "/D") { volume = Open(volume.MakeDirectory(path)); }
        volume.Problems.Should().BeEmpty();
        FluentActions.Invoking(() => volume.MakeDirectory(path)).Should().Throw<IOException>().WithMessage("*deep*");

        // Each directory starts eight sectors after the one that it is in.
        disk = AtariDosDisk.Format(AtariDisk.Create(65535, 256), myDos: true).Disk;
        int home = 361;
        for (int next = 369; next + 8 <= 65535; next += 8)
        {
            disk.WriteSector(home, [0x10, 8, 0, (byte)next, (byte)(next >> 8), .. "D          "u8, .. new byte[240]]);
            home = next;
        }

        volume = Open(disk.ToAtr());
        volume.Problems.Should().ContainSingle();
        volume.List("D/D/D").Should().ContainSingle();
        FluentActions.Invoking(() => volume.Write("FILE", [1])).Should().Throw<InvalidDataException>();
    }

    private static byte[] Sector(AtariDisk disk, int sector)
    {
        byte[] data = new byte[disk.SectorSize];
        disk.ReadSector(sector, data);
        return data;
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.First(kind => kind.Id == id);

    private static byte[] New(string kind, string extension = ".atr") => NewImage.Create(Kind(kind), extension);

    private static MyDosFiles Open(byte[] image, string extension = ".atr") =>
        MediaRecognizer.Read(image, extension)[0].Volumes.Should().ContainSingle().Which.Should().BeOfType<MyDosFiles>().Subject;
}
