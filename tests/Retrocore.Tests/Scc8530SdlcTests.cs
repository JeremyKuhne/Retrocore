// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Z8530's SDLC mode: frames, their checksums and addresses, aborts, and the clock in the data.
/// </summary>
[TestClass]
public class Scc8530SdlcTests
{
    private const ulong Second = 7_833_600;
    private const ulong Clock = 3_672_000;

    /// <summary>
    ///  The enabled transmitter sends flags, then a frame's bytes, and when it has no more, the checksum and flags.
    ///  The checksum of "123456789" is $906E, the CRC catalogues' check value for the X.25 one, low byte first.
    /// </summary>
    [TestMethod]
    public void SendsAFrame()
    {
        Scc8530 scc = LocalTalk();
        List<string> line = Record(scc);
        Set(scc, 5, 0x6B);
        Send(scc, "123456789"u8);
        string text = string.Join(' ', line);
        text.Should().Contain("Flag 31 32 33 34 35 36 37 38 39 6E 90 Flag");
        text.Should().StartWith("Flag");
        (Status(scc) & Scc8530.TransmitUnderrun).Should().NotBe(0, "the checksum went out");
        (Read(scc, 1) & Scc8530.AllSent).Should().NotBe(0, "SDLC mode always has it set");
    }

    /// <summary>
    ///  At LocalTalk's 229,500 bits a second a flag takes 8 bits and a byte 8, with one more after five ones in a row.
    /// </summary>
    [TestMethod]
    public void OnesTakeLonger()
    {
        Scc8530 scc = LocalTalk();
        List<ulong> ends = [];
        scc.SdlcTransmitted = (_, unit, _) =>
        {
            if (unit == SdlcUnit.Data) { ends.Add(scc.Now); }
        };

        Set(scc, 5, 0x6B);
        Send(scc, [0x00, 0x55, 0xFF, 0xFF]);
        Bits(ends[1] - ends[0]).Should().Be(8);
        Bits(ends[2] - ends[1]).Should().Be(9);
        Bits(ends[3] - ends[2]).Should().Be(10, "three ones before it make two groups of five");

        static ulong Bits(ulong ticks) => (ticks * (Clock / 16) + Second / 2) / Second;
    }

    /// <summary>
    ///  Without WR0's reset of the underrun latch no checksum is sent, and with WR10's abort on underrun ones are.
    /// </summary>
    [TestMethod]
    public void AnUnderrunMayAbort()
    {
        Scc8530 scc = LocalTalk();
        List<string> line = Record(scc);
        Set(scc, 5, 0x6B);
        scc.WriteData(channelB: true, 0x42);
        Run(scc, 5);
        string.Join(' ', line).Should().Contain("42 Flag Flag");

        line.Clear();
        Set(scc, 10, 0xE4);
        Send(scc, [0x43]);
        string.Join(' ', line).Should().Contain("43 Mark Flag");

        // A byte that comes during the ones is the next frame's.
        line.Clear();
        scc.WriteData(channelB: true, 0x44);
        scc.WriteControl(channelB: true, 0xC0);
        while (line is not [.., "Mark"])
        {
            scc.RunTo(scc.Now + 20);
            if (line is [.., "44"] && (Status(scc) & Scc8530.TransmitUnderrun) != 0)
            {
                scc.WriteData(channelB: true, 0x45);
                Run(scc, 1);
            }
        }

        Run(scc, 3);
        string.Join(' ', line).Should().Contain("44 Mark Flag 45");

        // The checksum isn't sent while WR5 doesn't enable it.
        line.Clear();
        Set(scc, 10, 0xE0);
        Set(scc, 5, 0x6A);
        Send(scc, [0x46]);
        string.Join(' ', line).Should().Contain("46 Flag");
        (Status(scc) & Scc8530.TransmitUnderrun).Should().NotBe(0);
    }

