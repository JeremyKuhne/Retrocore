// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Skip for the Macintosh's floppy disks: what the ROM's driver reads and writes is as at Fast, errors too, in less
///  time.
/// </summary>
[TestClass]
public class MacDiskSkipTests
{
    private const int BlockSize = MacDiskComputer.BlockSize;
    private const int TagSize = MacDiskComputer.TagSize;

    // Where the disk's program is, and where it has its blocks read to.
    private const int Loop = 0x8A;
    private const int Buffer = MacDiskComputer.Buffer;

    private const int ReadTrap = 0xA002;
    private const int WriteTrap = 0xA003;
    private const int Compare = MacDiskComputer.FromStart | 0x40;

    /// <summary>
    ///  A start and reads across tracks and sides leave the disk's data in a fraction of the time, and the driver with
    ///  the tags or the MFM fields that it has at Fast. Both speeds read back what Skip writes.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="kilobytes">The disk's size.</param>
    /// <param name="isRecorded">Whether the disk is an image of its tracks.</param>
    [TestMethod]
    [DataRow("mac128k", 400)]
    [DataRow("mac512k", 400)]
    [DataRow("mac512ke", 800)]
    [DataRow("macplus", 800, true)]
    [DataRow("macplus", 400)]
    [DataRow("macse", 800)]
    [DataRow("fdhd", 800)]
    [DataRow("fdhd", 1440)]
    [DataRow("fdhd", 1440, true)]
    [DataRow("classic", 720)]
    public void SkipOnlyTakesTheTimeOut(string id, int kilobytes, bool isRecorded = false)
    {
        const int Blocks = 40;
        const int First = 101;
        IMedium disk = Disk(kilobytes, isRecorded);
        MacDiskComputer fast = new(id, Disk(kilobytes, isRecorded), MediaSpeed.Fast);
        MacDiskComputer skip = new(id, disk, MediaSpeed.Skip);
        fast.Start();
        skip.Start();
        skip.Skips.Should().Be(1, "a run of sectors is reported once");
        fast.Skips.Should().Be(0);

        ulong slow = fast.Call(ReadTrap, First, Blocks);
        skip.Call(ReadTrap, First, Blocks).Should().BeLessThan(slow / 3);
        skip.Result.Should().Be(0);
        skip.Data(Blocks).Should().Equal(Contents(First, Blocks));

        // The sector that is read last, and so leaves its tags, depends on the disk's angle, but not for one block.
        skip.Call(ReadTrap, 700, 1);
        fast.Call(ReadTrap, 700, 1);
        skip.Driver().Should().Equal(fast.Driver());
        if (id is "mac128k" or "mac512k")
        {
            // The driver sets the 400K drive's speed, by what it measured.
            skip.Machine.Bus.Drives.Internal.Drive.Speed.Should().BeApproximately(590, 590 * 0.02);
        }

        skip.Call(ReadTrap, First, Blocks);
        fast.Call(ReadTrap, First, Blocks);

        // A comparison with what is there, and then with something else.
        skip.Call(ReadTrap, First, Blocks, Compare);
        skip.Result.Should().Be(0);
        skip.Machine.Bus.Ram[Buffer + (5 * BlockSize) + 9] ^= 1;
        fast.Machine.Bus.Ram[Buffer + (5 * BlockSize) + 9] ^= 1;
        skip.Call(ReadTrap, First, Blocks, Compare);
        fast.Call(ReadTrap, First, Blocks, Compare);
        skip.Result.Should().Be(fast.Result).And.NotBe(0);

        byte[] changed = [.. Contents(First, Blocks).Select(value => (byte)~value)];
        changed.CopyTo(skip.Machine.Bus.Ram[Buffer..]);
        skip.Call(WriteTrap, First + 3, Blocks);
        skip.Result.Should().Be(0);
        skip.Machine.Bus.Ram.Slice(Buffer, changed.Length).Clear();
        skip.Call(ReadTrap, First + 3, Blocks);
        skip.Result.Should().Be(0);
        skip.Data(Blocks).Should().Equal(changed);
        skip.Machine.Bus.Ram.Slice(Buffer, changed.Length).Clear();
        skip.Speed = MediaSpeed.Fast;

        // Another track first, as the driver keeps the last one.
        skip.Call(ReadTrap, 700, 1);
        skip.Call(ReadTrap, First + 3, Blocks);
        skip.Result.Should().Be(0);
        skip.Data(Blocks).Should().Equal(changed);
    }

