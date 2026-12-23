// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Imsai;
using Retrocore.Media.Altair;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI's MIO board, checked against its manual: the control port's bits (its tables 3 and 4, and
///  figure 9's jumpers), and the write and read procedures of its test programs, with the board at port $40 as they have
///  it. And the LIF printer's port.
/// </summary>
[TestClass]
public class ImsaiMioTests
{
    private const byte Data = 0x40;
    private const byte Parallel = 0x41;
    private const byte Serial = 0x42;
    private const byte Control = 0x43;
    private const byte CassetteReady = 0x04;

    // 1500 bits a second by the preset of the manual's table 11, $AD: 256 less 83, of 16 CPU cycles each.
    private const int Bit = 83 * 16;

    /// <summary>
    ///  The serial port is ready to send at once, sends a character in the time of its 11 bits, and shows a character
    ///  received and one lost. Control bits 6 and 7 choose the error that bit 3 shows.
    /// </summary>
    [TestMethod]
    public void TheSerialPortShowsItsStatus()
    {
        ImsaiMachine machine = Machine();
        ImsaiMio mio = Mio(machine);
        List<byte> sent = [];
        mio.Transmitted = sent.Add;
        Status(machine).Should().Be(0xE1);
        machine.Bus.Out(Serial, 0x41);
        (Status(machine) & 1).Should().Be(0);
        machine.Run(20);
        (Status(machine) & 1).Should().Be(1, "the shift register has the character");
        machine.Run((ulong)mio.CyclesPerCharacter - 50);
        sent.Should().BeEmpty();
        machine.Run(100);
        sent.Should().Equal(0x41);
        mio.CyclesPerCharacter.Should().Be(11 * 16 * 13);

        mio.Receive(0x31);
        Status(machine).Should().Be(0xE3);
        mio.Receive(0x32);
        Status(machine).Should().Be(0xEB);
        machine.Bus.Out(Control, 0x40);
        Status(machine).Should().Be(0xEB, "bit 6 alone chooses the overrun");
        machine.Bus.Out(Control, 0x80);
        Status(machine).Should().Be(0xE3, "bit 7 alone chooses parity");
        machine.Bus.Out(Control, 0xC0);
        Status(machine).Should().Be(0xE3, "both choose framing");
        machine.Bus.PeekPort(Serial).Should().Be(0x32);
        machine.Bus.In(Serial).Should().Be(0x32);
        (Status(machine) & 2).Should().Be(0);
    }

    /// <summary>
    ///  Control bit 7 chooses the parallel port that takes a byte.
    /// </summary>
    [TestMethod]
    public void TheControlPortChoosesTheParallelPort()
    {
        ImsaiMachine machine = Machine();
        machine.Bus.Out(Parallel, 0x12);
        machine.Bus.Out(Control, 0x80);
        machine.Bus.Out(Parallel, 0x34);
        (Mio(machine).ParallelOutput(0), Mio(machine).ParallelOutput(1)).Should().Be((0x12, 0x34));

        // Bit 4 shows an output written and, with bit 6, an input read.
        Status(machine).Should().Be(0xF1);
        machine.Bus.Out(Control, 0xC0);
        Status(machine).Should().Be(0xE1);
        machine.Bus.In(Parallel).Should().Be(0xFF);
        Status(machine).Should().Be(0xF1);
        machine.Bus.Out(Control, 0x40);
        Status(machine).Should().Be(0xE1, "the first port's input was not read");
    }

    /// <summary>
    ///  The write circuit is ready 8 bits after it goes on, and after each byte.
    /// </summary>
    [TestMethod]
    public void WritingRecordsTheBytes()
    {
        ImsaiMachine machine = Machine();
        ImsaiCassette cassette = Mio(machine).Cassette;
        AltairTape tape = new();
        cassette.Record(tape, "tape");
        machine.Bus.Out(Data, 0x99);
        tape.Bytes.Should().BeEmpty("the write circuit is off");
        machine.Run(20 * Bit);
        IsReady(machine).Should().BeFalse();

        machine.Bus.Out(Control, 0x10);
        foreach (byte value in (byte[])[0x3C, 0xE6, 0x01])
        {
            machine.Run((8 * Bit) - 1);
            IsReady(machine).Should().BeFalse();
            machine.Run(1);
            IsReady(machine).Should().BeTrue();
            machine.Bus.Out(Data, value);
            IsReady(machine).Should().BeFalse();
        }

        cassette.Moving.Should().BeTrue();
        machine.Run(ImsaiTiming.ClockHertz / 5);
        cassette.Moving.Should().BeFalse();
        tape.Bytes.Should().Equal(0x3C, 0xE6, 0x01);
    }

    /// <summary>
    ///  Reading by bits finds a sync byte that isn't on a byte's edge, and reading by bytes goes on from there.
    /// </summary>
    [TestMethod]
    public void ReadingFindsTheSyncByte()
    {
        ImsaiMachine machine = Machine();
        ImsaiCassette cassette = Mio(machine).Cassette;

        // $E6, $5A and $C3 three bits late.
        cassette.Play([0x00, 0x1C, 0xCB, 0x58, 0x60], "tape");
        machine.Run(20 * Bit);
        cassette.Transport.Position.Should().Be(0, "the read circuit is off");
        machine.Bus.Out(Control, 0x60);
        int bits = 0;
        byte value;
        do
        {
            machine.Run(Bit);
            IsReady(machine).Should().BeTrue();
            value = machine.Bus.In(Data);
            IsReady(machine).Should().BeFalse();
            bits++;
        }
        while (value != 0xE6 && bits < 40);

        bits.Should().Be(19);
        machine.Bus.Out(Control, 0x20);
        foreach (byte expected in (byte[])[0x5A, 0xC3])
        {
            machine.Run((8 * Bit) - 1);
            IsReady(machine).Should().BeFalse();
            machine.Run(1);
            IsReady(machine).Should().BeTrue();
            machine.Bus.PeekPort(Data).Should().Be(expected);
            machine.Bus.In(Data).Should().Be(expected);
        }
    }

    /// <summary>
    ///  The tape runs on past a program that is late, which loses bits, and stops for one that has stopped reading.
    /// </summary>
    [TestMethod]
    public void TheTapeStopsWhenNothingReads()
    {
        ImsaiMachine machine = Machine();
        ImsaiCassette cassette = Mio(machine).Cassette;
        cassette.Play([.. Enumerable.Range(0, 100).Select(value => (byte)value)], "tape");
        machine.Bus.Out(Control, 0x20);
        machine.Run(24 * Bit);
        machine.Bus.In(Data).Should().Be(2, "the first two bytes were not read in time");
        machine.Run(ImsaiTiming.ClockHertz);
        cassette.Moving.Should().BeFalse();
        long stopped = cassette.Transport.Position;
        stopped.Should().BeInRange(20, 24);
        machine.Run(ImsaiTiming.ClockHertz);
        cassette.Transport.Position.Should().Be(stopped);
        machine.Bus.In(Data);
        cassette.Moving.Should().BeTrue();
        machine.Run(16 * Bit);
        cassette.Transport.Position.Should().BeGreaterThan(stopped);
    }

    /// <summary>
    ///  EXTERNAL CLEAR turns the cassette's circuits off, and the tape stays in.
    /// </summary>
    [TestMethod]
    public void ExternalClearTurnsTheCircuitsOff()
    {
        ImsaiMachine machine = Machine();
        ImsaiCassette cassette = Mio(machine).Cassette;
        cassette.Play([1, 2, 3], "tape");
        machine.Bus.Out(Control, 0x20);
        cassette.Moving.Should().BeTrue();
        machine.ExternalClear();
        cassette.Moving.Should().BeFalse();
        cassette.Tape.Should().NotBeNull();
    }

    /// <summary>
    ///  Without the boards their ports read $FF. In the SIO 2's place, the MIO has the terminal.
    /// </summary>
    [TestMethod]
    public void TheMioCanTakeTheTerminal()
    {
        ImsaiMachine none = new(new ImsaiConfiguration());
        none.Bus.In(Control).Should().Be(0xFF);
        none.Bus.In(ImsaiLinePrinter.Port).Should().Be(0xFF);

        ImsaiMachine machine = new(new ImsaiConfiguration { Mio = ImsaiMioPlacement.Terminal });
        machine.Bus.Sio.Should().BeNull();
        machine.Bus.Out(2, (byte)'H');
        machine.Run(ImsaiTiming.ClockHertz / 100);
        machine.Terminal.Line(0).TrimEnd().Should().Be("H");
        machine.Terminal.Type((byte)'K');
        machine.Run(ImsaiTiming.ClockHertz / 10);
        (machine.Bus.In(3) & 2).Should().Be(2);
        machine.Bus.In(2).Should().Be((byte)'K');
    }

    /// <summary>
    ///  The LIF prints characters, and its command to turn the motor off feeds a page.
    /// </summary>
    [TestMethod]
    public void ThePrinterTakesCharactersAndCommands()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration { LinePrinter = true });
        ImsaiLinePrinter printer = machine.Bus.Printer ?? throw new InvalidOperationException("The LIF is missing.");
        foreach (byte value in (byte[])[0x80, 0x41, 0x0D, 0x0A, 0x82])
        {
            machine.Bus.Out(ImsaiLinePrinter.Port, value);
        }

        printer.Device.Held.ToArray().Should().Equal(0x41, 0x0D, 0x0A, 0x0C);
        machine.Bus.In(ImsaiLinePrinter.Port).Should().Be(0x04);
    }

    /// <summary>
    ///  A launch plays a tape, records another in its place and saves what a program writes to its file.
    /// </summary>
    [TestMethod]
    public void ARecordingSaves()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-imsai-").FullName;
        try
        {
            string played = Path.Join(folder, "played.tap");
            string recorded = Path.Join(folder, "recorded.tap");
            File.WriteAllBytes(played, [1, 2, 3]);
            using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject
            {
                ["mio"] = "second",
                ["cassette"] = played
            });

            ImsaiCassette cassette = Mio(target.Machine).Cassette;
            cassette.Tape?.Bytes.Should().Equal(1, 2, 3);
            MediaSpeedPolicy policy = new(target);
            policy.Apply((null, null));
            policy.Accelerated.Should().BeFalse("nothing reads the tape");
            cassette.Activity.Should().Be(DeviceActivity.Idle);
            target.Requests["retro/media"](new JsonObject { ["action"] = "record", ["path"] = recorded });
            target.Machine.Bus.Out(Control, 0x10);
            target.Machine.Bus.Out(Data, 0xE6);
            policy.Accelerated.Should().BeTrue();
            policy.Set(tape: true, MediaSpeed.Normal);
            policy.Accelerated.Should().BeFalse();
            target.Requests["retro/media"](new JsonObject { ["action"] = "save" });
            File.ReadAllBytes(recorded).Should().Equal(0xE6);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static ImsaiMachine Machine() => new(new ImsaiConfiguration { Mio = ImsaiMioPlacement.Second });

    private static ImsaiMio Mio(ImsaiMachine machine) =>
        machine.Bus.Mio ?? throw new InvalidOperationException("The MIO is missing.");

    private static byte Status(ImsaiMachine machine) => machine.Bus.In(Control);

    private static bool IsReady(ImsaiMachine machine) => (Status(machine) & CassetteReady) != 0;
}
