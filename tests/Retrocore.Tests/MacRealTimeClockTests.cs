// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's clock chip against <i>Inside Macintosh</i>, volume III, "The Real-Time Clock", and the 256-byte
///  part's command as the Apple IIgs's ROM 01 gives it.
/// </summary>
[TestClass]
public class MacRealTimeClockTests
{
    private static void Send(MacRealTimeClock clock, params ReadOnlySpan<byte> values)
    {
        foreach (byte value in values)
        {
            for (int bit = 7; bit >= 0; bit--) { clock.ClockIn(((value >> bit) & 1) != 0); }
        }
    }

    private static byte Receive(MacRealTimeClock clock)
    {
        int value = 0;
        for (int bit = 0; bit < 8; bit++) { value = (value << 1) | (clock.ClockOut() ? 1 : 0); }
        return (byte)value;
    }

    // One command, with the chip enabled for it alone.
    private static void Command(MacRealTimeClock clock, params ReadOnlySpan<byte> values)
    {
        clock.Enabled = true;
        Send(clock, values);
        clock.Enabled = false;
    }

    private static byte Query(MacRealTimeClock clock, params ReadOnlySpan<byte> values)
    {
        clock.Enabled = true;
        Send(clock, values);
        byte value = Receive(clock);
        clock.Enabled = false;
        return value;
    }

    /// <summary>
    ///  The four seconds registers are commands <c>z0000001</c> to <c>z0001101</c>, the lowest byte first.
    /// </summary>
    [TestMethod]
    public void SecondsAreReadAndWrittenByTheByte()
    {
        MacRealTimeClock clock = new() { Seconds = 0x1234_56FF };
        clock.Tick();
        Query(clock, 0x81).Should().Be(0x00);
        Query(clock, 0x85).Should().Be(0x57);
        Query(clock, 0x89).Should().Be(0x34);
        Query(clock, 0x8D).Should().Be(0x12);

        Command(clock, 0x09, 0xAB);
        clock.Seconds.Should().Be(0x12AB_5700);
    }

    /// <summary>
    ///  The 256 bytes are read and written by a two-byte command, the address's high three bits in the first and low
    ///  five in the second.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="first">The command's first byte, for writing.</param>
    /// <param name="second">The command's second byte.</param>
    [TestMethod]
    [DataRow(0x00, (byte)0x38, (byte)0x00)]
    [DataRow(0x1F, (byte)0x38, (byte)0x7C)]
    [DataRow(0x20, (byte)0x39, (byte)0x00)]
    [DataRow(0xFB, (byte)0x3F, (byte)0x6C)]
    public void RamIsReachedByItsAddress(int address, byte first, byte second)
    {
        MacRealTimeClock clock = new();
        Command(clock, first, second, 0xA7);
        clock.Ram[address].Should().Be(0xA7);
        clock.Ram.Count((byte)0).Should().Be(255);
        Query(clock, (byte)(first | 0x80), second).Should().Be(0xA7);
    }

    /// <summary>
    ///  The part with 20 bytes reads and writes them by one-byte commands, <c>z1aaaa01</c> for the first 16 and
    ///  <c>z010aa01</c> for the last four, and has none of the larger part's.
    /// </summary>
    [TestMethod]
    public void SmallPartHas20Bytes()
    {
        MacRealTimeClock clock = new(isExtended: false);
        clock.Ram.Length.Should().Be(20);
        for (int address = 0; address < 20; address++)
        {
            byte command = (byte)(address < 16 ? 0x41 | (address << 2) : 0x21 | ((address & 3) << 2));
            Command(clock, command, (byte)(0x80 + address));
            clock.Ram[address].Should().Be((byte)(0x80 + address));
            Query(clock, (byte)(command | 0x80)).Should().Be((byte)(0x80 + address));
        }

        byte[] before = clock.Ram.ToArray();
        Command(clock, 0x38, 0x00, 0x55);
        clock.Ram.ToArray().Should().Equal(before);
        clock.Seconds.Should().Be(0);
    }

    /// <summary>
    ///  The part with 256 bytes has the smaller one's 20 at <c>$10</c>-<c>$1F</c> and <c>$08</c>-<c>$0B</c>, by the
    ///  same commands.
    /// </summary>
    [TestMethod]
    public void LargePartHasTheSmallOnes20Bytes()
    {
        MacRealTimeClock clock = new();
        for (int i = 0; i < 20; i++)
        {
            byte command = (byte)(i < 16 ? 0x41 | (i << 2) : 0x21 | ((i & 3) << 2));
            Command(clock, command, (byte)(0x80 + i));
            clock.Ram[i < 16 ? 0x10 + i : i - 8].Should().Be((byte)(0x80 + i));
            Query(clock, (byte)(command | 0x80)).Should().Be((byte)(0x80 + i));
        }

        clock.Ram.Count((byte)0).Should().Be(236);
    }

    /// <summary>
    ///  Commands <c>z0010001</c> to <c>z0011101</c> reach the seconds too: the Macintosh's ROM reads them so to check
    ///  the others.
    /// </summary>
    [TestMethod]
    public void SecondsRepeat()
    {
        MacRealTimeClock clock = new(isExtended: false) { Seconds = 0x1234_5678 };
        Query(clock, 0x91).Should().Be(0x78);
        Query(clock, 0x95).Should().Be(0x56);
        Query(clock, 0x99).Should().Be(0x34);
        Query(clock, 0x9D).Should().Be(0x12);
    }

    /// <summary>
    ///  Bit 7 of the write-protect register keeps the others from being written until it is cleared.
    /// </summary>
    [TestMethod]
    public void WriteProtectKeepsTheRegisters()
    {
        MacRealTimeClock clock = new();
        Command(clock, 0x35, 0x80);
        clock.WriteProtected.Should().BeTrue();
        Command(clock, 0x01, 0x55);
        Command(clock, 0x38, 0x00, 0x55);
        clock.Seconds.Should().Be(0);
        clock.Ram[0].Should().Be(0);

        Command(clock, 0x35, 0x00);
        Command(clock, 0x01, 0x55);
        clock.Seconds.Should().Be(0x55);
    }

    /// <summary>
    ///  Disabling the chip in the middle of a transfer abandons it, and a disabled chip takes nothing.
    /// </summary>
    [TestMethod]
    public void DisablingAbandonsATransfer()
    {
        MacRealTimeClock clock = new() { Enabled = true };
        Send(clock, 0x01);
        clock.ClockIn(bit: true);
        clock.Enabled = false;
        Send(clock, 0x01, 0x77);
        clock.Seconds.Should().Be(0);
        Command(clock, 0x01, 0x77);
        clock.Seconds.Should().Be(0x77);
        clock.ClockOut().Should().BeTrue("nothing drives the line");
    }
}