    /// <summary>
    ///  A sector that can't be read is the driver's error, as at Fast, whichever of its fields is damaged.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="field">The field: <c>address</c> or <c>data</c>.</param>
    [TestMethod]
    [DataRow("macplus", "address")]
    [DataRow("macplus", "data")]
    [DataRow("fdhd", "address")]
    [DataRow("fdhd", "data")]
    public void DamagedSectorsAreStillErrors(string id, string field)
    {
        int kilobytes = id == "fdhd" ? 1440 : 800;
        int[] results = [.. new[] { MediaSpeed.Fast, MediaSpeed.Skip }.Select(speed =>
        {
            RecordedDisk35 disk = (RecordedDisk35)Disk(kilobytes, isRecorded: true);
            Damage(disk, track: 3, side: 0, field);
            MacDiskComputer computer = new(id, disk, speed);
            computer.Start();
            computer.Call(ReadTrap, first: kilobytes == 1440 ? 3 * 36 : 3 * 24, blocks: 4);
            return computer.Result;
        })];

        results[1].Should().Be(results[0]).And.BeNegative();
    }

    /// <summary>
    ///  A drive that runs without the driver may skip, but is soon no longer taken for one that is about to, and so is
    ///  reported as running at Fast. One that is stopped can't skip.
    /// </summary>
    [TestMethod]
    public void OtherReadersFallBack()
    {
        MacDiskComputer computer = new("macplus", Disk(800, isRecorded: false), MediaSpeed.Skip);
        MacDiskSkip skip = new(computer.Target);
        MacFloppyDrive drive = computer.Machine.Bus.Drives.Internal;
        skip.MaySkip.Should().BeFalse();
        StartMotor(drive.Drive);
        skip.MaySkip.Should().BeTrue();
        skip.IsPending(drive).Should().BeTrue();
        skip.IsPending(computer.Machine.Bus.Drives.External).Should().BeFalse();
        computer.Machine.Run(MacintoshMachine.ClocksPerSecond / 8);
        skip.MaySkip.Should().BeTrue();
        skip.IsPending(drive).Should().BeFalse();
        skip.TryComplete(out IDevice? reported).Should().BeFalse();
        reported.Should().BeNull();
    }

    /// <summary>
    ///  The driver formats a disk with the same gaps, which it chooses by how much of a track it finds left, and can
    ///  read the disk.
    /// </summary>
    [TestMethod]
    public void FormattingMeasuresTheGaps()
    {
        int[][] gaps = [.. new[] { MediaSpeed.Fast, MediaSpeed.Skip }.Select(speed =>
        {
            RecordedDisk35 disk = (RecordedDisk35)Disk(800, isRecorded: true);
            MacDiskComputer computer = new("macplus", disk, speed);
            computer.Start();
            computer.Format();
            computer.Result.Should().Be(0);
            computer.Call(ReadTrap, first: 700, blocks: 12);
            computer.Result.Should().Be(0);
            computer.Data(12).Should().OnlyContain(value => value == computer.Data(1)[0]);
            return new[] { 1, 10, 20, 40, 60, 79 }.Select(track => SectorCells(disk, track)).ToArray();
        })];

        gaps[1].Should().Equal(gaps[0]);
    }

