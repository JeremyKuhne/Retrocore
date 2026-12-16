// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The 4040's read/write logic on its own, with the GCR PROM from MAME's <c>c4040</c> set: it reads and writes
///  tracks, and reads noise where a track has no flux for a while.
/// </summary>
[TestClass]
public class Cbm4040FdcTests
{
    private static byte[] Gcr()
    {
        string path = Path.Join(PetMachineTests.RomRoot, "c4040", "901467.uk6");
        if (!File.Exists(path)) { Assert.Inconclusive("Set RETROCORE_PET_ROMS to a folder with MAME's c4040 set."); }
        return File.ReadAllBytes(path);
    }

    /// <summary>
    ///  A write the write-protect tab holds up resumes under the head, not where it stopped: the cells that turned past
    ///  meanwhile stay as they were.
    /// </summary>
    [TestMethod]
    public void AWriteResumesUnderTheHead()
    {
        CommodoreDisk disk = CommodoreDisk.Blank();
        CommodoreFloppyDrive drive0 = new(8, drive: 0, "4040");
        CommodoreFloppyDrive drive1 = new(8, drive: 1, "4040");
        drive0.Insert(disk, "blank", "D64", changed: true);
        drive0.Motor = true;
        Cbm4040Fdc fdc = new(Gcr(), drive0, drive1) { Zone = 3, ModeSelect = true, WriteData = 0xFF };
        fdc.ReadSelect = false;
        int count = disk.BitCount(0);
        int Cell() => (int)(drive0.Angle * count / CommodoreFloppyDrive.TicksPerTurn);

        // Sync ones for a while, then a stretch with the tab covered, then on again.
        for (int microsecond = 0; microsecond < 2_000; microsecond++) { fdc.Advance(ticks: 16); }
        int stopped = Cell();
        disk.IsWriteProtected = true;
        for (int microsecond = 0; microsecond < 2_000; microsecond++) { fdc.Advance(ticks: 16); }
        int resumed = Cell();
        disk.IsWriteProtected = false;
        for (int microsecond = 0; microsecond < 500; microsecond++) { fdc.Advance(ticks: 16); }

        IEnumerable<int> before = Enumerable.Range(stopped - 40, 20);
        IEnumerable<int> covered = Enumerable.Range(stopped + 8, resumed - stopped - 16);
        IEnumerable<int> after = Enumerable.Range(resumed + 8, 20);
        before.Should().Contain(cell => disk.Read(0, cell), "the first stretch wrote ones");
        covered.Should().NotContain(cell => disk.Read(0, cell), "nothing was written while the tab was covered");
        after.Should().Contain(cell => disk.Read(0, cell), "the write resumed under the head");
    }

    /// <summary>
    ///  Recorded data, whose longest gaps between flux changes are GCR's two zeros, reads the same on every turn: at
    ///  zone 0, the slowest, those gaps last 12 µs, short of where the read amplifier starts taking noise for flux.
    /// </summary>
    [TestMethod]
    public void RecordedDataReadsWhole()
    {
        List<string> turns = ReadTurns(gap: 0, turns: 3);
        foreach (string turn in turns)
        {
            turn.Should().Be(Bits(Data), "flux every third cell at most never meets the noise");
        }
    }

    /// <summary>
    ///  A run of zeros longer than the noise waits for, as where a track's ends were joined, reads differently from
    ///  turn to turn, while the data before it reads whole.
    /// </summary>
    [TestMethod]
    public void LongGapReadsDifferentlyEachTurn()
    {
        List<string> turns = ReadTurns(gap: 16, turns: 4);
        string data = Bits(Data);
        foreach (string turn in turns)
        {
            turn[..data.Length].Should().Be(data);
        }

        turns.Select(turn => turn[data.Length..]).Distinct().Count()
            .Should().BeGreaterThan(1, "the noise frames the gap differently on different turns");
    }