    /// <summary>
    ///  A transmitter that is disabled in a checksum ends its byte, and sends a flag for the rest.
    /// </summary>
    [TestMethod]
    public void ADisabledTransmitterCutsTheChecksum()
    {
        Scc8530 scc = LocalTalk();
        List<string> line = Record(scc);
        Set(scc, 5, 0x6B);
        scc.WriteControl(channelB: true, 0x80);
        scc.WriteData(channelB: true, 0x42);
        scc.WriteControl(channelB: true, 0xC0);
        while ((Status(scc) & Scc8530.TransmitUnderrun) == 0) { scc.RunTo(scc.Now + 20); }
        Set(scc, 5, 0x60);
        Run(scc, 5);
        line.Should().HaveCount(line.IndexOf("42") + 4);
        line[^2..].Should().Equal("Flag", "Mark");
    }

    /// <summary>
    ///  A program that leaves SDLC mode loses what was being sent, and the line gets no character of it.
    /// </summary>
    [TestMethod]
    public void AnotherModeStopsTheFlags()
    {
        Scc8530 scc = LocalTalk();
        List<byte> sent = [];
        scc.Transmitted = (_, value) => sent.Add(value);
        Set(scc, 5, 0x6B);
        Run(scc, 2);
        Set(scc, 4, 0x44);
        Run(scc, 5);
        sent.Should().BeEmpty();
        scc.WriteData(channelB: true, 0x42);
        scc.RunTo(scc.Now + Second);
        sent.Should().Equal(0x42);
    }

    /// <summary>
    ///  Nor does what is left of a frame count in another mode: neither its bits in RR1 and its interrupt, nor the
    ///  underrun latch.
    /// </summary>
    [TestMethod]
    public void AnotherModeForgetsTheFrame()
    {
        Scc8530 scc = LocalTalk();
        Set(scc, 5, 0x6B);
        Set(scc, 9, 0x0A);
        Set(scc, 1, 0x18);
        Deliver(scc, Frame(0x21));
        for (int i = 0; i < 3; i++) { _ = scc.ReadData(channelB: true); }
        scc.WriteControl(channelB: true, 0xC0);
        scc.InterruptRequest.Should().BeTrue();
        Set(scc, 4, 0x44);
        scc.InterruptRequest.Should().BeFalse();
        (Read(scc, 1) & 0xE0).Should().Be(0);
        (Status(scc) & Scc8530.TransmitUnderrun).Should().NotBe(0);
    }

    /// <summary>
    ///  WR0's command 3 sends ones at once and drops what the buffer holds; the transmitter's end leaves ones too.
    /// </summary>
    [TestMethod]
    public void AbortsAndEnds()
    {
        Scc8530 scc = LocalTalk();
        List<string> line = Record(scc);
        Set(scc, 5, 0x6B);
        scc.WriteControl(channelB: true, 0x80);
        scc.WriteData(channelB: true, 0x42);
        scc.WriteControl(channelB: true, 0xC0);
        scc.WriteControl(channelB: true, 0x18);
        (Status(scc) & (Scc8530.TransmitUnderrun | Scc8530.TransmitBufferEmpty)).Should().Be(0x44);
        Run(scc, 3);
        string.Join(' ', line).Should().StartWith("Mark Flag").And.NotContain("42");

        line.Clear();
        Set(scc, 5, 0x60);
        Run(scc, 5);
        string.Join(' ', line).Should().EndWith("Mark").And.NotContain("Mark Mark");
        int count = line.Count;
        Run(scc, 5);
        line.Should().HaveCount(count, "the line is left alone");
    }

    /// <summary>
    ///  A frame to the station's address or to all is received, its two checksum bytes too, the last with end of
    ///  frame; one for another station isn't, but ends the hunt.
    /// </summary>
    [TestMethod]
    public void ReceivesItsOwnFrames()
    {
        Scc8530 scc = LocalTalk();
        (Status(scc) & Scc8530.Hunting).Should().NotBe(0);
        Deliver(scc, Frame(0x22, 0x01, 0x81));
        (Status(scc) & (Scc8530.Hunting | Scc8530.ReceiveCharacterAvailable)).Should().Be(0);

        foreach (byte address in (ReadOnlySpan<byte>)[0x21, 0xFF])
        {
            byte[] frame = Frame(address);
            Deliver(scc, frame);
            for (int i = 0; i < frame.Length; i++)
            {
                (Status(scc) & Scc8530.ReceiveCharacterAvailable).Should().NotBe(0);
                byte special = Read(scc, 1);
                (special & Scc8530.EndOfFrame).Should().Be(i == frame.Length - 1 ? 0x80 : 0);
                if (i == frame.Length - 1) { (special & Scc8530.ChecksumError).Should().Be(0); }
                scc.ReadData(channelB: true).Should().Be(frame[i]);
            }

            (Read(scc, 1) & Scc8530.EndOfFrame).Should().NotBe(0, "it stays until the error reset");
            scc.WriteControl(channelB: true, 0x30);
            Read(scc, 1).Should().Be(0x07);
        }
    }

