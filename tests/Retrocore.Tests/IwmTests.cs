// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The IWM's registers against its specification, revision 19 (Apple, 1982).
/// </summary>
[TestClass]
public class IwmTests
{
    private const int SlowCell = 28;
    private const int FastCell = 14;
    private const byte FastAsynchronous = 0x0F;

    // The times of a run of bits' 1s, each in the middle of its cell, from a time.
    private static IEnumerable<int> Pulses(int start, int cell, string bits) =>
        Enumerable.Range(0, bits.Length).Where(i => bits[i] == '1').Select(i => start + (cell / 2) + (i * cell));

    // The bits written, from the cell the first 1 is in.
    private static string Bits(List<int> times, int cell) =>
        "1" + string.Concat(times.Zip(times.Skip(1), (from, to) => new string('0', ((to - from) / cell) - 1) + "1"));

    private static Iwm Running(IwmTestDrives drives, byte mode)
    {
        Iwm iwm = new() { Drives = drives };
        iwm.Read(0x0D, now: 0);
        iwm.Write(0x0F, mode, now: 0);
        iwm.Read(0x0E, now: 0);
        iwm.Read(0x0C, now: 0);
        iwm.Read(0x09, now: 0);
        return iwm;
    }

    /// <summary>
    ///  In slow, synchronous mode the register shows the byte as it shifts in, and a whole one for two cells and four
    ///  of the chip's clocks [1, "Technical Description"].
    /// </summary>
    [TestMethod]
    public void SynchronousReadsShowTheByteAsItComes()
    {
        IwmTestDrives drives = new();
        drives.Pulses.AddRange(Pulses(0, SlowCell, "11010101" + "10010110"));
        Iwm iwm = Running(drives, mode: 0);
        ulong whole = (7 * SlowCell) + (SlowCell / 2);
        iwm.Read(0x0C, now: whole - 1).Should().Be(0b0110_1010);
        iwm.Read(0x0C, now: whole).Should().Be(0xD5);
        iwm.Read(0x0C, now: whole + (2 * SlowCell) + 7).Should().Be(0xD5);
        iwm.Read(0x0C, now: whole + (2 * SlowCell) + 8).Should().Be(0b1);

        // The byte's last bit is a 0, which is certain half a cell after its middle.
        iwm.Read(0x0C, now: whole + (8 * SlowCell) + (SlowCell / 2)).Should().Be(0x96);
    }

    /// <summary>
    ///  In fast, asynchronous mode the register holds a whole byte until 14 clocks after it is read, and a transition
    ///  can be up to half a cell early or late: from 7 to 20 clocks after the last it is a 1, and from 21 to 34 a 1
    ///  after a 0 [1, "Read data bit cell windows"].
    /// </summary>
    [TestMethod]
    public void AsynchronousReadsHoldTheByte()
    {
        IwmTestDrives drives = new();
        int[] gaps = [10, 7, 20, 21, 34];
        int time = 0;
        foreach (int gap in gaps) { drives.Pulses.Add(time += gap); }
        Iwm iwm = Running(drives, FastAsynchronous);
        iwm.Read(0x0C, now: (ulong)time + 20).Should().Be(0, "7 bits have come");
        iwm.Read(0x0C, now: (ulong)time + 100).Should().Be(0b1110_1010);
        iwm.Read(0x0C, now: (ulong)time + 113).Should().Be(0b1110_1010);
        iwm.Read(0x0C, now: (ulong)time + 114).Should().Be(0);
    }

    /// <summary>
    ///  In synchronous mode a byte written every 32 of the processor's cycles is sent without a gap, and each 4 more
    ///  put a 0 after it, as a Disk II's self-sync bytes need.
    /// </summary>
    [TestMethod]
    public void SynchronousWritesFollowTheProgram()
    {
        IwmTestDrives drives = new();
        Iwm iwm = Running(drives, mode: 0);
        iwm.Read(0x0D, now: 1000);
        iwm.Write(0x0F, 0xFF, now: 1000);
        iwm.Write(0x0D, 0xFF, now: 1000 + (40 * 7));

        // One of the Mega II's cycles is longer.
        iwm.Write(0x0D, 0xD5, now: 1000 + (72 * 7) + 1);
        iwm.Write(0x0D, 0xAB, now: 1000 + (104 * 7) + 1);
        iwm.Read(0x0E, now: 1000 + (136 * 7) + 1);
        Bits(drives.Written, SlowCell).Should().Be("1111111100" + "11111111" + "11010101" + "10101011");
        iwm.Run(now: 10_000);
        drives.WritingClocks.Should().Be((136 * 7) + 1);
    }

