// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Security.Cryptography;
using Retrocore.Cpu.I8086;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The PCjr's memory map, ports, wait states, keyboard, sound and diskette adapter, with programs in place of its BIOS.
/// </summary>
[TestClass]
public class PcjrMachineTests
{
    private static readonly I8086BusAccess s_memoryRead = new(
        I8086BusCycle.MemoryRead,
        IsWord: false,
        I8086Segment.Data,
        IsLocked: false);

    private static readonly I8086BusAccess s_portWrite = s_memoryRead with { Cycle = I8086BusCycle.IoWrite };

    private static readonly I8086BusAccess s_portRead = s_memoryRead with { Cycle = I8086BusCycle.IoRead };

    // A machine whose BIOS is a program at F000:0000, where the reset vector jumps.
    private static PcjrMachine Create(PcjrOptions? options = null, params ReadOnlySpan<byte> program)
    {
        byte[] bios = new byte[PcjrRoms.BiosSize];
        program.CopyTo(bios);
        ReadOnlySpan<byte> jump = [0xEA, 0x00, 0x00, 0x00, 0xF0];
        jump.CopyTo(bios.AsSpan(0xFFF0));
        return new(new(bios, new byte[PcjrRoms.CharacterSize]), options);
    }

    private static byte[] Cartridge(int size, int length, byte mark)
    {
        byte[] image = new byte[size];
        image[0] = 0x55;
        image[1] = 0xAA;
        image[2] = (byte)(length / 512);
        image[size / 2] = mark;
        return image;
    }

    /// <summary>
    ///  RAM is at the bottom of memory, twice with 64K, and the window at B8000h shows the page that port 3DFh gives,
    ///  twice.
    /// </summary>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="page">The RAM address of page 7.</param>
    [TestMethod]
    [DataRow(64, 0x0C000u)]
    [DataRow(128, 0x1C000u)]
    public void TheWindowShowsAPageOfRam(int kilobytes, uint page)
    {
        PcjrBus bus = Create(new() { RamKilobytes = kilobytes }).Bus;
        bus.AreaAt(0x00000).Should().Be(PcjrMemoryArea.Ram);
        bus.AreaAt(0x1FFFF).Should().Be(PcjrMemoryArea.Ram);
        bus.AreaAt(0x20000).Should().Be(PcjrMemoryArea.Empty);
        bus.AreaAt(0xB7FFF).Should().Be(PcjrMemoryArea.Empty);
        bus.AreaAt(0xB8000).Should().Be(PcjrMemoryArea.VideoWindow);
        bus.AreaAt(0xC0000).Should().Be(PcjrMemoryArea.Empty);
        bus.AreaAt(0xE0000).Should().Be(PcjrMemoryArea.Empty);
        bus.AreaAt(0xF0000).Should().Be(PcjrMemoryArea.Rom);

        bus.WritePort(0x3DF, 0x38);
        bus.Poke(0xB8001, 0x5A);
        bus.Peek(page + 1).Should().Be(0x5A);
        bus.Peek(0xBC001).Should().Be(0x5A);
        bus.Poke(0x00002, 0x33);
        bus.Peek(0x10002).Should().Be(kilobytes == 64 ? (byte)0x33 : (byte)0x00);
        bus.Poke(0xFFFF0, 0);
        bus.Peek(0xFFFF0).Should().Be(0xEA);
        bus.Peek(0x20000).Should().Be(0xFF);
    }

    /// <summary>
    ///  Only the two amounts of RAM that IBM sold.
    /// </summary>
    [TestMethod]
    public void OtherAmountsOfRamAreRefused() =>
        ((Action)(() => Create(new() { RamKilobytes = 256 }))).Should().Throw<ArgumentOutOfRangeException>();

    /// <summary>
    ///  One ROM answers to both chip selects of the cartridge's place, as often as fits; two ROMs, by the header's
    ///  length, have one each. The second cartridge goes under the first.
    /// </summary>
    [TestMethod]
    public void CartridgesHaveTheirPlaces()
    {
        PcjrMachine machine = Create();
        PcjrBus bus = machine.Bus;
        machine.SetCartridge(1, new(Cartridge(0x2000, 0x2000, 0x11)));
        bus.CartridgeAddress(1).Should().Be(0xE0000u);
        bus.AreaAt(0xE0000).Should().Be(PcjrMemoryArea.Cartridge);
        bus.AreaAt(0xD0000).Should().Be(PcjrMemoryArea.Empty);
        foreach (uint address in (uint[])[0xE1000, 0xE3000, 0xE9000, 0xEF000])
        {
            bus.Peek(address).Should().Be(0x11);
        }

        machine.SetCartridge(0, new(Cartridge(0x4000, 0xA000, 0x22)));
        bus.CartridgeAddress(1).Should().Be(0xD0000u);
        bus.Peek(0xE0000).Should().Be(0x55);
        bus.Peek(0xE8000).Should().Be(0x22);
        bus.Peek(0xEA000).Should().Be(0x22);
        bus.Peek(0xD9000).Should().Be(0x11);
        bus.Poke(0xD9000, 0);
        bus.Peek(0xD9000).Should().Be(0x11);

        machine.SetCartridge(0, cartridge: null);
        bus.Peek(0xE0002).Should().Be(0x10);
        bus.AreaAt(0xD0000).Should().Be(PcjrMemoryArea.Empty);
    }