    /// <summary>
    ///  The disk turns to the next address while its drive reads, in the mode it is in, and to no more than that. A
    ///  sector comes from there, and then the disk is past it.
    /// </summary>
    [TestMethod]
    public void TheDiskTurnsToAnAddress()
    {
        SonyDrive drive = new(ClockRate.FromHertz(8_000_000));
        drive.Insert((Disk35Disk)Disk(800, isRecorded: false));
        byte[] field = new byte[1 + TagSize + BlockSize];
        drive.TurnToAddress(isMfm: false).Should().BeFalse("the motor is off");
        StartMotor(drive);
        drive.TurnToAddress(isMfm: false).Should().BeFalse("the lines aren't the data's");
        drive.SetLines(phases: 4, select: false, enabled: true);
        drive.TurnToAddress(isMfm: true).Should().BeFalse("the drive reads GCR");
        drive.TurnToAddress(isMfm: false).Should().BeTrue();
        drive.TurnToAddress(isMfm: false).Should().BeFalse("it is there");
        drive.TryReadGcr(10, field).Should().BeFalse("the address comes first");
        drive.TryReadMfm(field).Should().BeFalse();
        HashSet<byte> sectors = [];
        for (int i = 0; i < 12; i++)
        {
            // An address, its end and some of the gap after it.
            drive.Wait(8 * 16 * 25);
            drive.TryReadGcr(48, field).Should().BeTrue();
            sectors.Add(field[0]).Should().BeTrue();
            field[(1 + TagSize)..].Should().Equal(Image(800).AsSpan(field[0] * BlockSize, BlockSize).ToArray());
            drive.TurnToAddress(isMfm: false).Should().BeTrue();
        }

        // The head is off the track until it has settled.
        drive.SetLines(phases: 1, select: false, enabled: true);
        drive.SetLines(phases: 1 | 8, select: false, enabled: true);
        drive.SetLines(phases: 6, select: true, enabled: true);
        drive.Sense.Should().BeTrue("it isn't ready");
        drive.Settle();
        drive.Sense.Should().BeFalse();
    }

