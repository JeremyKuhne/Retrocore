// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Changes to the files on a Portable Disk Drive's disk. That the drive and the Model 100's TS-DOS take the result is in
///  <see cref="Trs80Model100TpddTests"/>.
/// </summary>
[TestClass]
public sealed class TpddChangeTests
{
    private const int Sector = TpddDisk.SectorSize;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-tpdd-files").FullName;

    /// <summary>
    ///  Deletes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A file is written, replaced, renamed and deleted, and the drive finds the same on the disk. When all are deleted
    ///  the directory is a new disk's again.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="bank">The bank.</param>
    /// <param name="sectors">The sectors a file can have.</param>
    [TestMethod]
    [DataRow("tpdd", 0, 79)]
    [DataRow("tpdd2", 0, 158)]
    [DataRow("tpdd2", 1, 158)]
    public void FilesChange(string kind, int bank, int sectors)
    {
        byte[] blank = New(kind);
        IEditableVolume volume = Volume(blank, bank);
        volume.Problems.Should().BeEmpty();
        volume.Space?.Free.Should().Be(sectors);
        byte[] one = Contents(3000);
        volume = Volume(volume.Write("note.do", one), bank);
        volume = Volume(volume.Write("MAIN.CO", Contents(Sector)), bank);
        volume = Volume(volume.Write("EMPTY.DO", []), bank);
        volume.List().Select(file => file.Path).Should().Equal("EMPTY .DO", "MAIN  .CO", "NOTE  .DO");
        volume.Read("NOTE.DO").Should().Equal(one);
        volume.Read("EMPTY.DO").Should().BeEmpty();
        volume.Export("NOTE.DO").Name.Should().Be("NOTE.DO");
        volume.Space?.Free.Should().Be(sectors - 4);
        volume.Invoking(each => each.Write("Note.do", one)).Should().Throw<IOException>();

        byte[] other = Contents(5000);
        byte[] image = volume.Write("NOTE.DO", other, overwrite: true);
        volume = Volume(image, bank);
        TpddDirectory drive = new(TpddDisk.Load(image));
        drive.Read(bank, TpddNames.FromText("NOTE  .DO"), out byte[] read).Should().Be(TpddError.None);
        read.Should().Equal(other);
        drive.List(bank).Should().OnlyContain(entry => entry.Attribute == (byte)'F');
        drive.FreeSectors(bank).Should().Be(sectors - 5);
        drive.Disk.Data(0)[TpddDirectory.SpaceMapOffset + 20].Should().Be(5);

        volume.Invoking(each => each.Rename("NOTE.DO", "MAIN.CO")).Should().Throw<IOException>();
        volume = Volume(volume.Rename("NOTE.DO", "ALL.DO"), bank);
        volume.List().Select(file => file.Path).Should().Equal("ALL   .DO", "EMPTY .DO", "MAIN  .CO");
        volume.Read("ALL.DO").Should().Equal(other);
        VolumeCheck.Check(volume).Should().BeEmpty();
        foreach (string path in (string[])["ALL.DO", "MAIN.CO", "EMPTY.DO"])
        {
            volume = Volume(image = volume.Delete(path), bank);
        }

        TpddDisk last = TpddDisk.Load(image);
        for (int directory = 0; directory <= bank; directory++)
        {
            last.Data(directory).SequenceEqual(TpddDisk.Load(blank).Data(directory)).Should().BeTrue();
        }
    }