    /// <summary>
    ///  A 64K cartridge with a start address in place of a header takes the BIOS's place.
    /// </summary>
    [TestMethod]
    public void ACartridgeCanReplaceTheBios()
    {
        byte[] image = new byte[PcjrCartridge.MaximumSize];
        image[0xFFF0] = 0xEA;
        image[0] = 0x77;
        PcjrMachine machine = Create(program: [0x90]);
        machine.Bus.Peek(0xF0000).Should().Be(0x90);
        machine.SetCartridge(0, new(image));
        machine.Bus.Peek(0xF0000).Should().Be(0x77);
        machine.Bus.AreaAt(0xF0000).Should().Be(PcjrMemoryArea.Cartridge);
        machine.Bus.CartridgeAddress(1).Should().Be(0xE0000u);
    }

    /// <summary>
    ///  A cartridge is a power of 2 from 2K to 64K.
    /// </summary>
    /// <param name="size">A size that it can't have.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(0x400)]
    [DataRow(0x3000)]
    [DataRow(0x20000)]
    public void OtherCartridgeSizesAreRefused(int size) =>
        ((Action)(() => _ = new PcjrCartridge(new byte[size]))).Should().Throw<ArgumentException>();

    /// <summary>
    ///  ROM has no wait states, a port two, and the sound chip's 32 clocks at 3.58 MHz come to 43.
    /// </summary>
    [TestMethod]
    public void PortsAndRomHaveTheirWaits()
    {
        PcjrBus bus = Create().Bus;
        ISignaledBus<uint, ushort, I8086BusAccess> signals = bus;
        signals.Read(0xF0000, s_memoryRead, out _).WaitClocks.Should().Be(0);
        signals.Read(0xB0000, s_memoryRead, out _).WaitClocks.Should().Be(0);
        signals.Read(0x61, s_portRead, out _).WaitClocks.Should().Be(2);
        signals.Write(0x61, s_portWrite, 0).WaitClocks.Should().Be(2);
        signals.Write(0xC0, s_portWrite, 0x9F).WaitClocks.Should().Be(43);
    }

    /// <summary>
    ///  The processor gets the RAM once in 16 dots, so its waits there run from none to five, about the manual's average
    ///  of two.
    /// </summary>
    [TestMethod]
    public void RamWaitsForTheVideo()
    {
        PcjrBus bus = Create().Bus;
        ISignaledBus<uint, ushort, I8086BusAccess> signals = bus;
        List<int> ram = [];
        for (int clock = 0; clock < 48; clock++)
        {
            int waits = signals.Read(0x00000, s_memoryRead, out _).WaitClocks;
            signals.Read(0xB8000, s_memoryRead, out _).WaitClocks.Should().Be((byte)waits);
            ram.Add(waits);
            bus.Clock(I8086BusState.Idle);
        }

        ram.Max().Should().Be(5);
        ram.Average().Should().BeInRange(2, 2.5);
        ram.Take(16).Should().Equal(ram.Skip(16).Take(16));
    }

    /// <summary>
    ///  Reading the sound chip, which never answers, stops the processor until a reset.
    /// </summary>
    [TestMethod]
    public void ReadingTheSoundChipStopsTheMachine()
    {
        // IN AL,C0h; MOV AL,55h; HLT
        PcjrMachine machine = Create(program: [0xE4, 0xC0, 0xB0, 0x55, 0xF4]);
        machine.Run(20_000);
        machine.Processor.BusCycle.Should().Be(I8086BusCycle.IoRead);
        (machine.Processor.Registers.AX & 0xFF).Should().NotBe(0x55);
        machine.Reset();
        machine.StepInstruction();
        machine.Processor.Registers.CS.Should().Be(0xF000);
        machine.Processor.Registers.IP.Should().Be(0);
    }