    /// <summary>
    ///  The debugger stops where the driver starts to read each sector, and its client hears that the drive skips.
    /// </summary>
    [TestMethod]
    [Timeout(300_000)]
    public void DebuggerStopsWhereASkipStarts()
    {
        const string ReadSectorData = "418CE8";
        string image = Path.Join(Path.GetTempPath(), Path.GetRandomFileName() + ".img");
        try
        {
            byte[] contents = Image(800);

            // LEA 4(A7),A0, the parameter block of the ROM's read, MOVE.L #Buffer,32(A0), and for ever
            // ADDI.L #$4000,46(A0), _Read.
            ((ReadOnlySpan<byte>)
                [
                    0x41, 0xEF, 0x00, 0x04, 0x21, 0x7C, 0x00, 0x01, 0x00, 0x00, 0x00, 0x20,
                    0x06, 0xA8, 0x00, 0x00, 0x40, 0x00, 0x00, 0x2E, 0xA0, 0x02, 0x60, 0xF4
                ]).CopyTo(contents.AsSpan(Loop));

            File.WriteAllBytes(image, contents);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "macplus",
                ["roms"] = "sdk",
                ["disks"] = new JsonArray(image),
                ["sound"] = "off",
                ["speed"] = "max",
                ["stopOnEntry"] = true,
                ["diskSpeed"] = "skip"
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            JsonObject skipped = client.Event("retro/mediaSpeed", TimeSpan.FromSeconds(120));
            skipped.String("effective").Should().Be("skip");
            skipped.String("device").Should().Be("disk1");
            client.Request("setInstructionBreakpoints", new JsonObject
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{ReadSectorData}" })
            });

            HashSet<string?> sectors = [];
            for (int stop = 0; stop < 3; stop++)
            {
                client.Event("stopped", TimeSpan.FromSeconds(60)).String("reason").Should().Be("instruction breakpoint");
                JsonObject counter = client.Request("evaluate", new JsonObject { ["expression"] = "PC" });
                counter.String("result").Should().Contain(ReadSectorData);
                JsonObject sector = client.Request("readMemory", new JsonObject
                {
                    ["memoryReference"] = $"0x{MacDiskComputer.DiskSector:X}",
                    ["count"] = 2
                });

                sectors.Add(sector.String("data")).Should().BeTrue();

                client.Request("continue", new JsonObject { ["threadId"] = 1 });
            }
        }
        finally
        {
            File.Delete(image);
        }
    }

    private static void StartMotor(SonyDrive drive)
    {
        drive.SetLines(phases: 2, select: false, enabled: true);
        drive.SetLines(phases: 2 | 8, select: false, enabled: true);
        drive.IsMotorOn.Should().BeTrue();
    }

    private static byte[] Contents(int first, int blocks) =>
        [.. Enumerable.Range(first * BlockSize, blocks * BlockSize).Select(at => (byte)((at * 7) + (at >> 9) + (at >> 17)))];

    // A disk that starts a program that does nothing (Inside Macintosh, "Boot Blocks"): LK, BRA.W to the program, and
    // a version that has it run.
    private static byte[] Image(int kilobytes)
    {
        byte[] image = Contents(0, kilobytes * 2);
        Span<byte> boot = image.AsSpan(0, 2 * BlockSize);
        boot.Clear();
        ((ReadOnlySpan<byte>)[0x4C, 0x4B, 0x60, 0x00, 0x00, Loop - 4, 0x44, 0x15]).CopyTo(boot);
        ((ReadOnlySpan<byte>)[0x60, 0xFE]).CopyTo(boot[Loop..]);
        return image;
    }

    /// <summary>
    ///  Makes a 3.5-inch disk whose blocks are all different.
    /// </summary>
    /// <param name="kilobytes">Its size.</param>
    /// <param name="isRecorded">Whether it has tracks of cells, rather than blocks.</param>
    /// <returns>The disk.</returns>
    internal static IMedium Disk(int kilobytes, bool isRecorded)
    {
        Disk35Disk disk = Disk35Disk.Load(Image(kilobytes));
        return isRecorded ? RecordedSectors35.Record(disk, isMoof: true) : disk;
    }

    // How many cells there are from most addresses to the next.
    private static int SectorCells(RecordedDisk35 disk, int track)
    {
        DiskTrack cells = disk.Track(track, side: 0)?.Cells ?? throw new AssertFailedException("No track.");
        List<int> places = [];
        ulong window = 0;
        for (int i = 0; i < cells.BitCount; i++)
        {
            window = ((window << 1) | (cells.ReadBit(i) ? 1u : 0)) & 0xFF_FFFF;
            if (window == 0xD5AA96) { places.Add(i); }
        }

        int[] distances = [.. places.Zip(places.Skip(1), (first, second) => second - first).Order()];
        return distances[distances.Length / 2];
    }

    /// <summary>
    ///  Makes one cell of each field of a kind wrong, just after its marks.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="track">The track.</param>
    /// <param name="side">The track's side.</param>
    /// <param name="field"><c>address</c> or <c>data</c>.</param>
    internal static void Damage(RecordedDisk35 disk, int track, int side, string field)
    {
        DiskTrack cells = disk.Track(track, side)?.Cells ?? throw new AssertFailedException("No track.");
        ulong mark = (disk.IsMfm, field) switch
        {
            (false, "address") => 0xD5AA96,
            (false, _) => 0xD5AAAD,
            (true, "address") => 0x4489_5554,
            _ => 0x4489_5545
        };

        ulong mask = disk.IsMfm ? 0xFFFF_FFFF : 0xFF_FFFF;
        ulong window = 0;
        int damaged = 0;
        for (int i = 0; i < cells.BitCount - 40; i++)
        {
            window = ((window << 1) | (cells.ReadBit(i) ? 1u : 0)) & mask;
            if (window != mark) { continue; }
            cells.WriteBit(i + 21, !cells.ReadBit(i + 21));
            damaged++;
        }

        damaged.Should().Be(disk.IsMfm ? 18 : 12);
    }
}