    /// <summary>
    ///  In asynchronous mode the chip takes a byte from its buffer every eight cells, from seven clocks after writing
    ///  starts, shows when the buffer is empty, and stops writing when it is still empty then, until L7 is cleared
    ///  [1, "Handshake register"].
    /// </summary>
    [TestMethod]
    public void AsynchronousWritesWaitForTheBuffer()
    {
        IwmTestDrives drives = new();
        Iwm iwm = Running(drives, FastAsynchronous);
        iwm.Read(0x0D, now: 1000);
        iwm.Write(0x0F, 0xD5, now: 1000);
        iwm.Read(0x0C, now: 1006).Should().Be(0x7F, "the byte is still in the buffer");
        iwm.Read(0x0C, now: 1007).Should().Be(0xFF);
        iwm.Write(0x0D, 0xAB, now: 1050);
        iwm.Read(0x0C, now: 1007 + (8 * FastCell) - 1).Should().Be(0x7F);
        iwm.Read(0x0C, now: 1007 + (8 * FastCell)).Should().Be(0xFF);
        iwm.Read(0x0C, now: 1007 + (16 * FastCell) - 1).Should().Be(0xFF);
        iwm.Read(0x0C, now: 1007 + (16 * FastCell)).Should().Be(0xBF, "an underrun");
        Bits(drives.Written, FastCell).Should().Be("11010101" + "10101011");
        iwm.Run(now: 5000);
        drives.WritingClocks.Should().Be(7 + (16 * FastCell));
        iwm.Read(0x0E, now: 5000);
        iwm.Read(0x0D, now: 5000);
        iwm.Read(0x0F, now: 5000);
        (iwm.Read(0x0C, now: 5000) & 0x40).Should().Be(0x40);
    }

    /// <summary>
    ///  Writing needs L7 and a drive enabled, in either order [State register], and starts with nothing left of a
    ///  byte that an earlier write did not finish.
    /// </summary>
    [TestMethod]
    public void WritingStartsAfresh()
    {
        IwmTestDrives drives = new();
        Iwm iwm = new() { Drives = drives };
        iwm.Read(0x0D, now: 0);
        iwm.Write(0x0F, value: 0x08, now: 0);
        iwm.Read(0x09, now: 0);
        iwm.Write(0x0F, value: 0xFF, now: 0);
        iwm.Run(now: 2 * FastCell);
        drives.WritingClocks.Should().Be(2 * FastCell);
        drives.Written.Should().HaveCount(2);

        iwm.Read(0x0E, now: 2 * FastCell);
        iwm.Read(0x0F, now: 3 * FastCell);
        iwm.Run(now: 20 * FastCell);
        drives.Written.Should().HaveCount(2);
    }

    /// <summary>
    ///  The drives hear of the phases and the enabled drive as they change, and of the timer's end when the time is
    ///  next given.
    /// </summary>
    [TestMethod]
    public void DrivesFollowTheLines()
    {
        IwmTestDrives drives = new();
        Iwm iwm = new() { Drives = drives };
        iwm.Read(0x05, now: 0);
        iwm.Read(0x05, now: 0);
        iwm.Read(0x09, now: 0);
        iwm.Read(0x0B, now: 0);
        iwm.Read(0x08, now: 0);
        iwm.Run(Iwm.TimerClocks - 1);
        drives.Lines.Should().Equal((4, 0), (4, 1), (4, 2));
        iwm.Run(Iwm.TimerClocks);
        drives.Lines.Should().Equal((4, 0), (4, 1), (4, 2), (4, 0));
        drives.Waited.Should().Be(0);
        iwm.Run(Iwm.TimerClocks + 50);
        drives.Waited.Should().Be(50);
        iwm.Read(0x09, now: Iwm.TimerClocks + 60);
        iwm.Run(Iwm.TimerClocks + 100);
        drives.Waited.Should().Be(60);
        iwm.Read(0x08, now: Iwm.TimerClocks + 100);
        iwm.Run((2 * Iwm.TimerClocks) + 130);
        drives.Waited.Should().Be(90);
    }

