// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The ISM's reads and writes of MFM through its FIFO, against Apple's user's reference for the SWIM (1988).
/// </summary>
[TestClass]
public sealed class SwimTransferTests
{
    private const int Data = 0;
    private const int Mark = 1;
    private const int Crc = 2;
    private const int Parameter = 3;
    private const int Zeroes = 6;
    private const int Ones = 7;
    private const int Reading = 8;

    private const byte ClearFifo = 0x01;
    private const byte Action = 0x08;
    private const byte WriteMode = 0x10;
    private const byte MotorAndDrive1 = 0x82;

    // A byte is 16 units of 31 half clocks here.
    private const int Unit = 31;
    private const int Step = 100;

    private readonly IwmTestDrives _drives = new();
    private readonly Swim _swim = new();
    private ulong _now;

    /// <summary>
    ///  What a write makes of a sync field, marks, data and the CRC, a read finds: the marks and data in order, and a CRC
    ///  of zero after them.
    /// </summary>
    [TestMethod]
    public void ReadsWhatItWrites()
    {
        WriteField();

        // The shortest and longest cells are 2 and 4 units, and a mark has one of 4.
        int[] cells = [.. _drives.Written.Zip(_drives.Written.Skip(1), (first, second) => second - first)];
        cells.Min().Should().Be(Unit);
        cells.Max().Should().Be(2 * Unit);

        PlayBack();
        StartReading();
        List<(int Value, int Handshake)> read = [];
        for (int i = 0; i < 400 && read.Count < 8; i++)
        {
            int handshake = Handshake();
            if ((handshake & 0x80) != 0) { read.Add((Read(Mark), handshake)); }
        }

        read.Select(entry => entry.Value).Take(6).Should().Equal(0xA1, 0xA1, 0xA1, 0xFE, 0x12, 0x34);
        read.Select(entry => entry.Handshake & 1).Take(6).Should().Equal(1, 1, 1, 0, 0, 0);
        read.Select(entry => (entry.Handshake & 2) != 0).Should().Equal(true, true, true, true, true, true, true, false);
        _swim.Read(Crc + Reading, _now).Should().Be(0);
    }

    /// <summary>
    ///  A byte with a bit changed on the way leaves a CRC that is not zero.
    /// </summary>
    [TestMethod]
    public void ADamagedFieldHasABadCrc()
    {
        WriteField();
        PlayBack();

        // A pulse moved by two units in the field's data.
        int moved = _drives.Pulses.Count - 25;
        _drives.Pulses.RemoveAt(moved);
        StartReading();
        int last = 0;
        for (int i = 0, count = 0; i < 400 && count < 8; i++)
        {
            int handshake = Handshake();
            if ((handshake & 0x80) == 0) { continue; }
            Read(Mark);
            count++;
            last = handshake;
        }

        (last & 2).Should().Be(2);
    }

    /// <summary>
    ///  A write that is not given its next byte in time stops with an underrun, which the register keeps until it is
    ///  read.
    /// </summary>
    [TestMethod]
    public void AWriteWithNothingToSendEnds()
    {
        Start();
        BeginWriting();
        Advance(bytes: 4);
        (_swim.Mode & IsmModes.Action).Should().Be(IsmModes.None);
        (Handshake() & 0x20).Should().Be(0x20);
        _swim.Read(Crc + Reading, _now).Should().Be((byte)IsmErrors.Underrun);
        _swim.Read(Crc + Reading, _now).Should().Be(0);
    }

    /// <summary>
    ///  A third byte is one too many for the FIFO.
    /// </summary>
    [TestMethod]
    public void TheFifoHoldsTwoBytes()
    {
        Start();
        _swim.Write(Ones, WriteMode, _now);
        (Handshake() & 0xC0).Should().Be(0xC0);
        _swim.Write(Data, 1, _now);
        (Handshake() & 0xC0).Should().Be(0x80);
        _swim.Write(Data, 2, _now);
        (Handshake() & 0xC0).Should().Be(0);
        _swim.Write(Data, 3, _now);
        _swim.Read(Crc + Reading, _now).Should().Be((byte)IsmErrors.Overrun);
    }

    /// <summary>
    ///  A read with the FIFO empty is an overrun, a mark taken from the data register an error of its own, and a byte that
    ///  finds the FIFO full an underrun.
    /// </summary>
    [TestMethod]
    public void AReadReportsWhatWentWrong()
    {
        WriteField();
        PlayBack();
        StartReading();
        Read(Data);
        _swim.Read(Crc + Reading, _now).Should().Be((byte)IsmErrors.Overrun);
        while ((Handshake() & 0x80) == 0) { }
        Read(Data).Should().Be(0xA1);
        _swim.Read(Crc + Reading, _now).Should().Be((byte)IsmErrors.MarkFromData);
        Advance(bytes: 4);
        _swim.Read(Crc + Reading, _now).Should().Be((byte)IsmErrors.Underrun);
        (_swim.Mode & IsmModes.Action).Should().Be(IsmModes.Action, "a read goes on");
    }

    private void Start()
    {
        _swim.Drives = _drives;
        _swim.Read(0x0D, _now);
        _swim.Read(0x0F, _now);
        foreach (byte value in (ReadOnlySpan<byte>)[0x57, 0x17, 0x57, 0x57]) { _swim.Write(0x0F, value, _now); }
        byte[] parameters = [40, 0, 28, 28, 27, 27, 27, 27, 28, 28, 27, 27, 0, Unit - 4, 0, (2 * Unit) - 4];
        foreach (byte value in parameters) { _swim.Write(Parameter, value, _now); }
        _swim.Write(Ones, MotorAndDrive1, _now);
    }

    private void BeginWriting()
    {
        _swim.Write(Ones, WriteMode | ClearFifo, _now);
        _swim.Write(Zeroes, ClearFifo, _now);
        _swim.Write(Data, 0, _now);
        _swim.Write(Data, 0, _now);
        _swim.Write(Ones, Action, _now);
    }

    // Sixteen zeros, three marks, three bytes and their CRC, and two bytes after it.
    private void WriteField()
    {
        Start();
        BeginWriting();
        for (int i = 0; i < 14; i++) { Send(Data, 0); }
        for (int i = 0; i < 3; i++) { Send(Mark, 0xA1); }
        foreach (byte value in (ReadOnlySpan<byte>)[0xFE, 0x12, 0x34]) { Send(Data, value); }
        Send(Crc, 0);
        Send(Data, 0x4E);
        Send(Data, 0x4E);
        _swim.Read(Crc + Reading, _now).Should().Be(0, "it kept up");
        Advance(bytes: 4);
        _swim.Read(Crc + Reading, _now);
        _swim.Write(Zeroes, WriteMode | Action, _now);
    }

    private void Send(int register, byte value)
    {
        while ((Handshake() & 0x80) == 0) { }
        _swim.Write(register, value, _now);
    }

    // Gives what was written again, from now.
    private void PlayBack()
    {
        int offset = (int)_now + 1_000;
        _drives.Pulses.AddRange(_drives.Written.Select(time => time + offset));
    }

    private void StartReading()
    {
        _swim.Write(Ones, ClearFifo, _now);
        _swim.Write(Zeroes, ClearFifo, _now);
        _swim.Write(Ones, Action, _now);
    }

    private byte Read(int register) => _swim.Read(register + Reading, _now);

    private int Handshake()
    {
        _now += Step;
        return Read(Ones);
    }

    private void Advance(int bytes)
    {
        _now += (ulong)(bytes * 8 * Unit);
        _swim.Run(_now);
    }
}
