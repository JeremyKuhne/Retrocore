// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Skip disk speed on the machines with an NEC µPD765: programs read the same sectors in less time.
/// </summary>
[TestClass]
public class Upd765DiskSkipTests
{
    private const int SectorSize = 512, Sectors = 9, Cylinders = 40;

    // Where the boot sector puts what it reads, and its count of errors, after which is whether it is done.
    private const int Buffer = 0x8000, Errors = 0x7DF0, Done = 0x7DF2;

    // The sectors the boot sector reads, as the BIOS takes them: cylinder and sector.
    private static readonly (byte Cylinder, byte Sector)[] s_reads = [(0, 9), (0, 2), (0, 8), (20, 5), (20, 4), (3, 1), (3, 9), (39, 7)];

    /// <summary>
    ///  Each machine's BIOS reads the same sectors in less time, and the drive is reported.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="most">The part of the time at Fast that it may take.</param>
    [TestMethod]
    [DataRow("ibmpc", 0.5)]
    [DataRow("5170", 0.5)]
    [DataRow("pcjr", 0.5)]
    [DataRow("tandy1000", 0.5)]
    public void TheBiosReadsSooner(string machine, double most)
    {
        byte[] image = Image();
        string file = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(file, image);
            ulong fast = Run(MediaSpeed.Fast);
            ulong skip = Run(MediaSpeed.Skip);
            ((double)skip / fast).Should().BeLessThan(most);
        }
        finally
        {
            File.Delete(file);
        }