    /// <summary>
    ///  New electronics, their noise seeded as they reset, read a long gap's turns the same again.
    /// </summary>
    [TestMethod]
    public void SeededNoiseRepeats()
    {
        List<string> turns = ReadTurns(gap: 16, turns: 4);
        ReadTurns(gap: 16, turns: 4).Should().Equal(turns, "the noise is seeded");
    }

    // Bytes whose bits leave two zeros between ones at most, as GCR does.
    private static readonly byte[] Data = [0x49, 0x24, 0x92, 0x49, 0x52, 0x94, 0xA5, 0x29];

    private static string Bits(IEnumerable<byte> bytes) =>
        string.Concat(bytes.Select(b => Convert.ToString(b, 2).PadLeft(8, '0')));

    // Reads a zone 0 track of a sync, the data, the gap's zero bytes and filler, collecting the bits after the sync
    // on each turn, as the shift register holds them at each READY: the data's and the gap's.
    private static List<string> ReadTurns(int gap, int turns)
    {
        CommodoreFloppyDrive drive0 = new(8, drive: 0, "4040");
        CommodoreFloppyDrive drive1 = new(8, drive: 1, "4040");
        int bits = GcrLayout.TrackBits(zone: 0);
        byte[] track = new byte[bits / 8];
        track.AsSpan().Fill(0x55);
        track.AsSpan(0, 5).Fill(0xFF);
        Data.CopyTo(track, 5);
        track.AsSpan(5 + Data.Length, gap).Clear();
        CommodoreDisk disk = CommodoreDisk.Blank();
        disk.SetTrack(drive0.Position, track, bits, zone: 0);
        drive0.Insert(disk, "test", "g64");
        drive0.Motor = true;
        Cbm4040Fdc fdc = new(Gcr(), drive0, drive1) { ReadSelect = true, Zone = 0 };

        int wanted = (Data.Length + gap) * 8;
        List<string> read = [];
        string? turn = null;
        bool wasSync = false;

        // A turn is 200,000 microseconds; a reader that never finds its bits fails rather than running on.
        for (int microsecond = 0; read.Count < turns; microsecond++)
        {
            if (microsecond > (turns + 2) * 220_000) { Assert.Fail($"Only {read.Count} of {turns} turns read."); }

            fdc.Advance(ticks: 16);
            if (wasSync && fdc.Sync)
            {
                turn = "";
            }
            else if (turn is not null && fdc.ReadyChanges >= 2 && fdc.Sync)
            {
                turn += Convert.ToString(fdc.ShiftRegister, 2).PadLeft(10, '0');
                if (turn.Length >= wanted)
                {
                    read.Add(turn[..wanted]);
                    turn = null;
                }
            }

            wasSync = !fdc.Sync;
        }

        return read;
    }

    /// <summary>
    ///  Reading a track at its zone's speed, each READY after sync gives the next byte of every sector.
    /// </summary>
    /// <param name="track">The track.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(18)]
    [DataRow(25)]
    [DataRow(35)]
    public void ReadsEveryByte(int track)
    {
        byte[] image = new byte[D64Format.Size];
        Random random = new(track);
        random.NextBytes(image);
        CommodoreDisk disk = D64Format.Read(image);

        CommodoreFloppyDrive drive0 = new(8, drive: 0, "4040");
        CommodoreFloppyDrive drive1 = new(8, drive: 1, "4040");
        drive0.Insert(disk, "random", "D64");
        drive0.Motor = true;
        for (int step = 0; step < (track - 1) * 2; step++) { drive0.Step(step + 1); }
        drive0.Position.Should().Be((track - 1) * 2);

        Cbm4040Fdc fdc = new(Gcr(), drive0, drive1) { ReadSelect = true, Zone = GcrLayout.Zone(track) };

        // After each sync, the bytes up to the next.
        List<List<byte>> blocks = [];
        List<byte>? block = null;
        bool wasSync = false;
        for (int microsecond = 0; microsecond < 200_000 * 2; microsecond++)
        {
            fdc.Advance(ticks: 16);
            bool sync = !fdc.Sync;
            if (sync && !wasSync)
            {
                block = [];
                blocks.Add(block);
            }

            wasSync = sync;
            if (fdc.ReadyChanges >= 2) { block?.Add(fdc.ReadData); }
        }

        int sectors = GcrLayout.SectorsOn(track);
        int offset = GcrLayout.FirstSector(track) * 256;
        HashSet<int> good = [];
        for (int index = 0; index + 1 < blocks.Count; index++)
        {
            List<byte> header = blocks[index];
            if (header.Count < 6 || header[0] != 0x08) { continue; }
            int sector = header[2];
            header[3].Should().Be((byte)track);
            List<byte> data = blocks[index + 1];
            data.Count.Should().BeGreaterThan(257, $"sector {sector}'s data block is read whole");
            data[0].Should().Be(0x07);
            data.Skip(1).Take(256).Should().Equal(image.AsSpan(offset + (sector * 256), 256).ToArray(), $"sector {sector}");
            good.Add(sector);
        }

        good.Should().BeEquivalentTo(Enumerable.Range(0, sectors), "every sector reads, each counted once");
    }

