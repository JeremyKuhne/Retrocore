// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The 1541's gate array on its own, with no ROMs: with no disk its bit counter still runs while the motor does, so
///  BYTE READY pulses each eighth bit while SOE lets it; with a track written for the test, it reads the track's
///  bytes, and noise where the track has no flux for a while.
/// </summary>
[TestClass]
public class Cbm1541GateArrayTests
{
    /// <summary>
    ///  SOE going low while BYTE READY is low raises it, and the next run counts that change, so the drive passes it
    ///  to CA1 and SO rather than losing the edge.
    /// </summary>
    [TestMethod]
    public void SoeRaisingByteReadyIsCounted()
    {
        (CommodoreFloppyDrive drive, Cbm1541GateArray gate) = Running();
        RunToByteReady(gate);

        gate.ByteReadyEnabled = false;
        gate.ByteReady.Should().BeTrue("SOE low holds BYTE READY high");
        gate.Advance(ticks: 16);
        gate.ByteReadyChanges.Should().Be(1, "the rise SOE made is counted, and BYTE READY stays high");
        drive.Motor.Should().BeTrue();
    }

    /// <summary>
    ///  The motor stopping while BYTE READY is low raises it, and that is counted too.
    /// </summary>
    [TestMethod]
    public void MotorStoppingRaisesByteReady()
    {
        (CommodoreFloppyDrive drive, Cbm1541GateArray gate) = Running();
        RunToByteReady(gate);

        drive.Motor = false;
        gate.Advance(ticks: 16);
        gate.ByteReady.Should().BeTrue();
        gate.ByteReadyChanges.Should().Be(1);
    }

    /// <summary>
    ///  Recorded data, whose longest gaps between flux changes are GCR's two zeros, reads the same on every turn: at
    ///  zone 0, the slowest, those gaps last 12 µs, short of where the read amplifier starts taking noise for flux.
    /// </summary>
    [TestMethod]
    public void RecordedDataReadsWhole()
    {
        byte[] data = [0x49, 0x24, 0x92, 0x49, 0x52, 0x94, 0xA5, 0x29];
        List<byte[]> turns = ReadTurns(data, gap: 0, turns: 3);
        foreach (byte[] turn in turns)
        {
            turn.Should().Equal(data, "flux every third cell at most never meets the noise");
        }
    }

    /// <summary>
    ///  A run of zeros longer than the noise waits for, as where a track's ends were joined, reads differently from
    ///  turn to turn, while the data before it reads whole; and a new gate array, its noise seeded the same, reads the
    ///  same turns again.
    /// </summary>
    [TestMethod]
    public void LongGapReadsDifferentlyEachTurn()
    {
        byte[] data = [0x49, 0x24, 0x92, 0x49, 0x52, 0x94, 0xA5, 0x29];
        List<byte[]> turns = ReadTurns(data, gap: 16, turns: 4);
        foreach (byte[] turn in turns)
        {
            turn[..data.Length].Should().Equal(data);
        }

        int framings = turns.Select(turn => Convert.ToHexString(turn[data.Length..])).Distinct().Count();
        framings.Should().BeGreaterThan(1, "the noise frames the gap differently on different turns");
        foreach (byte[] turn in turns)
        {
            turn[data.Length..].Should().Contain(b => b != 0, "noise reads as ones");
        }

        List<byte[]> again = ReadTurns(data, gap: 16, turns: 4);
        again.Select(Convert.ToHexString).Should().Equal(turns.Select(Convert.ToHexString), "the noise is seeded");
    }

    // Reads a zone 0 track of a sync, the data, the gap's zero bytes and filler, collecting the bytes after the sync
    // on each turn: the data's and the gap's.
    private static List<byte[]> ReadTurns(byte[] data, int gap, int turns)
    {
        (CommodoreFloppyDrive drive, Cbm1541GateArray gate) = Running();
        int bits = GcrLayout.TrackBits(zone: 0);
        byte[] track = new byte[bits / 8];
        track.AsSpan().Fill(0x55);
        track.AsSpan(0, 5).Fill(0xFF);
        data.CopyTo(track, 5);
        track.AsSpan(5 + data.Length, gap).Clear();
        CommodoreDisk disk = CommodoreDisk.Blank();
        disk.SetTrack(drive.Position, track, bits, zone: 0);
        drive.Insert(disk, "test", "g64");
        gate.Zone = 0;

        List<byte[]> read = [];
        List<byte> bytes = [];
        bool wasSync = false;

        // A turn is 200,000 microseconds; a reader that never finds its bytes fails rather than running on.
        for (int microsecond = 0; read.Count < turns; microsecond++)
        {
            if (microsecond > (turns + 2) * 220_000) { Assert.Fail($"Only {read.Count} of {turns} turns read."); }

            gate.Advance(ticks: 16);
            if (wasSync && gate.Sync)
            {
                bytes.Clear();
            }
            else if (bytes.Count < data.Length + gap && gate.ByteReadyChanges > 0 && !gate.ByteReady && gate.Sync)
            {
                bytes.Add(gate.ByteData);
                if (bytes.Count == data.Length + gap) { read.Add([.. bytes]); }
            }

            wasSync = !gate.Sync;
        }

        return read;
    }

    // A single drive with its motor on, reading, and its gate array with SOE high.
    private static (CommodoreFloppyDrive Drive, Cbm1541GateArray Gate) Running()
    {
        CommodoreFloppyDrive drive = new("disk8", "Drive 8", "8", "A 1541", "Its gate array", ["g64", "d64"], drive: 0);
        Cbm1541GateArray gate = new(drive) { ReadSelect = true, ByteReadyEnabled = true };
        drive.Motor = true;
        gate.Advance(ticks: 16);
        return (drive, gate);
    }

    // Runs a microsecond at a time until BYTE READY is low after a run.
    private static void RunToByteReady(Cbm1541GateArray gate)
    {
        for (int microsecond = 0; microsecond < 1000 && gate.ByteReady; microsecond++) { gate.Advance(ticks: 16); }
        gate.ByteReady.Should().BeFalse("a byte's worth of bits has passed");
    }
}