    /// <summary>
    ///  With WR3's bit 1 the receiver takes the frames for all addresses that have its upper four bits.
    /// </summary>
    [TestMethod]
    public void ReceivesARangeOfAddresses()
    {
        Scc8530 scc = LocalTalk();
        Set(scc, 3, 0xDF);
        Deliver(scc, Frame(0x31));
        (Status(scc) & Scc8530.ReceiveCharacterAvailable).Should().Be(0);
        Deliver(scc, Frame(0x2E));
        scc.ReadData(channelB: true).Should().Be(0x2E);
    }

    /// <summary>
    ///  A frame whose bytes changed on the way ends with a CRC error, and a fourth byte that isn't read in time makes
    ///  an overrun.
    /// </summary>
    [TestMethod]
    public void ReportsErrors()
    {
        Scc8530 scc = LocalTalk();
        byte[] frame = Frame(0x21);
        frame[1] ^= 1;
        Deliver(scc, frame);
        _ = scc.ReadData(channelB: true);
        _ = scc.ReadData(channelB: true);
        (Read(scc, 1) & 0xE0).Should().Be(Scc8530.EndOfFrame | Scc8530.ChecksumError);
        _ = scc.ReadData(channelB: true);
        scc.WriteControl(channelB: true, 0x30);

        Deliver(scc, Frame(0x21, 1, 2, 3));
        (Read(scc, 1) & Scc8530.ReceiveOverrun).Should().NotBe(0);
    }