        ulong Run(MediaSpeed speed)
        {
            JsonObject args = new()
            {
                ["roms"] = "sdk",
                ["controllers"] = false,
                ["disks"] = new JsonArray(file)
            };

            using DebugTargetBase target = Launch(machine, args);

            // The BIOS leaves its test of the memory out after this, as on Ctrl+Alt+Del.
            target.Poke(0x472, 0x34);
            target.Poke(0x473, 0x12);
            MediaSpeedPolicy policy = new(target);
            policy.Apply((Tape: null, Disk: speed));
            int reports = 0;
            while (target.Peek(0x7C00) != image[0] || target.Peek(0x7C01) != image[1]) { RunBatch(); }
            ulong start = target.MachineTicks;
            while (target.Peek(Done) == 0) { RunBatch(); }
            target.Peek(Errors).Should().Be(0);
            for (int i = 0; i < s_reads.Length; i++)
            {
                byte[] read = [.. Enumerable.Range(Buffer + (i * SectorSize), SectorSize).Select(at => target.Peek((uint)at))];
                read.Should().Equal(image.AsSpan(Offset(s_reads[i]), SectorSize).ToArray());
            }

            if (speed == MediaSpeed.Skip) { reports.Should().BeGreaterThan(0); } else { reports.Should().Be(0); }
            return target.MachineTicks - start;

            void RunBatch()
            {
                (target.MachineTicks / target.MachineHertz).Should().BeLessThan(60, "the boot sector runs and ends");
                if (policy.RunWithinMachineTicks(4096, 4096) is not { } device) { return; }
                device.Id.Should().Be("disk0");
                reports++;
            }
        }
    }

    /// <summary>
    ///  Every machine's choice of speed reaches its controller, a transfer is reported once, and a command that
    ///  takes its usual time falls back.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("ibmpc")]
    [DataRow("5170")]
    [DataRow("pcjr")]
    [DataRow("tandy1000")]
    [DataRow("cpc")]
    [DataRow("spectrum")]
    public void TheSpeedReachesTheController(string machine)
    {
        JsonObject args = new() { ["controllers"] = false };
        using DebugTargetBase target = machine switch
        {
            "ibmpc" => PcDebugTargetTests.LaunchWith(args),
            "pcjr" => PcjrDebugTargetTests.LaunchWith(args),
            "tandy1000" => Tandy1000DebugTargetTests.LaunchWith(args),
            "cpc" => CpcDebugTargetTests.LaunchWith(new() { ["model"] = "6128" }),
            "spectrum" => SpectrumDebugTargetTests.LaunchWith(new() { ["model"] = "plus3", ["controllers"] = false }),
            _ => Launch(machine, new() { ["roms"] = "sdk", ["controllers"] = false })
        };

        MediaSpeedPolicy policy = new(target);
        Chip(target).Controller.SkipsWaits.Should().BeFalse();
        policy.Set(tape: true, MediaSpeed.Skip);
        Chip(target).Controller.SkipsWaits.Should().BeFalse();
        policy.Set(tape: false, MediaSpeed.Skip);
        Chip(target).Controller.SkipsWaits.Should().BeTrue();

        // The AT's controller starts at the rate of a high-density disk, which has 15 sectors on a track.
        FloppyDisk disk = new();
        for (byte sector = 1; sector <= (machine == "5170" ? 15 : 9); sector++)
        {
            disk.Add(0, 0, new FloppySector(0, 0, sector, new byte[SectorSize], doubleDensity: true, 0xFB));
        }

        Chip(target).Insert(0, disk);
        policy.MaySkip.Should().BeFalse();
        Start(0x46, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
        policy.MaySkip.Should().BeTrue();
        policy.FallBack(tape: false, hostAllowsSkip: false).Should().BeNull();
        (policy.RunCycles(1)?.Id).Should().Be(target.Devices.Installed.OfType<FloppyDrive>().First().Id);
        policy.MaySkip.Should().BeFalse();
        policy.RunCycles(1).Should().BeNull();

        // Another a moment later belongs to the same run, and Read a track takes its time.
        Start(0x46, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
        policy.RunCycles(1).Should().BeNull();
        Start(0x42, 0x00, 0, 0, 1, 2, 9, 0x2A, 0xFF);
        policy.MaySkip.Should().BeFalse();
        policy.FallBack(tape: false).Should().BeOfType<FloppyDrive>();

        policy.Set(tape: false, MediaSpeed.Fast);
        Chip(target).Controller.SkipsWaits.Should().BeFalse();

        // Resets the controller and sends it a command for the first drive, its motor on.
        void Start(params byte[] command)
        {
            Upd765FloppyDrives drives = Chip(target);
            drives.Controller.ResetLine = true;
            drives.Controller.ResetLine = false;
            drives.Select(0);
            drives.SetMotor(0, on: true);
            foreach (byte value in command)
            {
                for (int i = 0; i < 1000 && (drives.Controller.ReadStatus() & 0xC0) != 0x80; i++)
                {
                    drives.Controller.Advance(16);
                }

                drives.Controller.WriteData(value);
            }

            drives.Controller.Advance(512);
            drives.IsBusy.Should().BeTrue();
        }
    }

    private static DebugTargetBase Launch(string machine, JsonObject args)
    {
        switch (machine)
        {
            case "pcjr":
                return PcjrDebugTarget.Launch(args);
            case "tandy1000":
                return Tandy1000DebugTarget.Launch(args);
            case "5170":
                args["model"] = machine;
                return AtDebugTarget.Launch(args);
            default:
                return PcDebugTarget.Launch(args);
        }
    }

    private static Upd765FloppyDrives Chip(IDebugTarget target) => target switch
    {
        PcDebugTarget pc => pc.Machine.Bus.Diskettes.Drives,
        AtDebugTarget at => at.Machine.Bus.Diskettes.Drives,
        PcjrDebugTarget { Machine.Bus.Diskette: { } diskette } => diskette.Drives,
        Tandy1000DebugTarget tandy => tandy.Machine.Bus.Floppy,
        CpcDebugTarget { Machine.Bus.Disks: { } disks } => disks,
        SpectrumDebugTarget { Machine.Bus.Disks: { } disks } => disks,
        _ => throw new AssertFailedException("No controller.")
    };

    private static int Offset((byte Cylinder, byte Sector) read) => ((read.Cylinder * 2 * Sectors) + read.Sector - 1) * SectorSize;

    // A 360K diskette whose sectors are all different, and whose boot sector reads some of them.
    private static byte[] Image()
    {
        byte[] image = new byte[Cylinders * 2 * Sectors * SectorSize];
        new Random(5).NextBytes(image);
        image.AsSpan(0, SectorSize).Clear();

        // XOR AX,AX, MOV DS, ES and SS,AX, MOV SP,7C00h, STI, CLD, MOV BX,Buffer, MOV SI,7C40h. Then for each word there,
        // LODSW, MOV CX,AX, until JCXZ: XOR DX,DX, MOV AX,0201h, INT 13h with SI and BX kept, ADC WORD [Errors],0, and
        // ADD BX,200h. At the end MOV BYTE [Done],1, and a loop.
        ((ReadOnlySpan<byte>)
        [
            0x31, 0xC0, 0x8E, 0xD8, 0x8E, 0xC0, 0x8E, 0xD0, 0xBC, 0x00, 0x7C, 0xFB, 0xFC, 0xBB, 0x00, 0x80, 0xBE, 0x40, 0x7C,
            0xAD, 0x89, 0xC1, 0xE3, 0x16, 0x31, 0xD2, 0xB8, 0x01, 0x02, 0x56, 0x53, 0xCD, 0x13, 0x5B, 0x5E,
            0x83, 0x16, 0xF0, 0x7D, 0x00, 0x81, 0xC3, 0x00, 0x02, 0xEB, 0xE5,
            0xC6, 0x06, 0xF2, 0x7D, 0x01, 0xEB, 0xFE
        ]).CopyTo(image);

        for (int i = 0; i < s_reads.Length; i++)
        {
            image[0x40 + (i * 2)] = s_reads[i].Sector;
            image[0x41 + (i * 2)] = s_reads[i].Cylinder;
        }

        image[510] = 0x55;
        image[511] = 0xAA;
        return image;
    }
}