    /// <summary>
    ///  L6 and L7 choose the register, the data, the status or the handshake, and the data reads all ones while no
    ///  drive is enabled [State register].
    /// </summary>
    [TestMethod]
    public void StateChoosesTheRegister()
    {
        IwmTestDrives drives = new() { Sense = true };
        Iwm iwm = new() { Drives = drives };
        iwm.Read(0x0E, now: 0).Should().Be(0xFF, "no drive is enabled");
        iwm.Read(0x0D, now: 0);
        iwm.Read(0x0E, now: 0).Should().Be(0x80, "status: SENSE high, no drive enabled, mode 0");
        drives.Sense = false;
        iwm.Read(0x0E, now: 0).Should().Be(0x00);
        iwm.Read(0x0F, now: 0);
        iwm.Read(0x0C, now: 0).Should().Be(0xBF, "handshake: ready, underrun, bits 0-5 ones");
        iwm.Read(0x0E, now: 0).Should().Be(0xFF);
        iwm.Read(0x09, now: 0);
        iwm.Read(0x0E, now: 0).Should().Be(0x00, "the data register, with no pulses");
    }

    /// <summary>
    ///  The mode is written with L6 and L7 set and no drive enabled, and reads in the status register's low five bits.
    /// </summary>
    [TestMethod]
    public void ModeIsWrittenOnlyWithNoDriveEnabled()
    {
        Iwm iwm = new();
        iwm.Read(0x0D, now: 0);
        iwm.Write(0x0F, 0xEF, now: 0);
        iwm.Mode.Should().Be(0x0F);
        iwm.Read(0x0E, now: 0).Should().Be(0x8F);

        iwm.Read(0x09, now: 0);
        iwm.EnabledDrive.Should().Be(1);
        iwm.Write(0x0F, 0x02, now: 0);
        iwm.Mode.Should().Be(0x0F);
        iwm.Read(0x0E, now: 0).Should().Be(0xAF, "bit 5: a drive is enabled");

        iwm.Reset();
        iwm.Mode.Should().Be(0);
        iwm.EnabledDrive.Should().Be(0);
    }

    /// <summary>
    ///  Each phase follows its two addresses, and Drive-Sel chooses the drive.
    /// </summary>
    [TestMethod]
    public void PhasesAndDriveFollowTheirAddresses()
    {
        Iwm iwm = new();
        iwm.Read(0x01, now: 0);
        iwm.Read(0x07, now: 0);
        iwm.Phases.Should().Be(0b1001);
        iwm.Write(0x00, 0, now: 0);
        iwm.Phases.Should().Be(0b1000);
        iwm.Read(0x0B, now: 0);
        iwm.EnabledDrive.Should().Be(0);
        iwm.Read(0x09, now: 0);
        iwm.EnabledDrive.Should().Be(2);
    }

    /// <summary>
    ///  A drive stays enabled for the timer's 2^23 clocks after L Motor-On is cleared, or not at all with the timer
    ///  off [Mode register].
    /// </summary>
    [TestMethod]
    public void TimerHoldsTheDriveEnabled()
    {
        Iwm iwm = new();
        iwm.Read(0x09, now: 100);
        iwm.Read(0x0D, now: 100);
        (iwm.Read(0x08, now: 1000) & 0x20).Should().Be(0x20);
        (iwm.Read(0x0E, now: 1000 + Iwm.TimerClocks - 1) & 0x20).Should().Be(0x20);
        (iwm.Read(0x0E, now: 1000 + Iwm.TimerClocks) & 0x20).Should().Be(0);

        iwm.Write(0x0F, 0x04, now: 20_000_000);
        iwm.Read(0x09, now: 20_000_000);
        (iwm.Read(0x0E, now: 20_000_000) & 0x20).Should().Be(0x20);
        (iwm.Read(0x08, now: 20_000_000) & 0x20).Should().Be(0);
        iwm.EnabledDrive.Should().Be(0);

        // Turning the timer on again does not bring the drive back.
        iwm.Write(0x0F, 0x00, now: 20_000_000);
        iwm.Mode.Should().Be(0);
        iwm.EnabledDrive.Should().Be(0);
    }
}