    /// <summary>
    ///  An abort in a frame starts the hunt for a flag again, and interrupts at its start and its end with WR15's
    ///  bit 7.
    /// </summary>
    [TestMethod]
    public void AbortsInterrupt()
    {
        Scc8530 scc = LocalTalk();
        Set(scc, 9, 0x0A);
        Set(scc, 1, 0x01);
        Set(scc, 15, 0x80);
        scc.InterruptRequest.Should().BeFalse();
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Flag);
        scc.InterruptRequest.Should().BeFalse("WR15 doesn't enable the hunt's");
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Data, 0x21);
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Mark);
        scc.InterruptRequest.Should().BeTrue();
        (Status(scc) & (Scc8530.Abort | Scc8530.Hunting)).Should().Be(0x90);
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeFalse();
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Flag);
        scc.InterruptRequest.Should().BeTrue();
        (Status(scc) & (Scc8530.Abort | Scc8530.Hunting)).Should().Be(0);

        // One that ends before the program has seen the interrupt of its start has another after it.
        scc.WriteControl(channelB: true, 0x10);
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Mark);
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Flag);
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Mark);
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeTrue();
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  The underrun interrupts when it comes, and not when the program resets its latch.
    /// </summary>
    [TestMethod]
    public void UnderrunsInterruptOnce()
    {
        Scc8530 scc = LocalTalk();
        Set(scc, 5, 0x6B);
        Set(scc, 9, 0x0A);
        Set(scc, 1, 0x01);
        Set(scc, 15, 0x40);
        Send(scc, [0x42]);
        scc.InterruptRequest.Should().BeTrue();
        scc.WriteControl(channelB: true, 0xD0);
        scc.InterruptRequest.Should().BeFalse();
        (Status(scc) & Scc8530.TransmitUnderrun).Should().Be(0);
    }

    /// <summary>
    ///  In interrupt mode 1 a frame interrupts at its first byte and at its last, as a special condition, until the
    ///  error reset.
    /// </summary>
    [TestMethod]
    public void AFramesEndInterrupts()
    {
        Scc8530 scc = LocalTalk();
        Set(scc, 9, 0x0A);
        Set(scc, 1, 0x08);
        scc.WriteControl(channelB: true, 0x20);
        Deliver(scc, Frame(0x21));
        ((Read(scc, 2) >> 1) & 7).Should().Be(2, "a character is available");
        _ = scc.ReadData(channelB: true);
        _ = scc.ReadData(channelB: true);
        ((Read(scc, 2) >> 1) & 7).Should().Be(3, "the frame's end is next");
        _ = scc.ReadData(channelB: true);
        scc.InterruptRequest.Should().BeTrue();
        scc.WriteControl(channelB: true, 0x30);
        scc.InterruptRequest.Should().BeFalse();

        // In mode 2 the last byte's reading is enough, and without a mode the end is forgotten.
        Set(scc, 1, 0x10);
        Deliver(scc, Frame(0x21));
        _ = scc.ReadData(channelB: true);
        _ = scc.ReadData(channelB: true);
        ((Read(scc, 2) >> 1) & 7).Should().Be(3);
        _ = scc.ReadData(channelB: true);
        scc.InterruptRequest.Should().BeFalse();
        Set(scc, 1, 0x00);
        Deliver(scc, Frame(0x21));
        for (int i = 0; i < 3; i++) { _ = scc.ReadData(channelB: true); }
        Set(scc, 1, 0x08);
        scc.InterruptRequest.Should().BeFalse();

        // Turning the interrupts off forgets one too.
        scc.WriteControl(channelB: true, 0x30);
        Deliver(scc, Frame(0x21));
        for (int i = 0; i < 3; i++) { _ = scc.ReadData(channelB: true); }
        scc.InterruptRequest.Should().BeTrue();
        Set(scc, 1, 0x00);
        Set(scc, 1, 0x08);
        scc.InterruptRequest.Should().BeFalse();

        // One whose last byte is still to be read is found again.
        Deliver(scc, Frame(0x21));
        _ = scc.ReadData(channelB: true);
        _ = scc.ReadData(channelB: true);
        Set(scc, 1, 0x00);
        scc.InterruptRequest.Should().BeFalse();
        Set(scc, 1, 0x18);
        ((Read(scc, 2) >> 1) & 7).Should().Be(3);

        // The error reset ends it, though the byte is still there, and neither a change of WR1 nor the next byte brings
        // it back. What is left is the interrupt of the frame's first byte.
        scc.WriteControl(channelB: true, 0x30);
        (Read(scc, 1) & Scc8530.EndOfFrame).Should().Be(0);
        Set(scc, 1, 0x1A);
        ((Read(scc, 2) >> 1) & 7).Should().Be(2);
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Data, 0x21);
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Data, 0x01);
        ((Read(scc, 2) >> 1) & 7).Should().Be(2);
    }

    /// <summary>
    ///  A line that goes quiet sets RR10's missing clock bits until WR14's command 2, but only in the FM codes with the
    ///  phase-locked loop on.
    /// </summary>
    [TestMethod]
    public void MissesTheClock()
    {
        Scc8530 scc = LocalTalk();
        scc.LoseClock(channelB: true);
        Read(scc, 10).Should().Be(0xC0);
        Set(scc, 14, 0x41);
        Read(scc, 10).Should().Be(0);
        Set(scc, 14, 0x61);
        scc.LoseClock(channelB: true);
        Read(scc, 10).Should().Be(0, "the loop is off");
        Deliver(scc, Frame(0x21));
        (Status(scc) & Scc8530.ReceiveCharacterAvailable).Should().Be(0, "nothing clocks the receiver");

        Set(scc, 14, 0xE1);
        Set(scc, 14, 0x21);
        scc.LoseClock(channelB: true);
        Read(scc, 10).Should().Be(0, "NRZI has no clock in each bit");

        Set(scc, 14, 0xC1);
        Set(scc, 9, 0x40);
        Set(scc, 14, 0x21);
        scc.LoseClock(channelB: true);
        Read(scc, 10).Should().Be(0, "a reset leaves the loop at NRZI");
    }

    /// <summary>
    ///  In local loopback the receiver gets the transmitter's frames, and not the line's.
    /// </summary>
    [TestMethod]
    public void LoopsBack()
    {
        Scc8530 scc = LocalTalk();
        Set(scc, 11, 0x50);
        Set(scc, 14, 0x11);
        Deliver(scc, Frame(0x21));
        (Status(scc) & Scc8530.ReceiveCharacterAvailable).Should().Be(0);
        Set(scc, 5, 0x6B);
        Send(scc, [0x21]);
        scc.ReadData(channelB: true).Should().Be(0x21);
        _ = scc.ReadData(channelB: true);
        (Read(scc, 1) & 0xE0).Should().Be(Scc8530.EndOfFrame);

        // The phase-locked loop has no clock from it.
        _ = scc.ReadData(channelB: true);
        scc.WriteControl(channelB: true, 0x30);
        Set(scc, 11, 0x70);
        Send(scc, [0x21]);
        (Status(scc) & Scc8530.ReceiveCharacterAvailable).Should().Be(0);
    }

    // The settings of the Macintosh Plus's AppleTalk driver, with node number $21.
    private static Scc8530 LocalTalk()
    {
        Scc8530 scc = new(Second, Clock, Clock, Clock);
        ReadOnlySpan<(byte Register, byte Value)> settings =
        [
            (4, 0x20), (10, 0xE0), (6, 0x21), (7, 0x7E), (12, 6), (13, 0), (14, 0xC0), (3, 0xDD), (15, 0),
            (11, 0x70), (14, 0x21), (5, 0x60)
        ];

        foreach ((byte register, byte value) in settings) { Set(scc, register, value); }
        return scc;
    }

    private static List<string> Record(Scc8530 scc)
    {
        List<string> line = [];
        scc.SdlcTransmitted = (channelB, unit, value) =>
        {
            channelB.Should().BeTrue();
            line.Add(unit == SdlcUnit.Data ? $"{value:X2}" : unit.ToString());
        };

        return line;
    }

    // Sends a frame as a driver does: the checksum reset first, and the underrun latch after the first byte.
    private static void Send(Scc8530 scc, ReadOnlySpan<byte> data)
    {
        Run(scc, 2);
        scc.WriteControl(channelB: true, 0x80);
        for (int i = 0; i < data.Length; i++)
        {
            while ((Status(scc) & Scc8530.TransmitBufferEmpty) == 0) { scc.RunTo(scc.Now + 20); }
            scc.WriteData(channelB: true, data[i]);
            if (i == 0) { scc.WriteControl(channelB: true, 0xC0); }
        }

        Run(scc, 6);
    }

    private static void Run(Scc8530 scc, int bytes) => scc.RunTo(scc.Now + (ulong)bytes * 8 * Second * 16 / Clock);

    // A frame with its checksum, worked out bit by bit apart from the chip's own.
    private static byte[] Frame(params ReadOnlySpan<byte> data)
    {
        uint checksum = 0xFFFF;
        foreach (byte value in data)
        {
            for (int bit = 0; bit < 8; bit++)
            {
                uint top = (checksum >> 15) ^ ((uint)value >> bit & 1);
                checksum = (checksum << 1) & 0xFFFF;
                if (top != 0) { checksum ^= 0x1021; }
            }
        }

        uint sent = 0;
        for (int bit = 0; bit < 16; bit++) { sent |= ((~checksum >> (15 - bit)) & 1) << bit; }
        return [.. data, (byte)sent, (byte)(sent >> 8)];
    }

    private static void Deliver(Scc8530 scc, ReadOnlySpan<byte> frame)
    {
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Flag);
        foreach (byte value in frame) { scc.ReceiveSdlc(channelB: true, SdlcUnit.Data, value); }
        scc.ReceiveSdlc(channelB: true, SdlcUnit.Flag);
    }

    private static byte Status(Scc8530 scc) => scc.ReadControl(channelB: true);

    private static void Set(Scc8530 scc, byte register, byte value)
    {
        scc.WriteControl(channelB: true, register);
        scc.WriteControl(channelB: true, value);
    }

    private static byte Read(Scc8530 scc, byte register)
    {
        scc.WriteControl(channelB: true, register);
        return scc.ReadControl(channelB: true);
    }
}