    /// <summary>
    ///  Bytes written at a zone's speed, a sync mark then GCR, read back as written.
    /// </summary>
    /// <param name="track">The track.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(18)]
    [DataRow(25)]
    [DataRow(35)]
    public void WritesAndReadsBack(int track)
    {
        CommodoreDisk disk = CommodoreDisk.Blank();
        CommodoreFloppyDrive drive0 = new(8, drive: 0, "4040");
        CommodoreFloppyDrive drive1 = new(8, drive: 1, "4040");
        drive0.Insert(disk, "blank", "D64");
        drive0.Motor = true;
        for (int step = 0; step < (track - 1) * 2; step++) { drive0.Step(step + 1); }

        Cbm4040Fdc fdc = new(Gcr(), drive0, drive1) { Zone = GcrLayout.Zone(track) };
        Random random = new(track);
        byte[] payload = new byte[3000];
        random.NextBytes(payload);

        // As a data block does, start with a byte whose code starts with a 0, which ends the sync.
        payload[0] = 0x07;

        // Five sync bytes with MODE SEL high, then the payload encoded.
        fdc.ReadSelect = false;
        fdc.ModeSelect = true;
        fdc.WriteData = 0xFF;
        int sent = 0;
        while (sent < 5 + payload.Length + 2)
        {
            fdc.Advance(ticks: 16);
            if (fdc.ReadyChanges < 2) { continue; }
            sent++;
            if (sent >= 5)
            {
                fdc.ModeSelect = false;
                fdc.WriteData = payload[Math.Min(sent - 5, payload.Length - 1)];
            }
        }

        {
            int position = drive0.Position;
            int count = disk.BitCount(position);
            byte[] bits = disk.Track(position).ToArray();
            bool Bit(int p) => (bits[(p % count) >> 3] & (0x80 >> ((p % count) & 7))) != 0;
            int ones = 0;
            int at = 0;
            while (at < count * 2)
            {
                if (Bit(at)) { ones++; }
                else if (ones >= 10) { break; }
                else { ones = 0; }
                at++;
            }

            string got = "";
            string want = "";
            for (int n = 0; n < 8; n++)
            {
                int code = 0;
                for (int i = 0; i < 10; i++) { code = (code << 1) | (Bit(at++) ? 1 : 0); }
                got += $" {code:X3}";
                want += $" {GcrLayout.Encode(payload[n]):X3}";
            }

            got.Should().Be(want, $"sync of {ones} ends at {at - 80}, count {count}");
        }

        fdc.ReadSelect = true;
        List<byte>? read = null;
        bool wasSync = false;
        for (int microsecond = 0; microsecond < 400_000; microsecond++)
        {
            fdc.Advance(ticks: 16);
            bool sync = !fdc.Sync;
            if (sync && !wasSync && read is null) { read = []; }
            wasSync = sync;
            if (fdc.ReadyChanges >= 2 && read is not null && read.Count < payload.Length) { read.Add(fdc.ReadData); }
        }

        read.Should().NotBeNull();
        read.Should().Equal(payload);
    }
}
