// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Atari;

namespace Retrocore.Tests;

/// <summary>
///  The serial bus and the disk drive: DOS 2.0S from its master disk (<c>%USERPROFILE%\Retrocore\atari8-media</c>),
///  BASIC's disk files, and the drive's commands.
/// </summary>
[TestClass]
public class AtariDiskTests
{
    /// <summary>
    ///  Both drive implementations unpace a real command and return to pacing when it ends.
    /// </summary>
    /// <param name="kind">The drive implementation.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    public void MediaSpeedTracksBothDiskDriveImplementations(AtariDiskDriveKind kind)
    {
        int size = kind == AtariDiskDriveKind.Atari1050 ? Atari1050.RomSize : Atari810.RomSize;
        AtariRoms roms = new(new byte[AtariRoms.Size], new byte[size]);
        AtariMachine machine = new(roms, diskDrives: 1, driveKind: kind);
        AtariDiskDrive drive = machine.Drives[0];
        drive.Insert(AtariDisk.Create());
        WesternDigitalFloppyDiskController? controller = (drive as Atari810)?.Fdc ?? (drive as Atari1050)?.Fdc;

        // The 1050's controller starts a Restore at reset, which its firmware ends; this firmware is blank.
        if (kind == AtariDiskDriveKind.Atari1050) { controller?.Write(0, 0xD0); }

        MediaSpeedPolicy speed = new(new AtariDebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.Accelerated.Should().BeFalse();

        if (controller is not null)
        {
            controller.Control(0, 0, motor: true, doubleDensity: false);
            controller.Write(2, 1);
            controller.Write(0, 0x80);
            controller.Tick();
        }
        else
        {
            IAtariSioDevice serial = (IAtariSioDevice)drive;
            serial.Accept(0x52, 1).Should().Be(0);
            serial.Execute(0x52, 1, [], machine.Bus.Cycles).Success.Should().BeTrue();
        }

        drive.Activity.Should().Be(DeviceActivity.Reading);
        speed.Active(tape: false).Should().BeSameAs(drive);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        if (controller is not null) { controller.Write(0, 0xD0); }
        else { machine.RunFor(TimeSpan.FromMilliseconds(50)); }
        drive.Activity.Should().Be(DeviceActivity.Idle);
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  Gets DOS 2.0S's master disk image, or marks the test inconclusive without it.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] MasterDisk()
    {
        string path = Path.Join(ExternalTestData.Root, "atari8-media", "810_Master_Disk_DOS_2.0s_1980_Atari.atr");
        if (!File.Exists(path)) { Assert.Inconclusive($"DOS 2.0S's master disk isn't at {path}."); }
        return File.ReadAllBytes(path);
    }

    /// <summary>
    ///  Makes a machine with one drive and the master disk in it.
    /// </summary>
    /// <param name="basic">Whether Atari BASIC (rev. C) is in the left slot.</param>
    /// <param name="writeProtected">Whether the disk is write-protected.</param>
    /// <param name="kind">The drive: the 810, the 1050 or the command-level drive.</param>
    /// <returns>The machine.</returns>
    internal static AtariMachine Machine(
        bool basic = false,
        bool writeProtected = false,
        AtariDiskDriveKind kind = AtariDiskDriveKind.Atari810)
    {
        byte[] image = MasterDisk();
        AtariMachine template = AtariMachineTests.Machine(basic: basic ? 'C' : null);
        AtariRoms roms = AtariMachineTests.Roms(drive: kind);
        AtariMachine machine = new(roms, left: template.Bus.Left, diskDrives: 1, driveKind: kind);

        machine.Drives[0].Insert(AtariDisk.Load(image, writeProtected), "master.atr");
        return machine;
    }

    private static string Text(string[] screen) => string.Join('\n', screen.Select(line => line.TrimEnd()));

    private static void TypeCommand(AtariMachine machine, string text, MediaSpeed disk = MediaSpeed.Skip)
    {
        foreach (char c in text) { machine.Keyboard.Type((byte)c).Should().BeTrue($"the Atari has a key for {c}"); }
        AtariDebugTarget target = new(machine);
        MediaRun.Until(target, () => !machine.Keyboard.IsTyping, (ulong)target.ClockHertz * (ulong)Math.Max(1, text.Length),
            "Atari disk command typing", disk: disk);
    }

    private static string[] RunUntil(AtariMachine machine, Func<string[], bool> match, double seconds, MediaSpeed disk = MediaSpeed.Skip)
    {
        AtariDebugTarget target = new(machine);
        MediaRun.Until(target, () => match(machine.ReadTextScreen()), (ulong)(seconds * target.ClockHertz),
            "Atari disk screen", disk: disk, checkInterval: target.ClockHertz / 10);

        return machine.ReadTextScreen();
    }

    // The prompt must follow this command's echo, not an earlier READY.
    private static string[] RunUntilLast(AtariMachine machine, string command, string last, double seconds, MediaSpeed disk = MediaSpeed.Skip) =>
        RunUntil(machine, screen =>
        {
            int echo = Array.FindLastIndex(screen, line => line.Trim() == command);
            return echo >= 0 && screen.Skip(echo + 1).LastOrDefault(line => line.Trim().Length != 0)?.Trim() == last;
        }, seconds, disk);

    /// <summary>
    ///  A disk command wait ignores an old READY but stops as soon as the command's own READY is visible.
    /// </summary>
    [TestMethod]
    public void DiskCommandWaitRequiresItsOwnPrompt()
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]));
        machine.Bus.Write(0x58, 0x00);
        machine.Bus.Write(0x59, 0x20);
        WriteRow(23, "READY");
        FluentActions.Invoking(() => RunUntilLast(machine, "LOAD \"D:TEST.BAS\"", "READY", seconds: 1))
            .Should().Throw<AssertFailedException>().WithMessage("*Atari disk screen*");

        WriteRow(22, "LOAD \"D:TEST.BAS\"");
        ulong before = machine.Processor.CycleCount;
        RunUntilLast(machine, "LOAD \"D:TEST.BAS\"", "READY", seconds: 1);
        machine.Processor.CycleCount.Should().Be(before, "the completed command needs no fixed post-load run");

        void WriteRow(int row, string text)
        {
            for (int i = 0; i < text.Length; i++)
            {
                machine.Bus.Write((ushort)(0x2000 + (row * 40) + i), (byte)(text[i] - 0x20));
            }
        }
    }

    /// <summary>
    ///  The command wait recognizes the BASIC ROM's actual echo and prompt.
    /// </summary>
    [TestMethod]
    public void DiskCommandWaitFollowsTheBasicEcho()
    {
        byte[] image =
        [
            .. AtariFloatingPointSourceTests.Assemble().Sections[0].Bytes.Span,
            .. AtariOsSourceTests.Assemble().Sections[0].Bytes.Span
        ];

        AtariMachine machine = new(new AtariRoms(image),
            left: new AtariCartridge(AtariBasicSourceTests.Assemble().Sections[0].Bytes.Span));

        AtariMachineTests.RunToReady(machine);
        TypeCommand(machine, "PRINT \"D:TEST.BAS\"\r", disk: MediaSpeed.Normal);
        string[] screen = RunUntilLast(machine, "PRINT \"D:TEST.BAS\"", "READY", seconds: 20, disk: MediaSpeed.Normal);
        screen.Should().Contain(line => line.Trim() == "D:TEST.BAS", Text(screen));
    }

    /// <summary>
    ///  Without a cartridge, DOS 2.0S boots and loads DUP.SYS's menu; A lists the directory.
    /// </summary>
    /// <param name="kind">The drive.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    public void DosBootsAndListsTheDirectory(AtariDiskDriveKind kind)
    {
        AtariMachine machine = Machine(kind: kind);
        string[] screen = RunUntil(machine, lines => lines.Any(line => line.Contains("SELECT ITEM", StringComparison.Ordinal)), seconds: 30);
        screen.Should().Contain(line => line.Trim() == "DISK OPERATING SYSTEM II VERSION 2.0S", Text(screen));

        AtariMachineTests.Type(machine, "A\r");
        AtariMachineTests.Type(machine, "\r");
        screen = RunUntil(machine, lines => lines.Any(line => line.Contains("FREE SECTORS", StringComparison.Ordinal)), seconds: 20,
            disk: MediaSpeed.Normal);

        string text = Text(screen);
        screen.Should().Contain(line => line.Trim() == "DOS     SYS 039", text);
        screen.Should().Contain(line => line.Trim() == "DUP     SYS 042", text);
        screen.Should().Contain(line => line.Contains("FREE SECTORS", StringComparison.Ordinal), text);
    }

    /// <summary>
    ///  With BASIC, DOS boots underneath it; a program saved to the disk and loaded back lists the same, and the
    ///  disk is changed.
    /// </summary>
    /// <param name="kind">The drive.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    public void BasicSavesAndLoadsFromDisk(AtariDiskDriveKind kind)
    {
        AtariMachine machine = Machine(basic: true, kind: kind);
        RunUntil(machine, lines => lines.Any(line => line.Trim() == "READY"), seconds: 30);
        machine.Bus.Peek(0x0C).Should().NotBe(0, "DOS set DOSINI");

        AtariMachineTests.Type(machine, "10 PRINT \"FROM DISK\"\r");
        TypeCommand(machine, "SAVE \"D:TEST.BAS\"\r", disk: MediaSpeed.Normal);
        RunUntilLast(machine, "SAVE \"D:TEST.BAS\"", "READY", seconds: 20, disk: MediaSpeed.Normal);
        machine.Drives[0].Disk?.IsDirty.Should().BeTrue();

        AtariMachineTests.Type(machine, "NEW\r");
        TypeCommand(machine, "LOAD \"D:TEST.BAS\"\r", disk: MediaSpeed.Normal);
        RunUntilLast(machine, "LOAD \"D:TEST.BAS\"", "READY", seconds: 20, disk: MediaSpeed.Normal);
        TypeCommand(machine, "RUN\r", disk: MediaSpeed.Normal);
        string[] screen = RunUntil(machine, lines => lines.Any(line => line.Trim() == "FROM DISK"), seconds: 20, disk: MediaSpeed.Normal);
        screen.Should().Contain(line => line.Trim() == "FROM DISK", Text(screen));
    }

    /// <summary>
    ///  Saving to a write-protected disk fails with error 144, the device's write protect status.
    /// </summary>
    /// <param name="kind">The drive.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    public void WriteProtectedDiskRefusesASave(AtariDiskDriveKind kind)
    {
        AtariMachine machine = Machine(basic: true, writeProtected: true, kind: kind);
        RunUntil(machine, lines => lines.Any(line => line.Trim() == "READY"), seconds: 30);
        AtariMachineTests.Type(machine, "10 REM\r");
        TypeCommand(machine, "SAVE \"D:TEST.BAS\"\r", disk: MediaSpeed.Normal);
        RunUntil(machine, lines => lines.Any(line => line.Contains("ERROR", StringComparison.Ordinal)), seconds: 20,
            disk: MediaSpeed.Normal);

        // The wait can see the line while BASIC is still printing its number, so the screen is read once it is done.
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        string[] screen = machine.ReadTextScreen();

        screen.Should().Contain(line => line.Trim() == "ERROR-   144", Text(screen));
        machine.Drives[0].Disk?.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  An ATR round-trips, double density's 128-byte boot sectors included, and an XFD reads as single density.
    /// </summary>
    [TestMethod]
    public void ImagesRoundTrip()
    {
        AtariDisk disk = AtariDisk.Create(720, 256);
        byte[] sector = new byte[256];
        sector.AsSpan().Fill(0x5A);
        disk.WriteSector(4, sector);
        disk.WriteSector(1, sector.AsSpan(0, 128));
        AtariDisk copy = AtariDisk.Load(disk.ToAtr());
        copy.SectorSize.Should().Be(256);
        copy.SectorCount.Should().Be(720);
        copy.SizeOf(3).Should().Be(128);
        byte[] read = new byte[256];
        copy.ReadSector(4, read);
        read.Should().Equal(sector);
        disk.ToAtr().Length.Should().Be(16 + 384 + (717 * 256));

        AtariDisk single = AtariDisk.Load(new byte[720 * 128]);
        single.SectorSize.Should().Be(128);
        single.SectorCount.Should().Be(720);
        AtariDisk.Load((AtariDiskCodec.For("xfd") ?? throw new AssertFailedException("XFD")).Encode(single.Snapshot()).Bytes).SectorCount.Should().Be(720);
    }

    /// <summary>
    ///  An ATR too short for its three boot sectors is refused.
    /// </summary>
    /// <param name="sectorSize">The ATR's sector size.</param>
    /// <param name="bodyLength">The bytes after the header.</param>
    [TestMethod]
    [DataRow(256, 0)]
    [DataRow(256, 128)]
    [DataRow(256, 256)]
    [DataRow(256, 512)]
    [DataRow(128, 0)]
    [DataRow(128, 128)]
    [DataRow(128, 256)]
    public void ShortAtrIsRefused(int sectorSize, int bodyLength)
    {
        byte[] image = new byte[16 + bodyLength];
        image[0] = 0x96;
        image[1] = 0x02;
        image[2] = (byte)(bodyLength / 16);
        image[3] = (byte)(bodyLength / 16 >> 8);
        image[4] = (byte)sectorSize;
        image[5] = (byte)(sectorSize >> 8);
        Action load = () => AtariDisk.Load(image);
        load.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A disk changed between a command and its execution fails the command with Error rather than throwing: one
    ///  too small for the sector, or one whose sector is larger than the data frame the command took.
    /// </summary>
    [TestMethod]
    public void DiskChangedMidCommandFailsIt()
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]), diskDrives: 1, driveKind: AtariDiskDriveKind.CommandLevel);
        AtariSioDiskDrive drive = (AtariSioDiskDrive)machine.Drives[0];
        IAtariSioDevice device = drive;
        drive.Head.Motor.Should().BeFalse("the drive hasn't been used");
        drive.Activity.Should().Be(DeviceActivity.Idle);

        drive.Insert(AtariDisk.Create());
        device.Accept(0x57, 700).Should().Be(128);
        drive.Insert(AtariDisk.Create(sectorCount: 3));
        device.Execute(0x57, 700, new byte[128], cycle: 0).Success.Should().BeFalse("the new disk has no sector 700");
        device.Execute(0x52, 700, [], cycle: 0).Success.Should().BeFalse("the new disk has no sector 700");

        drive.Insert(AtariDisk.Create());
        device.Accept(0x50, 4).Should().Be(128);
        drive.Insert(AtariDisk.Create(sectorSize: 256));
        device.Execute(0x50, 4, new byte[128], cycle: 0).Success.Should().BeFalse("the frame is short for the new sector");

        drive.Eject();
        (bool success, byte[] frame, _) = device.Execute(0x52, 1, [], cycle: 0);
        success.Should().BeFalse("the drive is empty");
        frame.Should().BeEmpty("a failed read sends no data frame, not a format's bad sector list");
    }

    /// <summary>
    ///  The SIO checksum adds with the carry wrapped around.
    /// </summary>
    [TestMethod]
    public void ChecksumWrapsTheCarry()
    {
        AtariSioBus.Checksum([0x31, 0x52, 0x68, 0x01]).Should().Be(0xEC);
        AtariSioBus.Checksum([0xFF, 0x02]).Should().Be(0x02);
    }

    /// <summary>
    ///  The host puts a kept disk or tape back through each slot's Mount and takes one out through Unmount: Unmount
    ///  gives back what was in, a medium of another kind is refused with the slot as it was, and the recorder plays
    ///  what goes in, as the BBC Micro's does.
    /// </summary>
    /// <param name="kind">The drive.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    public void SlotsMountAndUnmount(AtariDiskDriveKind kind)
    {
        byte[] image =
        [
            .. AtariFloatingPointSourceTests.Assemble().Sections[0].Bytes.Span,
            .. AtariOsSourceTests.Assemble().Sections[0].Bytes.Span
        ];

        ReadOnlySpan<byte> firmware = kind == AtariDiskDriveKind.Atari1050
            ? AtariMachineTests.Firmware1050()
            : Atari810SourceTests.Assemble().Sections[0].Bytes.Span;

        AtariMachine machine = new(
            new AtariRoms(image, firmware),
            diskDrives: 1,
            driveKind: kind);

        AtariDiskDrive drive = machine.Drives[0];
        AtariDisk disk = AtariDisk.Create();
        drive.Mount(disk, "a.atr", "ATR");
        drive.Medium.Should().BeSameAs(disk);
        drive.Label.Should().Be("a.atr");
        int mounted = drive.MountGeneration;

        Action wrong = () => drive.Mount(new AtariTape(), "t.cas", "CAS");
        wrong.Should().Throw<ArgumentException>();
        drive.Medium.Should().BeSameAs(disk, "a refused medium leaves the disk in");
        drive.MountGeneration.Should().Be(mounted);

        drive.Unmount().Should().BeSameAs(disk);
        drive.Medium.Should().BeNull();
        drive.MountGeneration.Should().NotBe(mounted);
        drive.Unmount().Should().BeNull("the drive is empty");

        Atari410 recorder = machine.Cassette;
        AtariTape tape = new();
        recorder.Mount(tape, "t.cas", "CAS");
        recorder.Mode.Should().Be(TapeMode.Playing);
        Action disked = () => recorder.Mount(disk, "a.atr", "ATR");
        disked.Should().Throw<ArgumentException>();
        recorder.Unmount().Should().BeSameAs(tape);
        recorder.Medium.Should().BeNull();
    }
}
