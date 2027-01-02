// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Skip for the Commodore 64's and VIC-20's LOAD from a 1541: what it leaves is what the drive's own transfer leaves,
///  and what it can't take runs at Fast.
/// </summary>
[TestClass]
public class SerialDiskSkipTests
{
    private const ushort Start = 0x1100;

    // A full block holds 254 bytes of the file, the first two of which are its address.
    private const int BlockData = 254;

    /// <summary>
    ///  A skipped LOAD leaves the memory, the kernal's variables and the screen as a real one does, whatever the last
    ///  block holds, in a fraction of the time; and the drive then loads and saves as ever.
    /// </summary>
    /// <param name="computer">The machine.</param>
    /// <param name="drive">The drive.</param>
    /// <param name="length">The program's bytes, without its address.</param>
    [TestMethod]
    [DataRow("c64-1", "1541", 700)]
    [DataRow("c64-2", "1541", 2)]
    [DataRow("c64-3", "1541", BlockData - 2)]
    [DataRow("c64-3", "1541", BlockData - 1)]
    [DataRow("c64-3", "1541", 8000)]
    [DataRow("c64-pal", "1541", 2000)]
    [DataRow("vic20", "1541", 2500)]
    [DataRow("vic20", "1540", (2 * BlockData) - 2)]
    [DataRow("vic20-pal", "1541", (2 * BlockData) - 1)]
    public void SkipLeavesWhatTheTransferLeaves(string computer, string drive, int length)
    {
        byte[] program = Program(Start, length);
        SerialDiskComputer real = Load(MediaSpeed.Fast);
        SerialDiskComputer skipped = Load(MediaSpeed.Skip);
        real.Skips.Should().Be(0);
        skipped.Skips.Should().Be(1);
        skipped.FellBack.Should().BeFalse("finding the file is part of the skipped load");
        if (length >= 2000) { skipped.LoadCycles.Should().BeLessThan(real.LoadCycles * 2 / 3); }

        skipped.Peek(Start, length).Should().Equal(program.AsSpan(2).ToArray());
        skipped.Peek(Start, length + 16).Should().Equal(real.Peek(Start, length + 16));
        skipped.Peek(0x90, 1).Should().Equal(0x40);
        foreach ((int address, int count) in (ReadOnlySpan<(int, int)>)
            [(0x2B, 14), (0x90, 1), (0x93, 1), (0x98, 3), (0xAE, 2), (0xB7, 6)])
        {
            byte[] left = real.Peek(address, count);
            skipped.Peek(address, count).Should().Equal(left, $"${address:X2} is as LOAD leaves it");
        }

        skipped.Screen().Should().Be(real.Screen());

        // The DOS closed the file, and its channel, buffers and the bus are ready for more.
        skipped.Run("NEW\r10 OPEN15,8,15:INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\rRUN\r");
        skipped.Screen().Should().Contain("RESULT 0 OK");
        skipped.Run("SAVE\"AGAIN\",8\r");
        skipped.Run("NEW\rLOAD\"AGAIN\",8\r");
        skipped.Skips.Should().Be(2);
        skipped.Run("LIST\r");
        skipped.Screen().Should().Contain("10 OPEN15,8,15:INPUT#");

        // A LOAD in a program skips too, and BASIC then runs what it loaded, whose variables go where the first program
        // ended, so that one is the longer.
        string rem = new('X', 60);
        skipped.Run($"NEW\r5 PRINTCHR$(147)\r10 LOAD\"AGAIN\",8\r20 REM{rem}\rRUN\r");
        skipped.Skips.Should().Be(3);
        skipped.Screen().Should().Contain("RESULT 0 OK");

        SerialDiskComputer Load(MediaSpeed speed)
        {
            SerialDiskComputer made = new(computer, drive);
            made.Insert(Disk(program));
            made.Load("LOAD\"PROG\",8,1\r", speed);
            return made;
        }
    }

    /// <summary>
    ///  What isn't a plain LOAD of a good file into memory runs the drive, and says so.
    /// </summary>
    /// <param name="computer">The machine.</param>
    /// <param name="operation">What is done.</param>
    [TestMethod]
    [DataRow("c64-3", "directory")]
    [DataRow("c64-3", "verify")]
    [DataRow("c64-3", "not memory")]
    [DataRow("c64-3", "starts low")]
    [DataRow("c64-3", "another DOS")]
    [DataRow("vic20", "directory")]
    [DataRow("vic20", "verify")]
    [DataRow("vic20", "not memory")]
    public void OthersFallBack(string computer, string operation)
    {
        // The last bytes go to the 64's sprites' places, at $D000, or past the end of the VIC-20's memory, at $2000.
        ushort start = operation != "not memory" ? Start : computer == "vic20" ? (ushort)0x1FF0 : (ushort)0xCDB8;
        int length = 600;
        if (operation == "starts low")
        {
            // From the tape's buffer on to the screen's first lines, which alone could skip.
            start = 0x033C;
            length = 400;
        }

        byte[] program = Program(start, length);
        CommodoreDisk disk = Disk(program);
        SerialDiskComputer made = new(computer, otherDos: operation == "another DOS");
        made.Insert(disk);
        if (operation == "verify")
        {
            made.Load("LOAD\"PROG\",8,1\r", MediaSpeed.Skip);
            made.Skips.Should().Be(1);
        }

        int skips = made.Skips;
        made.Load(
            operation switch
            {
                "directory" => "LOAD\"$\",8\r",
                "verify" => "VERIFY\"PROG\",8,1\r",
                _ => "LOAD\"PROG\",8,1\r"
            },
            MediaSpeed.Skip);

        made.Skips.Should().Be(skips);
        made.FellBack.Should().BeTrue();
        string screen = made.Screen();
        if (operation == "verify") { screen.Should().Contain("OK"); }
        if (operation == "another DOS") { made.Peek(start, 600).Should().Equal(program.AsSpan(2).ToArray()); }
        if (operation == "directory")
        {
            made.Run("LIST\r");
            made.Screen().Should().Contain("\"PROG\"");
        }
    }