    /// <summary>
    ///  What a disk does not take is refused, and it has as many files and bytes as it says.
    /// </summary>
    [TestMethod]
    public void WhatDoesNotFitIsRefused()
    {
        IEditableVolume volume = Volume(New("tpdd"));
        foreach (string name in (string[])["", " ", "A ", "A/B", "A\tB", new('A', 25), "É.DO"])
        {
            volume.Invoking(each => each.Write(name, [1])).Should().Throw<ArgumentException>();
        }

        volume.Invoking(each => each.Write("A.DO", [1], new("TXT"))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A.DO", [1], new(Address: 1))).Should().Throw<ArgumentException>();
        volume.Invoking(each => each.Write("A.DO", [1], new(Locked: true))).Should().Throw<NotSupportedException>();
        volume.Invoking(each => each.Write("A.DO", new byte[TpddEntry.MaxSize + 1])).Should().Throw<ArgumentException>();
        volume = Volume(volume.Write("A.DO", new byte[TpddEntry.MaxSize]));
        volume.Invoking(each => each.SetLocked("A.DO", locked: true)).Should().Throw<NotSupportedException>();
        volume.Invoking(each => each.Write("B.DO", new byte[(27 * Sector) + 1])).Should().Throw<IOException>().WithMessage("*28 sectors. 27 are free*");
        Volume(volume.Write("B.DO", new byte[27 * Sector])).Space?.Free.Should().Be(0);

        volume = Volume(New("tpdd"));
        for (int file = 0; file < TpddVolume.DirectorySize; file++)
        {
            volume = Volume(volume.Write($"F{file}.DO", [1]));
        }

        volume.Invoking(each => each.Write("ONE.DO", [1])).Should().Throw<IOException>().WithMessage("*full*");
        volume.Write("F7.DO", [2], overwrite: true).Should().NotBeEmpty();
    }

    /// <summary>
    ///  A local file's name becomes one the Model 100 has, and one that the drive's own files have stays.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="fitted">What it becomes.</param>
    /// <param name="number">The number that tells it from another.</param>
    [TestMethod]
    [DataRow("NOTE.DO", "NOTE.DO", 1)]
    [DataRow("NOTE  .DO", "NOTE  .DO", 1)]
    [DataRow("note.do", "NOTE.DO", 1)]
    [DataRow("README.TXT", "README.DO", 1)]
    [DataRow("SPREADSHEET.BAS", "SPREAD.BA", 1)]
    [DataRow("SPREADSHEET.BAS", "SPREA2.BA", 2)]
    [DataRow("MY NOTES.V2.TXT", "MYNOTE.DO", 1)]
    [DataRow("Floppy_SYS", "Floppy_SYS", 1)]
    public void NamesFit(string name, string fitted, int number) =>
        Volume(New("tpdd")).FitName(name, number).Should().Be(fitted);

    /// <summary>
    ///  The banks of a Portable Disk Drive 2's disk share its sectors: one's files are kept from the other's, and are not
    ///  its lost sectors.
    /// </summary>
    [TestMethod]
    public void BanksShareTheDisk()
    {
        byte[] image = Volume(New("tpdd2")).Write("ONE.DO", Contents(3 * Sector));
        image = Volume(image, 1).Write("ONE.DO", Contents(2 * Sector));
        foreach (int bank in (int[])[0, 1])
        {
            IEditableVolume volume = Volume(image, bank);
            volume.Name.Should().Be($"Bank {bank}");
            volume.Space?.Free.Should().Be(153);
            VolumeCheck.Check(volume).Should().BeEmpty();
            SectorMap map = ((ISectorVolume)volume).Map();
            map.Sectors.Count(use => use.Kind == SectorKind.Directory).Should().Be(2);
            map.Sectors.Count(use => use.Kind == SectorKind.Outside).Should().Be(bank == 0 ? 2 : 3);
            map.Sectors.Count(use => use.Files.Count != 0).Should().Be(bank == 0 ? 3 : 2);
        }

        Volume(Volume(image).Delete("ONE.DO"), 1).Read("ONE.DO").Should().Equal(Contents(2 * Sector));

        // Bank 1's file is made to be bank 0's too.
        TpddDisk disk = TpddDisk.Load(image);
        disk.WriteData(0, 0, disk.Data(1)[..TpddDirectory.EntrySize]);
        disk.WriteData(0, TpddDirectory.SpaceMapOffset, [0xC6, 0x00]);
        IRepairableVolume first = (IRepairableVolume)Volume(disk.ToImage());
        VolumeFault fault = VolumeCheck.Check(first).Should().ContainSingle().Which;
        fault.Text.Should().StartWith("ONE   .DO and ONE   .DO of bank 1 both have sector 5 and 1 more sector.");
        fault.Repair?.Path.Should().Be("ONE   .DO");
        image = first.Separate("ONE   .DO");
        VolumeCheck.Check(Volume(image)).Should().BeEmpty();
        VolumeCheck.Check(Volume(image, 1)).Should().BeEmpty();
        TpddDisk apart = TpddDisk.Load(image);
        ReadOnlySpan<byte> table = apart.Data(0)[TpddDirectory.SpaceMapOffset..];
        apart.Data(1)[TpddDirectory.SpaceMapOffset..].SequenceEqual(table).Should().BeTrue();
        table[20].Should().Be(4);
    }

    /// <summary>
    ///  A table that has lost what files have is mended, and until then no file is written over another.
    /// </summary>
    [TestMethod]
    public void TheTableIsChecked()
    {
        TpddDisk disk = TpddDisk.Load(Volume(Volume(New("tpdd")).Write("ONE.DO", Contents(2 * Sector))).Write("TWO.DO", Contents(Sector)));

        // The directory's own sector, sector 1 that ONE has, and 5 that no file has.
        disk.WriteData(0, TpddDirectory.SpaceMapOffset, [0x80, 0x20]);
        IEditableVolume volume = Volume(disk.ToImage());
        VolumeCheck.Check(volume).Select(fault => fault.Repair?.Kind).Should().Equal(VolumeRepairKind.MarkUsed, null);
        IEditableVolume written = Volume(volume.Write("NEW.DO", new byte[Sector]));
        written.Read("ONE.DO").Should().Equal(Contents(2 * Sector));
        written.Read("TWO.DO").Should().Equal(Contents(Sector));

        IRepairableVolume mended = (IRepairableVolume)Volume(((IRepairableVolume)volume).Mark([1, 2, 3], free: false));
        VolumeCheck.Check(mended).Should().ContainSingle().Which.Repair.Should().Match<VolumeRepair>(repair => repair.Kind == VolumeRepairKind.MarkFree);
        byte[] image = mended.Mark([5], free: true);
        VolumeCheck.Check(Volume(image)).Should().BeEmpty();
        TpddDisk.Load(image).Data(0)[TpddDirectory.SpaceMapOffset + 20].Should().Be(3);

        // The files list when the table does not say that their directory is there.
        disk.WriteData(0, TpddDirectory.SpaceMapOffset, [0x00]);
        volume = Volume(disk.ToImage());
        volume.Read("ONE.DO").Should().Equal(Contents(2 * Sector));
        volume.Space?.Free.Should().Be(75);
        TpddDisk.Load(volume.Rename("ONE.DO", "NEW.DO")).Data(0)[TpddDirectory.SpaceMapOffset].Should().Be(0x80);
        TpddDisk.Load(volume.Delete("ONE.DO")).Data(0)[TpddDirectory.SpaceMapOffset].Should().Be(0x80);
    }

    /// <summary>
    ///  Two files with one name are told apart, and one that shares another's sectors leaves them when it goes.
    /// </summary>
    [TestMethod]
    public void DamagedDirectoriesChange()
    {
        TpddDisk disk = TpddDisk.Load(Volume(New("tpdd")).Write("ONE.DO", Contents(2 * Sector)));
        byte[] block = disk.Data(0)[..TpddDirectory.EntrySize].ToArray();
        disk.WriteData(0, TpddDirectory.EntrySize, block);
        IEditableVolume volume = Volume(disk.ToImage());
        volume.List().Select(file => file.Path).Should().Equal("ONE   .DO", "ONE   .DO#2");
        VolumeCheck.Check(volume).Should().ContainSingle().Which.Repair.Should().Match<VolumeRepair>(repair => repair.Kind == VolumeRepairKind.Separate);
        byte[] apart = ((IRepairableVolume)volume).Separate("ONE   .DO#2");
        VolumeCheck.Check(Volume(apart)).Should().BeEmpty();
        volume = Volume(volume.Delete("ONE   .DO#2"));
        volume.Read("ONE.DO").Should().Equal(Contents(2 * Sector));
        VolumeCheck.Check(volume).Should().BeEmpty();

        // A chain that ends early.
        block[25] = 0x20;
        disk.WriteData(0, 0, [.. block, .. new byte[TpddDirectory.EntrySize]]);
        volume = Volume(disk.ToImage());
        volume.Invoking(each => each.Write("NEW.DO", [1])).Should().Throw<InvalidDataException>();
        VolumeCheck.Check(Volume(volume.Write("ONE.DO", [1], overwrite: true))).Should().BeEmpty();
        volume.List()[0].Problem.Should().NotBeNull();
        ((IRepairableVolume)volume).KnowsEveryFile(exactly: false).Should().BeFalse();
        Volume(volume.Delete("ONE.DO")).List().Should().BeEmpty();

        // A size that is lost, while the sectors are still named.
        block.AsSpan(25, 2).Clear();
        disk.WriteData(0, 0, block);
        VolumeCheck.Check(Volume(disk.ToImage())).Should().ContainSingle().Which.Repair.Should().BeNull();
    }

    /// <summary>
    ///  A disk that was written by sector has no files to list, and is not changed.
    /// </summary>
    [TestMethod]
    public void DisksWithoutADirectoryAreLeft()
    {
        IEditableVolume volume = Volume(new byte[TpddDisk.SectorsFor(TpddModel.Tpdd1) * TpddDisk.RecordSize]);
        VolumeCheck.Check(volume).Should().ContainSingle();
        volume.Space.Should().BeNull();
        volume.List().Should().BeEmpty();
        volume.Invoking(each => each.Write("A.DO", [1])).Should().Throw<InvalidDataException>();
        TpddDisk data = TpddDisk.Load(new byte[TpddDisk.SectorsFor(TpddModel.Tpdd1) * TpddDisk.RecordSize]);
        data.WriteData(0, 0, "DATA"u8);
        Volume(data.ToImage()).Problems.Should().ContainSingle();
    }

    /// <summary>
    ///  Files whose names are one here, though not where they come from, are not written over each other.
    /// </summary>
    [TestMethod]
    public void ACopyKeepsBothFormsOfAName()
    {
        // As another tool names a file, without the spaces.
        TpddDirectory drive = new(TpddDisk.Create(TpddModel.Tpdd1));
        foreach ((string name, byte value) in ((string, byte)[])[("NOTE.DO", 1), ("NOTE  .DO", 2)])
        {
            drive.Create(0, TpddNames.FromText(name), (byte)'F').Should().Be(TpddError.None);
            drive.Append([value]).Should().Be(TpddError.None);
        }

        IEditableVolume from = Volume(drive.Disk.ToImage());
        string file = Path.Join(_folder, "to.pdd1");
        File.WriteAllBytes(file, New("tpdd"));
        VolumeEditor editor = new(new ImageEdit(file, File.ReadAllBytes(file)), 1);
        VolumeImport import = new(editor, _ => NameTaken.Replace);
        import.Files(from, from.List(), "");
        editor.Volume.List().Select(each => editor.Volume.Read(each.Path)[0]).Order().Should().Equal(1, 2);

        // The one that has the name as it is is the one replaced.
        from.List().Should().HaveCount(2);
        Volume(from.Write("NOTE.DO", [3], overwrite: true)).List().Select(each => each.Path).Should().Equal("NOTE  .DO", "NOTE.DO");
    }

    /// <summary>
    ///  Text and programs become the Model 100's, and go back.
    /// </summary>
    [TestMethod]
    public void TextConverts()
    {
        string disk = Path.Join(_folder, "work.pdd1");
        string text = Path.Join(_folder, "readme.txt");
        string program = Path.Join(_folder, "sums.bas");
        File.WriteAllText(text, "One\nTwo\n");
        File.WriteAllText(program, "10 PRINT 2+2\n20 GOTO 10\n");
        using StringWriter output = new();
        MediaCommand.Run(["new", disk, "tpdd"], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, text, "--text"], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, program, "--text"], output, output).Should().Be(0, output.ToString());
        IEditableVolume volume = Volume(File.ReadAllBytes(disk));
        volume.List().Select(file => file.Path).Should().Equal("README.DO", "SUMS  .BA");
        Encoding.ASCII.GetString(volume.Read("README.DO")).Should().Be("One\r\nTwo\r\n");
        FileText edited = FileText.Open(volume.FileSystem, volume.List()[0], volume.Read("README.DO"));
        edited.ToContents("Three\n", out _).Should().Equal("Three\r\n"u8.ToArray());
        MediaCommand.Run(["get", disk, "--all", _folder, "--text"], output, output).Should().Be(0, output.ToString());
        File.ReadAllText(Path.Join(_folder, "SUMS.BA.bas")).Should().Contain("20 GOTO 10");
    }

    /// <summary>
    ///  The disk in a running machine's drive is read, and changed by swapping it for the changed one.
    /// </summary>
    [TestMethod]
    public void AMachinesDriveIsChanged()
    {
        string path = Path.Join(_folder, "work.pdd1");
        File.WriteAllBytes(path, Volume(New("tpdd")).Write("ONE.DO", [1, 2, 3]));
        Trs80Model100DebugTarget target = new(new Trs80Model100Machine(new(), new(new byte[Trs80Model100Roms.RomSize])));
        target.InsertDisk(path);
        IDevice drive = target.Devices.Installed.First(each => each.Id == "tpdd");
        DriveImage read = MediaActions.ImageOf(drive)?.Invoke() ?? throw new AssertFailedException("No image.");
        read.Bytes.Should().Equal(File.ReadAllBytes(path));
        byte[] changed = Volume(read.Bytes).Write("TWO.DO", [4, 5]);
        MediaActions.Rewrite(drive, changed, read.Extension, read.Stamp, path, (action, args) => target.DeviceAction(drive, action, args))
            .String("outcome").Should().Be("rewritten");

        MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
        Volume(File.ReadAllBytes(path)).List().Select(file => file.Path).Should().Equal("ONE   .DO", "TWO   .DO");
    }

    private static byte[] New(string kind) => NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), kind == "tpdd" ? ".pdd1" : ".pdd2");

    private static IEditableVolume Volume(byte[] image, int bank = 0) =>
        (IEditableVolume)MediaRecognizer.Read(image)[0].Volumes[bank];

    private static byte[] Contents(int length)
    {
        byte[] contents = new byte[length];
        for (int index = 0; index < length; index++)
        {
            contents[index] = (byte)((index * 7) + (index >> 8));
        }

        return contents;
    }
}