    /// <summary>
    ///  The 8255's port C says what the machine has.
    /// </summary>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="drive">Whether there is a diskette drive.</param>
    /// <param name="expected">Port 62h, but for its input lines.</param>
    [TestMethod]
    [DataRow(128, true, 0x82)]
    [DataRow(64, true, 0x8A)]
    [DataRow(128, false, 0x86)]
    public void PortCTellsWhatTheMachineHas(int kilobytes, bool drive, int expected)
    {
        PcjrBus bus = Create(new() { RamKilobytes = kilobytes, HasDisketteDrive = drive }).Bus;
        bus.WritePort(0x63, 0x89);
        (bus.ReadPort(0x62) & 0x8E).Should().Be(expected);
    }

    // The line's level in the middle of each half cell of one code.
    private static string Halves(PcjrBus bus, int count)
    {
        char[] halves = new char[count];
        for (int index = 0; index < count; index++)
        {
            Run(bus, PcjrKeyboard.HalfCellClocks / 2);
            halves[index] = (bus.ReadPort(0x62) & 0x40) != 0 ? '1' : '0';
            Run(bus, PcjrKeyboard.HalfCellClocks - (PcjrKeyboard.HalfCellClocks / 2));
        }

        return new(halves);
    }

    private static void Run(PcjrBus bus, int clocks)
    {
        for (int clock = 0; clock < clocks; clock++) { bus.Clock(I8086BusState.Idle); }
    }

