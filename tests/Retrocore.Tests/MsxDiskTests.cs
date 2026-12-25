// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines.Msx;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The MSX's disk interface: its registers, and MSX-DOS and Disk BASIC running on it.
/// </summary>
[TestClass]
public class MsxDiskTests
{
    /// <summary>
    ///  The ROM is at <c>$4000</c> alone and the registers in all four pages, and the latch selects the drive, side and motors.
    /// </summary>
    [TestMethod]
    public void Registers()
    {
        byte[] rom = new byte[MsxDiskInterface.RomSize];
        rom[0] = (byte)'A';
        rom[0x3FB7] = 0x55;
        MsxDiskInterface disks = new(rom);
        disks.Write(0x7FB8, 0xD0);
        disks.Read(0x4000).Should().Be((byte)'A');
        disks.Read(0x7FB7).Should().Be(0x55);
        foreach (int page in (int[])[0, 0x4000, 0x8000, 0xC000])
        {
            disks.Write((ushort)(page + 0x3FBA), (byte)(page >> 14));
            disks.Chip.Sector.Should().Be((byte)(page >> 14));
            disks.Peek((ushort)(page + 0x3FBA)).Should().Be((byte)(page >> 14));
            if (page != 0x4000) { disks.Read((ushort)page).Should().Be(0xFF); }
        }

        disks.Read(0x7FBC).Should().Be(0x7F, "no request, no interrupt");
        disks.Read(0x7FBE).Should().Be(0xFF);
        disks.Write(0x7FBC, 0x0E);
        disks.Chip.SelectedDrive.Should().Be(1);
        disks.Chip.Side.Should().Be(1);
        disks.Chip.MotorOn.Should().BeTrue();
        disks.Chip.DoubleDensity.Should().BeTrue();
        disks.Write(0x7FBD, 0x01);
        disks.Chip.SelectedDrive.Should().Be(0);
        disks.Chip.MotorOn.Should().BeFalse();
        disks.Write(0x7FB8, 0xD8);
        disks.Peek(0x7FBC).Should().Be(0xFF, "an interrupt, forced");
        disks.Read(0x7FB8);
        disks.Read(0x7FBC).Should().Be(0x7F, "reading the status ends it");

        MsxMachine machine = new(new MsxRoms(new byte[MsxRoms.BiosSize]), diskInterface: disks);
        machine.Devices.Should().Contain(disks.Drives);
        machine.Bus.Out(0xA8, 0xFF);
        machine.Bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.DiskInterface);
        machine.Bus.Read(0x4000).Should().Be((byte)'A');
        machine.Bus.Write(0x7FBC, 0x01);
        machine.Reset();
        disks.Control.Should().Be(0);
        disks.Chip.SelectedDrive.Should().Be(-1);
        Action small = () => _ = new MsxDiskInterface(new byte[0x2000]);
        small.Should().Throw<ArgumentException>().WithMessage("*16K*");
    }

    /// <summary>
    ///  MSX-DOS starts, lists its files, copies one to the second drive and starts Disk BASIC.
    /// </summary>
    /// <param name="version">Part of the disk's name.</param>
    [TestMethod]
    [DataRow("v1.8")]
    [DataRow("v1.03")]
    [DataRow("(1983)")]
    public void DosRuns(string version)
    {
        MsxDiskInterface disks = MsxMameTraces.LoadDiskInterfaceOrSkip();
        byte[] image = MsxMameTraces.LoadDosOrSkip(version);
        FloppyDisk copy = StDiskFormat.Read(image);
        disks.Chip.Insert(0, StDiskFormat.Read(image));
        disks.Chip.Insert(1, copy);
        MsxMachine machine = new(MsxMameTraces.LoadRomsOrSkip(), diskInterface: disks);
        machine.Run(10UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("Enter new date:");
        Type(machine, "\r");
        Type(machine, "dir\r", seconds: 4);
        Screen(machine).Should().Contain("COMMAND  COM").And.Contain("A>");
        Type(machine, "copy command.com b:two.com\r", seconds: 8);
        Screen(machine).Should().Contain("1 file copied");
        FatVolume before = Volume(StDiskFormat.Read(image));
        Volume(copy).Read("TWO.COM").Should().Equal(before.Read("COMMAND.COM"));
        Type(machine, "basic\r", seconds: 4);
        Screen(machine).Should().Contain("Disk BASIC version 1.0");
    }

    /// <summary>
    ///  Disk BASIC formats a blank disk, saves a program and loads it.
    /// </summary>
    [TestMethod]
    public void BasicFormatsAndSaves()
    {
        MsxDiskInterface disks = MsxMameTraces.LoadDiskInterfaceOrSkip();
        MsxMachine machine = new(MsxMameTraces.LoadRomsOrSkip(), diskInterface: disks);
        machine.Run(10UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("Enter date");
        Type(machine, "\r", seconds: 3);
        FloppyDisk disk = new();
        disks.Chip.Insert(0, disk);
        Type(machine, "call format\ra2", seconds: 2);
        Screen(machine).Should().Contain("Strike a key when ready");
        Type(machine, "\r", seconds: 90);
        Screen(machine).Should().Contain("Format complete\nOk");
        Type(machine, "10 print 6*7\rsave\"answer.bas\"\r", seconds: 5);
        Type(machine, "new\rload\"answer.bas\",r\r", seconds: 5);
        Screen(machine).Should().Contain("\n 42");
        FatVolume volume = Volume(disk);
        volume.List().Should().ContainSingle();
        byte[] saved = volume.Read("ANSWER.BAS");
        saved[0].Should().Be(0xFF, "a tokenized program");
        volume.Problems.Should().BeEmpty();

        // The program lists here, and one put on the disk is as SAVE's and runs.
        FilePreview.Of(volume.FileSystem, volume.List().Single(), saved).Text.Should().Be("10 PRINT 6*7\n");
        Program(volume, "10 PRINT 6*7\n").Should().Equal(saved);
        byte[] put = Program(volume, "10 FOR I=1 TO 3:PRINT I*1.5;:NEXT\n");
        disks.Chip.Insert(0, StDiskFormat.Read(volume.Write("PUT.BAS", put)));
        Type(machine, "cls:run\"put.bas\"\r", seconds: 5);
        Screen(machine).Should().Contain(" 1.5  3  4.5");
    }

    /// <summary>
    ///  A new MSX disk has the parameters and tables that <c>CALL FORMAT</c> gives one, starts Disk BASIC, and with
    ///  MSX-DOS's files <c>CALL FORMAT</c>'s disk starts MSX-DOS.
    /// </summary>
    /// <param name="kind">The new disk's kind.</param>
    /// <param name="answer">The answer to the format's question: one side or two, in "double track".</param>
    [TestMethod]
    [DataRow("msx", 4)]
    [DataRow("msx-360", 3)]
    public void NewDiskIsAsFormatted(string kind, int answer)
    {
        byte[] made = NewImage.Create(NewImage.Kinds.Single(candidate => candidate.Id == kind), ".dsk");
        MsxDiskInterface disks = MsxMameTraces.LoadDiskInterfaceOrSkip();
        disks.Chip.Insert(0, StDiskFormat.Read(made));
        MsxMachine machine = new(MsxMameTraces.LoadRomsOrSkip(), diskInterface: disks);
        machine.Run(10UL * MsxTiming.ClockHertz);
        Type(machine, "\r", seconds: 3);
        Screen(machine).Should().Contain("Disk BASIC version 1.0").And.Contain("23430 Bytes free", "as MAME has");
        FloppyDisk disk = new();
        disks.Chip.Insert(0, disk);
        Type(machine, $"call format\ra{answer}\r", seconds: answer == 4 ? 150 : 90);
        Screen(machine).Should().Contain("Format complete\nOk");
        byte[] formatted = StDiskFormat.Encode(disk).Bytes;
        formatted.Should().HaveCount(made.Length);
        formatted[..3].Should().Equal(made[..3]);
        formatted[0x0B..0x1E].Should().Equal(made[0x0B..0x1E]);
        int files = made.Length > 360 * 1024 ? 0x1C00 : 0x1800;
        formatted[0x200..files].Should().Equal(made[0x200..files], "the tables and the directory");

        FatVolume system = Volume(StDiskFormat.Read(MsxMameTraces.LoadDosOrSkip("v1.03")));
        foreach (string file in (string[])["MSXDOS.SYS", "COMMAND.COM"])
        {
            FatVolume target = FatVolume.Read(formatted, FatMedium.Floppy) ?? throw new AssertFailedException();
            formatted = target.Write(file, system.Read(file));
        }

        disks.Chip.Insert(0, StDiskFormat.Read(formatted));
        machine.Reset();
        machine.Run(10UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("MSX-DOS version 1.03");
    }

    private static byte[] Program(FatVolume volume, string listing) =>
        TextConversion.FromLocal(volume.FileSystem, "A.BAS", Encoding.UTF8.GetBytes(listing))?.Contents
            ?? throw new AssertFailedException("It was not converted.");

    private static FatVolume Volume(FloppyDisk disk) =>
        FatVolume.Read(StDiskFormat.Encode(disk).Bytes, FatMedium.Floppy)
            ?? throw new AssertFailedException("The disk has no volume.");

    // Types on the keyboard, then runs on.
    private static void Type(MsxMachine machine, string text, double seconds = 1)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.Run(10_000); }
        machine.Run((ulong)(seconds * MsxTiming.ClockHertz));
    }

    // The text screen's lines, whose names are at $0000.
    private static string Screen(MsxMachine machine)
    {
        string[] lines = new string[24];
        for (int row = 0; row < lines.Length; row++)
        {
            lines[row] = Encoding.Latin1.GetString(machine.Bus.Video.Memory.Slice((row * 40) + 1, 39)).TrimEnd();
        }

        return string.Join('\n', lines);
    }
}