    /// <summary>
    ///  A later block the drive can't read leaves LOAD asking for its next byte without end, as it does on the machine,
    ///  with what came before it loaded.
    /// </summary>
    [TestMethod]
    public void DamagedBlockRunsTheDrive()
    {
        byte[] program = Program(Start, 900);
        SerialDiskComputer real = Load(MediaSpeed.Fast);
        SerialDiskComputer made = Load(MediaSpeed.Skip);
        made.Skips.Should().Be(0);
        made.FellBack.Should().BeTrue();
        made.Peek(Start, 900).Should().Equal(real.Peek(Start, 900)).And.NotEqual(program.AsSpan(2).ToArray());
        made.Peek(Start, BlockData - 2).Should().Equal(program.AsSpan(2, BlockData - 2).ToArray());
        made.Screen().Should().Be(real.Screen()).And.EndWith("LOADING");

        SerialDiskComputer Load(MediaSpeed speed)
        {
            CommodoreDisk disk = Disk(program);
            Damage(disk);
            SerialDiskComputer computer = new("c64-3");
            computer.Insert(disk);
            computer.Load("LOAD\"PROG\",8,1\r", speed, cycles: 12_000_000);
            return computer;
        }
    }

    /// <summary>
    ///  With the host's leave withheld, as while it types or a watchpoint is set, the same LOAD runs the drive.
    /// </summary>
    [TestMethod]
    public void HostCanForbidSkip()
    {
        SerialDiskComputer made = new("c64-3") { AllowSkip = false };
        made.Insert(Disk(Program(Start, 600)));
        made.Load("LOAD\"PROG\",8,1\r", MediaSpeed.Skip);
        made.Skips.Should().Be(0);
        made.FellBack.Should().BeTrue();
    }

    /// <summary>
    ///  The debugger stops at a breakpoint where a byte is ready before the transfer skips, and at one on its destination
    ///  after, and a session tells its client about the skip.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="ready">Where the kernal finds a byte ready.</param>
    /// <param name="after">Where it goes on.</param>
    [TestMethod]
    [DataRow("c64", "EE20", "F528")]
    [DataRow("vic20", "EF26", "F5BF")]
    [Timeout(120_000)]
    public void DebuggerStopsAroundTheSkip(string machine, string ready, string after)
    {
        string image = Path.Join(Path.GetTempPath(), Path.GetRandomFileName() + ".d64");
        try
        {
            CbmDosDisk disk = CbmDosDisk.Format("SKIP", "RC");
            disk.AddProgram("PROG", Program(Start, 1000));
            File.WriteAllBytes(image, disk.ToD64());
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = machine,
                ["sdkRoms"] = BasicNames.Inputs,
                ["disks"] = new JsonArray(image),
                ["bootSeconds"] = 3,
                ["sound"] = "off",
                ["speed"] = "max",
                ["stopOnEntry"] = true,
                ["diskSpeed"] = "skip"
            });