    /// <summary>
    ///  Matches the board trace from 51755fcba, with one input after each fresh board has had time to sleep.
    /// </summary>
    /// <param name="input">The input to apply by itself.</param>
    /// <param name="expected">The trace from the board that clocks every device.</param>
    [TestMethod]
    [DataRow("key", "2FD5E1690A03C129")]
    [DataRow("release key", "41A03129413672D5")]
    [DataRow("type", "B26A8D449F837494")]
    [DataRow("infrared", "301D566C7B67E942")]
    [DataRow("stick", "6F48CBB357338A61")]
    [DataRow("game port", "6F48CBB357338A61")]
    [DataRow("tape", "7D6348A194EB3B73")]
    [DataRow("stop tape", "0315F8157DA5EDC0")]
    [DataRow("motor", "7D6348A194EB3B73")]
    [DataRow("serial sender", "9D3F7B58A50B3FAA")]
    [DataRow("serial receiver", "A8C4EA3F8B373160")]
    [DataRow("modem", "A8C4EA3F8B373160")]
    [DataRow("serial port", "A76C0FFDA8FE71A4")]
    [DataRow("serial read", "839BEE53FB11ABC0")]
    [DataRow("printer strobe", "839BEE53FB11ABC0")]
    [DataRow("printer connect", "7CB0D11E59121F15")]
    [DataRow("printer port", "94D80689BDF1B40E")]
    [DataRow("cartridge", "50F512174FA63CC0")]
    public void IdleDevicesMatchTheOriginalClockTrace(string input, string expected)
    {
        PcjrMachine machine = Create(new() { HasPrinterAttachment = true });
        PcjrBus bus = machine.Bus;
        PcPrinterPort printer = bus.Printer ?? throw new AssertFailedException("No printer port.");
        PcSerialAdapter serial = bus.Serial;
        LevelTape tape = new();
        tape.Append(17, high: true);
        tape.Append(31, high: false);
        tape.Append(43, high: true);

        bus.WritePort(0x20, 0x1B);
        bus.WritePort(0x21, 0x08);
        bus.WritePort(0x21, 0x01);
        bus.WritePort(0x21, 0);
        bus.WritePort(0x63, 0x89);
        bus.WritePort(0x61, 0x20);
        bus.WritePort(0xA0, 0x80);
        bus.WritePort(0x2FB, 0x83);
        bus.WritePort(0x2F8, 1);
        bus.WritePort(0x2FB, 0x03);
        bus.WritePort(0x2F9, input == "cartridge" ? (byte)0x02 : (byte)0x09);
        bus.WritePort(0x37A, 0x10);
        ReadOnlySpan<byte> video = [0x38, 0x28, 0x2C, 0x06, 0x1F, 0x06, 0x19, 0x1C, 0x02];
        for (int register = 0; register < video.Length; register++)
        {
            bus.WritePort(0x3D4, (byte)register);
            bus.WritePort(0x3D5, video[register]);
        }

        switch (input)
        {
            case "release key":
                bus.Keyboard.SetKey(PcKey.A, down: true);
                bus.Keyboard.SetKey(PcKey.B, down: true);
                bus.Keyboard.SetKey(PcKey.B, down: false);
                break;
            case "infrared":
                bus.WritePort(0x43, 0xB6);
                bus.WritePort(0x42, 0x71);
                bus.WritePort(0x42, 0);
                bus.WritePort(0x61, 0x21);
                break;
            case "stick":
                bus.WritePort(0x201, 0);
                break;
            case "game port":
                bus.Joysticks.Set(0, 0.31f, 0.69f, button1: true, button2: false);
                break;
            case "motor":
                bus.WritePort(0x61, 0x28);
                bus.Cassette.Play(tape);
                break;
            case "stop tape":
                bus.Cassette.Play(tape);
                Run(bus, 257);
                bus.WritePort(0x61, 0x28);
                break;
            case "serial read":
                serial.Uart.Receive(0x73);
                break;
        }

        Run(bus, input == "release key" ? 177_003 : 77_003);
        switch (input)
        {
            case "key": bus.Keyboard.SetKey(PcKey.A, down: true); break;
            case "release key": bus.Keyboard.SetKey(PcKey.A, down: false); break;
            case "type": bus.Typing.Type('b'); break;
            case "infrared": bus.WritePort(0xA7, 0xC0); break;
            case "stick": bus.Joysticks.Set(0, 0.31f, 0.69f, button1: true, button2: false); break;
            case "game port": bus.WritePort(0x201, 0); break;
            case "tape": bus.Cassette.Play(tape); break;
            case "stop tape": bus.Cassette.Stop(); break;
            case "motor": bus.WritePort(0x65, 0x20); break;
            case "serial sender": serial.Sender.Send([0x33, 0x61]); break;
            case "serial receiver": serial.Uart.Receive(0x72); break;
            case "modem":
                serial.Uart.SetModemLines(clearToSend: false, dataSetReady: true, ring: false, carrier: true);
                break;
            case "serial port": bus.WritePort(0x2F8, 0xAC); break;
            case "serial read": Assert.AreEqual(0x73, bus.ReadPort(0x2F8)); break;
            case "printer strobe": printer.Port.Strobe(0x57); break;
            case "printer connect":
                SlowPrinter connected = new(37);
                connected.Strobe(0x58);
                printer.Port.Connect(connected);
                break;
            case "printer port": bus.WritePort(0x37A, 0x11); break;
            case "cartridge": machine.SetCartridge(0, new(Cartridge(0x2000, 0x2000, 0x11))); break;
            default: Assert.Fail($"Unexpected input: {input}."); break;
        }

        ulong trace = 0;
        int length = input == "key" ? (PcTiming.ClockHertz / 2) + 60_000 : 100_000;
        for (int clock = 0; clock < length; clock++)
        {
            bus.Clock(I8086BusState.Idle);
            trace = (trace * 1_099_511_628_211) ^ bus.Interrupts.Requests;
            trace = (trace * 1_099_511_628_211) ^ (uint)bus.Signals;
            trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0x62);
            trace = (trace * 1_099_511_628_211) ^ (uint)bus.Keyboard.Pending;
            trace = (trace * 1_099_511_628_211) ^ (ulong)bus.Cassette.Position;
            trace = (trace * 1_099_511_628_211) ^ (bus.Sound.Output > 0 ? 1UL : 0);
            trace = (trace * 1_099_511_628_211) ^ (uint)printer.Port.Lines;
            trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0x201);
            trace = (trace * 1_099_511_628_211) ^ (serial.Uart.IsTransmitting ? 1UL : 0);
            if (clock % 317 == 0) { bus.ReadPort(0xA0); }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));
    }

    /// <summary>
    ///  A tape stopped by the synchronous sound sink changes the mixer on the next board clock.
    /// </summary>
    [TestMethod]
    public void AStopAfterTheCassetteClockWaitsForTheNextClock()
    {
        PcjrBus bus = Create().Bus;
        bus.WritePort(0x63, 0x89);
        bus.WritePort(0x61, 0x20);
        LevelTape tape = new();
        tape.Append(17, high: true);
        bus.Cassette.Play(tape);
        Run(bus, 257);
        bus.WritePort(0x61, 0x28);
        Run(bus, 17);
        bus.Sound.Sink = new CallbackAudioSink(bus.Cassette.Stop);
        for (int clock = 0; clock < 30_000 && bus.Cassette.Tape is not null; clock++)
        {
            bus.Clock(I8086BusState.Idle);
        }

        Assert.IsNull(bus.Cassette.Tape);
        Assert.AreEqual(0.25f, bus.Sound.Output);
        bus.Clock(I8086BusState.Idle);
        Assert.AreEqual(0f, bus.Sound.Output);
    }

    /// <summary>
    ///  The polled controller's status and result bytes match 51755fcba across a seek and the board reset.
    /// </summary>
    /// <param name="direct">Whether to send the seek command by accessing the controller directly.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DisketteMatchesTheOriginalClockTrace(bool direct)
    {
        PcjrBus bus = Create().Bus;
        PcjrDisketteAdapter diskette = bus.Diskette ?? throw new AssertFailedException("No diskette adapter.");
        FloppyDrive slot = diskette.Slot;
        Run(bus, 77_003);
        bus.WritePort(0xF2, 0xA1);
        ulong trace = 0;
        for (int clock = 0; clock < 301_000; clock++)
        {
            switch (clock)
            {
                case 503: SeekByte(0x0F); break;
                case 703: SeekByte(0); break;
                case 903: SeekByte(3); break;
                case 290_121: bus.WritePort(0xF5, 0x08); break;
                case 290_239 or 290_271: trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0xF5); break;
                case 300_003: bus.Reset(); break;
            }

            bus.Clock(I8086BusState.Idle);
            trace = (trace * 1_099_511_628_211) ^ (uint)slot.Head.Track;
            if (clock % 23 == 0)
            {
                trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0xF4);
                trace = (trace * 1_099_511_628_211) ^ bus.Interrupts.Requests;
            }
        }

        Assert.AreEqual(378_003L, diskette.Drives.Controller.Time);
        Run(bus, 23);
        Assert.AreEqual(378_026L, diskette.Drives.Controller.Time);
        Assert.AreEqual("CDE33BC4FB249CB4", trace.ToString("X16"));

        void SeekByte(byte value)
        {
            if (direct) { diskette.Drives.Controller.WriteData(value); }
            else { bus.WritePort(0xF5, value); }
        }
    }

    /// <summary>
    ///  Audio samples and delivery clocks match 51755fcba through changes of source, timer, tape and sink.
    /// </summary>
    /// <param name="direct">Whether to write the generator directly instead of through the port.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SoundMatchesTheOriginalClockTrace(bool direct)
    {
        PcjrBus bus = Create().Bus;
        RecordingAudioTests sink = new();
        bus.Sound.Sink = sink;
        bus.WritePort(0x63, 0x89);
        LevelTape tape = new();
        tape.Append(67, high: true);
        tape.Append(157, high: false);
        tape.Append(2001, high: true);
        bus.Cassette.Play(tape);
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        Random random = new(0x4860);
        int samples = 0;
        Span<int> at = stackalloc int[1];
        for (int clock = 0; clock < 480_000; clock++)
        {
            if (clock % 997 == 0) { bus.WritePort(0x61, (byte)(random.Next(8) * 16 | 3)); }
            if (clock % 313 == 0)
            {
                byte value = (byte)random.Next(256);
                if (direct) { bus.Sound.Chip.Write(value); }
                else { bus.WritePort(0xC0, value); }
            }

            if (clock % 2293 == 0)
            {
                bus.WritePort(0x43, 0xB6);
                bus.WritePort(0x42, (byte)random.Next(4, 97));
                bus.WritePort(0x42, 0);
            }

            if (clock is 161_191 or 311_977 or 479_999) { bus.Sound.Flush(); }
            if (clock == 211_207) { bus.Sound.Sink = null; }
            if (clock == 271_223) { bus.Sound.Sink = sink; }
            if (clock == 290_057) { bus.Cassette.Stop(); }
            bus.Clock(I8086BusState.Idle);
            if (sink.Samples.Length == samples) { continue; }
            at[0] = clock;
            hash.AppendData(MemoryMarshal.AsBytes(at));
            hash.AppendData(MemoryMarshal.AsBytes(sink.Samples[samples..]));
            samples = sink.Samples.Length;
        }

        Assert.AreEqual("0181551C10FA89A75D6E34268A5ECF83BB7574D507F047008C42AA0DBE7FAC13", Convert.ToHexString(hash.GetHashAndReset()));
    }

    /// <summary>
    ///  Latches, gates and interrupt levels match 51755fcba when counter 1 switches clock sources.
    /// </summary>
    [TestMethod]
    public void TimerRoutingMatchesTheOriginalClockTrace()
    {
        PcjrBus bus = Create().Bus;
        bus.WritePort(0x63, 0x89);
        Random random = new(8253);
        ulong trace = 0;
        for (int clock = 0; clock < 50_000; clock++)
        {
            if (clock % 977 == 0) { bus.WritePort(0xA0, (byte)(((clock / 977) & 1) << 5)); }
            if (clock % 269 == 0) { bus.WritePort(0x61, (byte)(2 | random.Next(2))); }
            if (clock % 373 == 0)
            {
                int counter = random.Next(3);
                bus.WritePort(0x43, (byte)((counter << 6) | 0x30 | (random.Next(6) << 1)));
                bus.WritePort(0x40 + counter, (byte)random.Next(4, 255));
                bus.WritePort(0x40 + counter, 0);
            }

            bus.Clock(I8086BusState.Idle);
            trace = (trace * 1_099_511_628_211) ^ bus.Interrupts.Requests;
            trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0x62);
            if (clock % 31 == 0)
            {
                int counter = random.Next(3);
                bus.WritePort(0x43, (byte)(counter << 6));
                trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0x40 + counter);
                trace = (trace * 1_099_511_628_211) ^ bus.ReadPort(0x40 + counter);
            }
        }

        Assert.AreEqual("26CF0F3826CDE058", trace.ToString("X16"));
    }

    /// <summary>
    ///  A key is a start bit, its number from the lowest bit, odd parity and eleven stop bits, and then the next code.
    /// </summary>
    [TestMethod]
    public void AKeyIsSentInBiphase()
    {
        const string One = "10";
        const string Zero = "01";
        PcjrBus bus = Create().Bus;
        bus.WritePort(0x63, 0x89);
        bus.Keyboard.SetKey(PcKey.A, down: true).Should().BeTrue();

        // 1Eh has four bits set, so its parity bit is 1.
        Halves(bus, 42).Should().Be(
            One + Zero + One + One + One + One + Zero + Zero + Zero + One + new string('0', 22));

        bus.Keyboard.Pending.Should().Be(0);

        // 9Eh has five.
        bus.Keyboard.SetKey(PcKey.A, down: false).Should().BeTrue();
        Halves(bus, 20).Should().Be(One + Zero + One + One + One + One + Zero + Zero + One + Zero);
    }

    /// <summary>
    ///  The line's first rise sets a latch, port C's bit 0, that makes the NMI while port A0h lets it, and a read of
    ///  that port clears it.
    /// </summary>
    [TestMethod]
    public void AKeyMakesAnNmi()
    {
        PcjrBus bus = Create().Bus;
        bus.WritePort(0x63, 0x89);
        bus.Keyboard.SetKey(PcKey.Q, down: true);
        Run(bus, 10);
        (bus.ReadPort(0x62) & 0x41).Should().Be(0x41);
        bus.Signals.HasFlag(I8086Signals.NonMaskableInterrupt).Should().BeFalse();
        bus.WritePort(0xA0, 0x80);
        bus.Signals.HasFlag(I8086Signals.NonMaskableInterrupt).Should().BeTrue();
        bus.ReadPort(0xA0);
        bus.Signals.HasFlag(I8086Signals.NonMaskableInterrupt).Should().BeFalse();
        (bus.ReadPort(0x62) & 0x41).Should().Be(0x40);
    }

    private static List<int> Codes(PcjrBus bus)
    {
        // Each code by its data bits' first halves.
        List<int> codes = [];
        while (bus.Keyboard.Pending != 0 && codes.Count <= PcjrKeyboard.BufferSize)
        {
            string halves = Halves(bus, 42);
            int code = 0;
            for (int bit = 0; bit < 8; bit++)
            {
                code |= (halves[2 + (bit * 2)] - '0') << bit;
            }

            codes.Add(code);
        }

        return codes;
    }

    /// <summary>
    ///  Keys that only the PC's keyboard has are the combinations of the manual's table.
    /// </summary>
    /// <param name="key">The PC's key.</param>
    /// <param name="codes">What the keyboard sends as it goes down and up.</param>
    [TestMethod]
    [DataRow(PcKey.F1, new int[] { 0x54, 0x02, 0x82, 0xD4 })]
    [DataRow(PcKey.F10, new int[] { 0x54, 0x0B, 0x8B, 0xD4 })]
    [DataRow(PcKey.PrintScreen, new int[] { 0x38, 0x34, 0xB4, 0xB8 })]
    [DataRow(PcKey.Keypad1, new int[] { 0x54, 0x50, 0xD0, 0xD4 })]
    [DataRow(PcKey.Backslash, new int[] { 0x38, 0x35, 0xB5, 0xB8 })]
    [DataRow(PcKey.Keypad8, new int[] { 0x48, 0xC8 })]
    public void MissingKeysAreCombinations(PcKey key, int[] codes)
    {
        PcjrMachine machine = Create();
        IKeyMatrix matrix = machine;
        machine.Bus.WritePort(0x63, 0x89);
        matrix.Press(PcjrMachine.FirstMatrixKey + (int)key).Should().BeTrue();
        matrix.Release(PcjrMachine.FirstMatrixKey + (int)key);
        machine.Bus.Keyboard.Pending.Should().Be(codes.Length);
        Codes(machine.Bus).Should().Equal(codes);
        matrix.Press(PcjrMachine.FirstMatrixKey + (int)PcKey.Keypad5).Should().BeFalse();
    }

    /// <summary>
    ///  What Shift and Ctrl make of some of the PC's keys are other combinations.
    /// </summary>
    /// <param name="held">Shift or Ctrl.</param>
    /// <param name="key">The PC's key.</param>
    /// <param name="own">The key that Fn is held with.</param>
    [TestMethod]
    [DataRow(PcKey.LeftShift, PcKey.PrintScreen, PcKey.P)]
    [DataRow(PcKey.Control, PcKey.PrintScreen, PcKey.E)]
    [DataRow(PcKey.Control, PcKey.NumLock, PcKey.Q)]
    [DataRow(PcKey.Control, PcKey.ScrollLock, PcKey.B)]
    public void ShiftsChangeTheCombinations(PcKey held, PcKey key, PcKey own)
    {
        PcjrKeyboard keyboard = Create().Bus.Keyboard;
        keyboard.SetKey(held, down: true);
        keyboard.SetKey(key, down: true);
        keyboard.IsDown(PcjrKeyboard.FunctionKey).Should().BeTrue();
        keyboard.IsDown(own).Should().BeTrue();
        keyboard.IsDown(PcKey.Alt).Should().BeFalse();
        keyboard.SetKey(key, down: false);
        keyboard.IsDown(own).Should().BeFalse();
        keyboard.IsDown(held).Should().BeTrue();
    }

    /// <summary>
    ///  Two keys that need the same one let it go with the last of them.
    /// </summary>
    [TestMethod]
    public void CombinationsShareTheirKeys()
    {
        PcjrKeyboard keyboard = Create().Bus.Keyboard;
        keyboard.SetKey(PcKey.F1, down: true);
        keyboard.SetKey(PcKey.F2, down: true);
        keyboard.SetKey(PcKey.F1, down: false);
        keyboard.IsDown(PcjrKeyboard.FunctionKey).Should().BeTrue();
        keyboard.IsDown(PcKey.D1).Should().BeFalse();
        keyboard.SetKey(PcKey.F2, down: false);
        keyboard.IsDown(PcjrKeyboard.FunctionKey).Should().BeFalse();
        keyboard.Pending.Should().Be(6);
    }

    /// <summary>
    ///  The last key pressed repeats, and sixteen codes wait.
    /// </summary>
    [TestMethod]
    public void HeldKeysRepeat()
    {
        PcjrKeyboard keyboard = Create().Bus.Keyboard;
        keyboard.SetKey(PcKey.A, down: true);
        for (int clock = 0; clock < PcTiming.ClockHertz * 2 / 5; clock++) { keyboard.Clock(); }
        keyboard.Pending.Should().Be(0);
        for (int clock = 0; clock < (PcTiming.ClockHertz / 10) + 10; clock++) { keyboard.Clock(); }
        keyboard.Pending.Should().Be(1);
        keyboard.ReleaseAll();
        keyboard.IsDown(PcKey.A).Should().BeFalse();
        for (int press = 0; press < 40; press++) { keyboard.SetKey(PcKey.B, down: (press & 1) == 0); }

        // The one being sent, sixteen, and the code that says there were more.
        keyboard.Pending.Should().Be(PcjrKeyboard.BufferSize + 2);

        // Not again while that code waits.
        for (int clock = 0; clock < PcjrKeyboard.HalfCellClocks * 44; clock++) { keyboard.Clock(); }
        keyboard.SetKey(PcKey.C, down: true);
        keyboard.Pending.Should().Be(PcjrKeyboard.BufferSize + 1);
    }

    /// <summary>
    ///  Port 61h chooses the audio output's source, and turns the beeper off, which only has the timer's wave.
    /// </summary>
    [TestMethod]
    public void Port61ChoosesTheSound()
    {
        PcjrBus bus = Create().Bus;
        bus.WritePort(0x63, 0x89);

        // Counter 2 in mode 0 has a low output, and in mode 2 a high one, before it counts.
        bus.WritePort(0x43, 0xB4);
        bus.WritePort(0x61, 0x02);
        Run(bus, 8);
        bus.Sound.Beeper.Should().BeGreaterThan(0);
        bus.Sound.Output.Should().Be(bus.Sound.Beeper);
        bus.Sound.Level.Should().Be(bus.Sound.Beeper);
        bus.WritePort(0x61, 0x12);
        bus.Sound.Beeper.Should().Be(0);
        bus.Sound.Output.Should().BeGreaterThan(0);

        // The SN76496 with a channel at full volume, and the beeper as well.
        bus.WritePort(0xC0, 0x90);
        bus.WritePort(0xC0, 0x81);
        bus.WritePort(0xC0, 0x00);
        bus.WritePort(0x61, 0x62);
        float most = 0;
        for (int clock = 0; clock < 100; clock++)
        {
            bus.Clock(I8086BusState.Idle);
            most = Math.Max(most, bus.Sound.Output);
        }

        most.Should().BeGreaterThan(0);
        bus.Sound.Level.Should().Be(bus.Sound.Output + bus.Sound.Beeper);
        bus.WritePort(0x61, 0x42);
        bus.Sound.Output.Should().Be(0);
    }

    /// <summary>
    ///  The watchdog interrupts while its enable is on and its three seconds are not running.
    /// </summary>
    [TestMethod]
    public void TheWatchdogTakesThreeSeconds()
    {
        PcjrDisketteAdapter adapter = new();
        adapter.WritePort(0xF2, 0x80);
        adapter.Interrupt.Should().BeFalse();
        adapter.WritePort(0xF2, 0xA0);
        adapter.Interrupt.Should().BeTrue();
        adapter.WritePort(0xF2, 0xE1);
        adapter.Interrupt.Should().BeFalse();
        for (int clock = 0; clock < 100; clock++) { adapter.Clock(); }
        adapter.WritePort(0xF2, 0xA1);

        // A second trigger doesn't start the time again.
        adapter.WritePort(0xF2, 0xE1);
        adapter.WritePort(0xF2, 0xA1);
        for (int clock = 0; clock < PcjrDisketteAdapter.WatchdogClocks - 101; clock++) { adapter.Clock(); }
        adapter.Interrupt.Should().BeFalse();
        adapter.Clock();
        adapter.Interrupt.Should().BeTrue();
        adapter.WritePort(0xF2, 0x80);
        adapter.Interrupt.Should().BeFalse();

        // Its reset ends the time, and keeps a trigger from starting it.
        adapter.WritePort(0xF2, 0xE0);
        adapter.WritePort(0xF2, 0xA0);
        adapter.Interrupt.Should().BeFalse();
        adapter.WritePort(0xF2, 0xC0);
        adapter.WritePort(0xF2, 0xA0);
        adapter.Interrupt.Should().BeTrue();
    }

    /// <summary>
    ///  Counter 1 counts the falling edges of counter 0's output when port A0h says so, which keeps the time of day while
    ///  a diskette transfer has interrupts off.
    /// </summary>
    [TestMethod]
    public void Counter1CanCountCounter0()
    {
        PcjrBus bus = Create().Bus;
        bus.WritePort(0xA0, 0x20);

        // Counter 0 a square wave of 4 clocks, counter 1 from 100 in mode 2.
        bus.WritePort(0x43, 0x16);
        bus.WritePort(0x40, 4);
        bus.WritePort(0x43, 0x54);
        bus.WritePort(0x41, 100);
        Run(bus, 8 * PcTiming.ClocksPerTimerClock);
        int before = bus.ReadPort(0x41);
        Run(bus, 80 * PcTiming.ClocksPerTimerClock);
        (before - bus.ReadPort(0x41)).Should().Be(20);
        bus.WritePort(0xA0, 0x00);
        before = bus.ReadPort(0x41);
        Run(bus, 10 * PcTiming.ClocksPerTimerClock);
        (before - bus.ReadPort(0x41)).Should().Be(10);
    }

    /// <summary>
    ///  The internal serial port is COM1's program interface at COM2's address, on interrupt 3.
    /// </summary>
    [TestMethod]
    public void TheSerialPortIsAt2F8()
    {
        PcjrBus bus = Create().Bus;
        bus.ReadPort(0x3FD).Should().Be(0xFF);
        (bus.ReadPort(0x2FD) & 0x60).Should().Be(0x60);

        // The 8259 with vectors from 08h, only line 3 let through.
        foreach ((int port, byte value) in ((int, byte)[])[(0x20, 0x13), (0x21, 0x08), (0x21, 0x09), (0x21, 0xF7)])
        {
            bus.WritePort(port, value);
        }

        Run(bus, 4);
        bus.Signals.HasFlag(I8086Signals.InterruptRequest).Should().BeFalse();
        bus.WritePort(0x2F9, 0x02);
        Run(bus, 4);
        bus.Signals.HasFlag(I8086Signals.InterruptRequest).Should().BeTrue();
        ISignaledBus<uint, ushort, I8086BusAccess> signals = bus;
        I8086BusAccess acknowledge = s_memoryRead with { Cycle = I8086BusCycle.InterruptAcknowledge };
        signals.Read(0, acknowledge, out _);
        signals.Read(0, acknowledge, out ushort vector);
        ((byte)vector).Should().Be(0x0B);
    }

    /// <summary>
    ///  The devices are the parts the machine has.
    /// </summary>
    [TestMethod]
    public void DevicesFollowTheOptions()
    {
        Create().Devices.Should().HaveCount(5);
        Create(new() { HasDisketteDrive = false }).Devices.Should().HaveCount(4);
        PcjrMachine full = Create(new() { HasPrinterAttachment = true });
        full.Devices.Should().HaveCount(6);
        full.Bus.ReadPort(0x378).Should().Be(0);
        Create().Bus.ReadPort(0x378).Should().Be(0xFF);
    }
}