            Break(ready);
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("retro/type", new JsonObject { ["text"] = "LOAD\"PROG\",8,1\r" });
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped", TimeSpan.FromSeconds(60)).String("reason").Should().Be("instruction breakpoint");
            Pc().Should().StartWith($"${ready}");
            client.Request("next", new JsonObject { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            Pc().Should().NotStartWith($"${after}", "a step runs the kernal's instruction");

            Break(after);
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            JsonObject skipped = client.Event("retro/mediaSpeed");
            skipped.String("kind").Should().Be("disk");
            skipped.String("effective").Should().Be("skip");
            skipped.String("device").Should().Be("disk8");
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            Pc().Should().StartWith($"${after}");

            void Break(string address) => client.Request("setInstructionBreakpoints", new JsonObject
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{address}" })
            });

            string Pc() => client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result") ?? "";
        }
        finally
        {
            File.Delete(image);
        }
    }

    /// <summary>
    ///  A track's sectors read as written, whatever cell it starts at, but not one with a bad cell in its data, one
    ///  there twice or any of another disk.
    /// </summary>
    [TestMethod]
    public void TracksReadAsTheDosWould()
    {
        const int track = 18;
        int sectors = GcrLayout.SectorsOn(track);
        byte[] data = Program(0, (sectors * GcrLayout.SectorSize) - 2);
        (byte[] bits, int count) = GcrLayout.WriteTrack(track, data, ((byte)'R', (byte)'C'));
        ReadOnlySpan<byte> id = "RC"u8;

        foreach (int turn in (ReadOnlySpan<int>)[0, 5, 77, count / 2, count - 3])
        {
            Check(GcrLayout.ReadSectors(Turned(bits, count, turn), count, track, sectors, id), lost: -1);
        }

        GcrLayout.ReadSectors(bits, count, track, sectors, "CR"u8).Should().AllSatisfy(sector => sector.Should().BeNull());
        GcrLayout.ReadSectors(bits, count, track + 1, sectors, id).Should().AllSatisfy(sector => sector.Should().BeNull());
        GcrLayout.ReadSectors([], 0, track, sectors, id).Should().AllSatisfy(sector => sector.Should().BeNull());

        // Sync, header, gap and sync come to 40 + 60 + 90 + 40 cells, so cell 1000 is in sector 0's data.
        bits[1000 / 8] ^= 0x80;
        Check(GcrLayout.ReadSectors(bits, count, track, sectors, id), lost: 0);

        // The DOS compares the first cells of the gap after a header's ID too, here sector 0's.
        (bits, count) = GcrLayout.WriteTrack(track, data, ((byte)'R', (byte)'C'));
        bits[(40 + 60) / 8] ^= 0x08;
        Check(GcrLayout.ReadSectors(bits, count, track, sectors, id), lost: 0);

        // The track's sector 1 in sector 2's place: a second sector 1, and no sector 2.
        (bits, count) = GcrLayout.WriteTrack(track, data, ((byte)'R', (byte)'C'));
        int length = SectorCells();
        byte[] twice = [.. bits];
        for (int i = 0; i < length; i++) { Put(twice, (2 * length) + i, Cell(bits, length + i)); }
        byte[]?[] read = GcrLayout.ReadSectors(twice, count, track, sectors, id);
        read[1].Should().BeNull();
        read[2].Should().BeNull();
        read[0].Should().NotBeNull();
        read[3].Should().NotBeNull();

        void Check(byte[]?[] found, int lost)
        {
            found.Should().HaveCount(sectors);
            for (int sector = 0; sector < sectors; sector++)
            {
                byte[]? expected = sector == lost
                    ? null
                    : data[(sector * GcrLayout.SectorSize)..((sector + 1) * GcrLayout.SectorSize)];

                found[sector].Should().Equal(expected);
            }
        }

        // From one sync's start to the next's, two syncs to a sector.
        int SectorCells()
        {
            List<int> starts = [];
            for (int i = 1, ones = 0; i < count && starts.Count < 4; i++)
            {
                ones = Cell(bits, i) ? ones + 1 : 0;
                if (ones == 30) { starts.Add(i); }
            }

            return starts[3] - starts[1];
        }
    }

    private static bool Cell(ReadOnlySpan<byte> bits, int cell) => (bits[cell >> 3] & (0x80 >> (cell & 7))) != 0;

    private static void Put(Span<byte> bits, int cell, bool value)
    {
        byte mask = (byte)(0x80 >> (cell & 7));
        if (value) { bits[cell >> 3] |= mask; }
        else { bits[cell >> 3] &= (byte)~mask; }
    }

    private static byte[] Turned(ReadOnlySpan<byte> bits, int count, int by)
    {
        byte[] turned = new byte[bits.Length];
        for (int i = 0; i < count; i++) { Put(turned, i, Cell(bits, (i + by) % count)); }
        return turned;
    }

    private static byte[] Program(ushort start, int length)
    {
        byte[] program = new byte[length + 2];
        new Random(1541).NextBytes(program);
        program[0] = (byte)start;
        program[1] = (byte)(start >> 8);
        return program;
    }

    private static CommodoreDisk Disk(byte[] program)
    {
        CbmDosDisk disk = CbmDosDisk.Format("SKIP", "RC");
        disk.AddProgram("PROG", program);
        return disk.ToDisk();
    }

    // Spoils one cell of the program's third block, which the drive then can't read.
    private static void Damage(CommodoreDisk disk)
    {
        CbmDosDisk files = CbmDosDisk.FromD64(D64Format.Write(disk).Image);
        int third = files.SectorsOf(files.Files[0]).Sectors[2];
        int track = Enumerable.Range(1, GcrLayout.Tracks).Last(track => GcrLayout.FirstSector(track) <= third);
        int sector = third - GcrLayout.FirstSector(track);
        int place = (track - 1) * 2;
        int count = disk.BitCount(place);
        for (int cell = 0; cell < count; cell += 1000)
        {
            byte[] bits = disk.Track(place).ToArray();
            Put(bits, cell, !Cell(bits, cell));
            byte[]?[] read = GcrLayout.ReadSectors(bits, count, track, GcrLayout.SectorsOn(track), "RC"u8);
            if (read[sector] is null && read.Count(one => one is null) == 1)
            {
                disk.SetTrack(place, bits, count, disk.Zone(place));
                return;
            }
        }

        Assert.Fail("No cell of the block was found.");
    }
}
