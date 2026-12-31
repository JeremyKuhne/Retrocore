// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Cpc;
using Retrocore.Machines.Devices;
using Retrocore.Media.Sinclair;

namespace Retrocore.Tests;

/// <summary>
///  The CPC's board without its ROM: memory, the gate array's ports, WAIT and interrupt, the 8255 with the keyboard and
///  the sound chip, the printer and the picture.
/// </summary>
[TestClass]
public class CpcMachineTests
{
    private const ushort GateArray = 0x7F00;
    private const ushort PortA = 0xF400;
    private const ushort PortB = 0xF500;
    private const ushort PortC = 0xF600;
    private const ushort PpiControl = 0xF700;

    /// <summary>
    ///  The ROMs are read over the RAM that writes reach, until the gate array's mode byte takes each away.
    /// </summary>
    [TestMethod]
    public void RomsAreOverRam()
    {
        CpcBus bus = Machine().Bus;
        foreach (ushort address in (ReadOnlySpan<ushort>)[0x0000, 0x4000, 0xBFFF, 0xC000]) { bus.Write(address, 0x55); }
        bus.Read(0x0000).Should().Be(0x11);
        bus.AreaAt(0x0000).Should().Be(CpcMemoryArea.Firmware);
        bus.RamAreaAt(0x0000).Should().Be(CpcMemoryArea.Ram);
        bus.Read(0x4000).Should().Be(0x55);
        bus.Read(0xBFFF).Should().Be(0x55);
        bus.Read(0xC000).Should().Be(0x22);
        bus.AreaAt(0xC000).Should().Be(CpcMemoryArea.Basic);

        bus.Out(GateArray, 0x84);
        bus.Read(0x0000).Should().Be(0x55);
        bus.Read(0xC000).Should().Be(0x22);
        bus.Out(GateArray, 0x88);
        bus.Read(0x0000).Should().Be(0x11);
        bus.Read(0xC000).Should().Be(0x55);
        bus.AreaAt(0xC000).Should().Be(CpcMemoryArea.Ram);
    }

    /// <summary>
    ///  The upper ROM is the disk interface's by its number, 7, and BASIC by any other, or without the interface.
    /// </summary>
    [TestMethod]
    public void UpperRoms()
    {
        CpcBus bus = Machine(CpcModel.Cpc664).Bus;
        bus.Out(0xDF00, 7);
        bus.Read(0xC000).Should().Be(0x33);
        bus.AreaAt(0xC000).Should().Be(CpcMemoryArea.DiskRom);
        bus.Out(0xDF00, 6);
        bus.Read(0xC000).Should().Be(0x22);

        CpcBus without = Machine().Bus;
        without.Out(0xDF00, 7);
        without.Read(0xC000).Should().Be(0x22);
        without.In(0xFB7E).Should().Be(0xFF);

        ((Action)(() => _ = new CpcMachine(CpcModel.Cpc664, Roms(disk: false)))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new CpcRoms(new byte[0x4000]))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new CpcRoms(new byte[0x8000], new byte[0x2000]))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A 6128's eight arrangements of its blocks of RAM are the firmware manual's, and the other models have none.
    /// </summary>
    /// <param name="code">The arrangement.</param>
    /// <param name="blocks">The blocks at $0000, $4000, $8000 and $C000.</param>
    [TestMethod]
    [DataRow(0, "0123")]
    [DataRow(1, "0127")]
    [DataRow(2, "4567")]
    [DataRow(3, "0327")]
    [DataRow(4, "0423")]
    [DataRow(5, "0523")]
    [DataRow(6, "0623")]
    [DataRow(7, "0723")]
    public void RamArrangements(int code, string blocks)
    {
        CpcBus bus = Machine(CpcModel.Cpc6128).Bus;
        bus.Out(GateArray, 0x8C);
        for (int block = 0; block < 8; block++) { bus.Ram[block * CpcBus.BlockSize] = (byte)block; }
        bus.Out(GateArray, (byte)(0xC0 | code));
        bus.Arrangement.Should().Be(code);
        for (int slot = 0; slot < 4; slot++)
        {
            ushort address = (ushort)(slot * CpcBus.BlockSize);
            int block = blocks[slot] - '0';
            bus.Read(address).Should().Be((byte)block);
            bus.BlockAt(address).Should().Be(block);
            bus.AreaAt(address).Should().Be(block == slot ? CpcMemoryArea.Ram : CpcMemoryArea.Block3 + (block - 3));
            bus.Write(address, 0xAA);
            bus.Ram[block * CpcBus.BlockSize].Should().Be(0xAA);
        }

        CpcBus small = Machine(CpcModel.Cpc664).Bus;
        small.Out(GateArray, (byte)(0xC0 | code));
        small.Arrangement.Should().Be(0);
    }

    /// <summary>
    ///  Each access to the memory or a port waits for its turn, one in each microsecond.
    /// </summary>
    /// <param name="code">The instruction in hexadecimal.</param>
    /// <param name="microseconds">How long it takes.</param>
    [TestMethod]
    [DataRow("00", 1)]              // NOP, 4 T-states
    [DataRow("03", 2)]              // INC BC, 6
    [DataRow("7E", 2)]              // LD A,(HL), 4 + 3
    [DataRow("34", 3)]              // INC (HL), 4 + 4 + 3
    [DataRow("E5", 4)]              // PUSH HL, 5 + 3 + 3
    [DataRow("E1", 3)]              // POP HL, 4 + 3 + 3
    [DataRow("E3", 6)]              // EX (SP),HL, 4 + 3 + 4 + 3 + 5
    [DataRow("DBFF", 3)]            // IN A,(n), 4 + 3 + 4
    [DataRow("ED78", 4)]            // IN A,(C), 4 + 4 + 4
    [DataRow("ED79", 4)]            // OUT (C),A
    [DataRow("EDA0", 5)]            // LDI, 4 + 4 + 3 + 5
    [DataRow("EDA3", 5)]            // OUTI, 4 + 5 + 3 + 4
    [DataRow("DD7E00", 5)]          // LD A,(IX+0), 4 + 4 + 3 + 5 + 3
    [DataRow("CD0080", 5)]          // CALL, 4 + 3 + 4 + 3 + 3
    public void AccessesTakeTurns(string code, int microseconds)
    {
        // The next instruction's fetch gets the memory in the second T-state of a microsecond.
        CpcMachine machine = Machine(program: [.. Convert.FromHexString(code), 0x00]);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            BC = 0xFFFF,
            HL = 0x8000,
            SP = 0x9000,
            A = 0xFF
        };

        machine.StepInstruction();
        machine.Clock.Should().BeInRange((ulong)((microseconds * 4) - 3), (ulong)(microseconds * 4));
    }

    /// <summary>
    ///  The interrupt comes every 52 lines from two lines into the vertical sync, six times a frame.
    /// </summary>
    [TestMethod]
    public void InterruptEvery52Lines()
    {
        CpcMachine machine = Machine();
        SetCrtc(machine.Bus);
        CpcVideo video = machine.Bus.Video;

        // The first sync puts the counter in step.
        WaitForSync(machine);
        WaitForSync(machine);
        ulong start = machine.Clock;
        List<ulong> clocks = [];
        while (clocks.Count < 13)
        {
            machine.StepCycle();
            if (!video.InterruptRequest) { continue; }
            clocks.Add(machine.Clock - start);
            video.Acknowledge();
        }

        // The end of the second line's horizontal sync, of 14 microseconds from the 47th character.
        clocks[0].Should().Be(Line + ((46 + 14) * 4));
        for (int i = 1; i < clocks.Count; i++) { (clocks[i] - clocks[i - 1]).Should().Be(52 * Line); }
    }

    /// <summary>
    ///  The Z80's acknowledge takes the counter's top bit off, so after a late one the next interrupt is still 20 lines
    ///  on or more, and the mode byte's bit 4 starts the count again and withdraws an interrupt that waits.
    /// </summary>
    [TestMethod]
    public void InterruptCounter()
    {
        CpcMachine machine = Machine();
        SetCrtc(machine.Bus);
        CpcVideo video = machine.Bus.Video;
        WaitForSync(machine);
        while (!video.InterruptRequest || video.InterruptCounter != 40) { machine.StepCycle(); }
        video.Acknowledge();
        video.InterruptRequest.Should().BeFalse();
        video.InterruptCounter.Should().Be(8);

        while (!video.InterruptRequest || video.InterruptCounter != 30) { machine.StepCycle(); }
        machine.Bus.Out(GateArray, 0x9C);
        video.InterruptRequest.Should().BeFalse();
        video.InterruptCounter.Should().Be(0);
    }

    /// <summary>
    ///  The Z80 takes the interrupt in mode 1 at $0038, and that acknowledges it.
    /// </summary>
    [TestMethod]
    public void InterruptIsTaken()
    {
        // IM 1, EI, JR to itself.
        CpcMachine machine = Machine(program: [0xED, 0x56, 0xFB, 0x18, 0xFE]);
        SetCrtc(machine.Bus);
        while (machine.StepInstruction().Stop != StepStop.InterruptEntered) { }
        machine.Processor.Registers.PC.Should().Be(0x0038);
        machine.Bus.Video.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  The Z80 looks at the interrupt as an instruction's last T-state starts, by which a request that comes in its third
    ///  is there for a <c>NOP</c> (CRTC Compendium, 27.7.2), and just too late for a <c>DEC DE</c>, whose sixth is as early
    ///  in its microsecond as a <c>NOP</c>'s second (SHAKER's test of it, module D). An <c>ADD HL,DE</c>'s last is in time,
    ///  as it starts when the request comes.
    /// </summary>
    /// <param name="instruction">The instruction that runs, of one byte.</param>
    /// <param name="clocks">
    ///  The T-states from the start of the microsecond of the request to its acknowledge, of each kind that comes: an
    ///  instruction of more than one microsecond starts with the request or in a microsecond before.
    /// </param>
    [TestMethod]
    [DataRow(0x00, "10")]
    [DataRow(0x13, "10 14")]
    [DataRow(0x19, "10 18")]
    public void InterruptWaitsForTheInstructionThatStartsWithIt(int instruction, string clocks)
    {
        // IM 1, EI, JP $0100, and from there one instruction to the end of the ROM, with NOP, EI and RET for the interrupt.
        byte[] program = new byte[0x4000];
        Array.Fill(program, (byte)instruction);
        ReadOnlySpan<byte> start = [0xED, 0x56, 0xFB, 0xC3, 0x00, 0x01];
        start.CopyTo(program);
        (program[0x38], program[0x39], program[0x3A]) = (0x00, 0xFB, 0xC9);
        CpcMachine machine = Machine(program: program);
        SetCrtc(machine.Bus);
        HashSet<ulong> waits = [];
        for (int i = 0; i < 9; i++)
        {
            while (!machine.Bus.Video.InterruptRequest) { machine.StepCycle(); }
            ulong asked = machine.Clock;
            while (machine.Bus.Video.InterruptRequest) { machine.StepCycle(); }
            waits.Add(machine.Clock - asked);
        }

        // What still runs, and the acknowledge's two T-states, two automatic waits and the gate array's.
        string.Join(' ', waits.Order()).Should().Be(clocks);
    }

    /// <summary>
    ///  A key is read from its row through the sound chip's port, which port C's low bits choose.
    /// </summary>
    [TestMethod]
    public void KeyboardIsReadThroughTheSoundChip()
    {
        CpcBus bus = Machine().Bus;
        bus.Keyboard.SetKey(CpcKey.Q, down: true);
        bus.Keyboard.SetJoystick(0, CpcJoystick.Up | CpcJoystick.Fire2);

        // Address register 14, as the firmware does: on port A, then BDIR and BC1, then neither.
        bus.Out(PpiControl, 0x82);
        bus.Out(PortA, 14);
        bus.Out(PortC, 0xC0);
        bus.Out(PortC, 0x00);

        // Port A becomes an input, and BC1 with a row reads it.
        bus.Out(PpiControl, 0x92);
        int row = (int)CpcKey.Q >> 3;
        bus.Out(PortC, (byte)(0x40 | row));
        bus.In(PortA).Should().Be((byte)(0xFF ^ (1 << ((int)CpcKey.Q & 7))));
        bus.Out(PortC, 0x49);
        bus.In(PortA).Should().Be(0xEE);
        bus.Out(PortC, 0x4A);
        bus.In(PortA).Should().Be(0xFF);
    }

    /// <summary>
    ///  The sound chip's registers are written through port A and port C.
    /// </summary>
    [TestMethod]
    public void SoundChipIsWritten()
    {
        CpcBus bus = Machine().Bus;
        bus.Out(PpiControl, 0x82);
        foreach ((byte register, byte value) in (ReadOnlySpan<(byte, byte)>)[(7, 0x3F), (8, 15), (9, 15)])
        {
            bus.Out(PortA, register);
            bus.Out(PortC, 0xC0);
            bus.Out(PortC, 0x00);
            bus.Out(PortA, value);
            bus.Out(PortC, 0x80);
            bus.Out(PortC, 0x00);
        }

        // With tone and noise off a channel is its volume alone.
        bus.Audio.Chip.ChannelLevel(0).Should().BePositive().And.Be(bus.Audio.Chip.ChannelLevel(1));
        bus.Audio.Chip.ChannelLevel(2).Should().Be(0);
    }

    /// <summary>
    ///  Port B has the vertical sync, the links, <c>/EXP</c>, the printer's <c>BUSY</c> and the cassette, and port C
    ///  runs the cassette.
    /// </summary>
    [TestMethod]
    public void PortBInputs()
    {
        CpcMachine machine = Machine();
        CpcBus bus = machine.Bus;
        bus.IsTapeMotorOn.Should().BeFalse("nothing has made port C an output");
        bus.Out(PpiControl, 0x82);
        SetCrtc(bus);
        while (bus.Video.Crtc.VerticalSync) { machine.StepCycle(); }
        bus.In(PortB).Should().Be(0x7E);
        bus.CassetteDrive.Play(SpectrumTape.FromTzx([.. "ZXTape!"u8, 0x1A, 1, 20, 0x2B, 1, 0, 0, 0, 1, 0x12, 0xFF, 0xFF, 1, 0]), "high");
        bus.Out(PortC, 0x10);
        machine.Run((CpcCassette.MillisecondsBefore * 4000) + 4);
        bus.Out(PortC, 0x00);
        bus.In(PortB).Should().Be(0xFE);
        WaitForSync(machine);
        bus.In(PortB).Should().Be(0xFF);

        CpcBus withDisk = Machine(CpcModel.Cpc6128).Bus;
        withDisk.Out(PpiControl, 0x82);
        (withDisk.In(PortB) & 0x20).Should().Be(0);

        bus.Out(PortC, 0x30);
        bus.IsTapeMotorOn.Should().BeTrue();
        bus.TapeOutput.Should().BeTrue();
        bus.Out(PortC, 0x00);
        bus.IsTapeMotorOn.Should().BeFalse();
        bus.TapeOutput.Should().BeFalse();
    }

    /// <summary>
    ///  The printer takes seven bits as the port's bit 7 goes to 1, and its <c>BUSY</c> is port B's bit 6.
    /// </summary>
    [TestMethod]
    public void Printer()
    {
        CpcMachine machine = Machine();
        SlowPrinter printer = new(1000);
        machine.Bus.PrinterPort.Connect(printer);
        machine.Bus.Out(PpiControl, 0x82);
        machine.Bus.Out(0xEF00, 0x41);
        printer.Characters.Should().BeEmpty();
        machine.Bus.Out(0xEF00, 0xC1);
        machine.Bus.Out(0xEF00, 0x41);
        printer.Characters.Should().Equal(0x41);
        (machine.Bus.In(PortB) & 0x40).Should().Be(0x40);
        machine.Run(1001);
        (machine.Bus.In(PortB) & 0x40).Should().Be(0);
    }

    /// <summary>
    ///  <c>BUSY</c> reads as 1 with nothing on the printer port, and as 0 once a file or a host that watches takes what
    ///  is printed.
    /// </summary>
    [TestMethod]
    public void PrinterBusyWithoutAPrinter()
    {
        CpcBus bus = Machine().Bus;
        bus.Out(PpiControl, 0x82);
        (bus.In(PortB) & 0x40).Should().Be(0x40);

        OutputDevice device = bus.PrinterPort.Device;
        device.Watched = true;
        (bus.In(PortB) & 0x40).Should().Be(0);
        device.Watched = false;
        (bus.In(PortB) & 0x40).Should().Be(0x40);

        device.Attach(new MemoryStream(), "listing.txt", "TXT");
        (bus.In(PortB) & 0x40).Should().Be(0);
    }

    /// <summary>
    ///  A byte's bits are the pens of two, four or eight pixels, by the mode. Mode 2's are a dot to the left of the others',
    ///  so that its last dot here is the next byte's.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="value">The byte.</param>
    /// <param name="pens">The pen of each of its eight dots.</param>
    [TestMethod]
    [DataRow(0, 0x80, "11110000")]
    [DataRow(0, 0x08, "22220000")]
    [DataRow(0, 0x20, "44440000")]
    [DataRow(0, 0x02, "88880000")]
    [DataRow(0, 0x55, "0000FFFF")]
    [DataRow(1, 0x80, "11000000")]
    [DataRow(1, 0x08, "22000000")]
    [DataRow(1, 0x5B, "22112233")]
    [DataRow(2, 0xA5, "01001010")]
    [DataRow(3, 0x88, "33330000")]
    [DataRow(3, 0x22, "00000000")]
    public void Pixels(int mode, int value, string pens)
    {
        CpcMachine machine = Machine();
        CpcBus bus = machine.Bus;
        SetCrtc(bus);

        // Sixteen of the gate array's colours that all differ.
        ReadOnlySpan<byte> colours = [0, 2, 3, 4, 5, 6, 7, 10, 11, 12, 13, 14, 15, 18, 19, 20];
        for (int pen = 0; pen < 16; pen++)
        {
            bus.Out(GateArray, (byte)pen);
            bus.Out(GateArray, (byte)(0x40 | colours[pen]));
        }

        bus.Out(GateArray, (byte)(0x8C | mode));
        bus.Ram[0xC000] = (byte)value;
        machine.Run(CpcVideo.FrameCycles * 3);
        byte[] pixels = new byte[bus.Video.Width * bus.Video.Height * 4];
        bus.Video.Render(pixels, scanned: true);

        ReadOnlySpan<uint> frame = MemoryMarshal.Cast<byte, uint>(pixels);
        int start = (PictureLine * 2 * CpcVideo.FrameWidth) + PictureDot;
        // A frame drawn from the RAM as it is now is the same as the one that was scanned.
        byte[] drawn = new byte[pixels.Length];
        bus.Video.Render(drawn, scanned: false);
        drawn.AsSpan().SequenceEqual(pixels).Should().BeTrue();

        // So is one drawn while the vertical sync is on.
        WaitForSync(machine);
        machine.Run(3 * Line);
        bus.Video.Render(drawn, scanned: false);
        drawn.AsSpan().SequenceEqual(pixels).Should().BeTrue();

        for (int dot = 0; dot < 8; dot++)
        {
            int pen = Convert.ToInt32(pens[dot].ToString(), 16);
            frame[start + dot].Should().Be(Dot(bus, pen), $"dot {dot}");
        }
    }

    /// <summary>
    ///  The 6845's address wraps in its 16K block, and its line is the address's bits 11 to 13.
    /// </summary>
    /// <param name="address">The 6845's address.</param>
    /// <param name="line">The line of the row.</param>
    /// <param name="expected">The RAM's address.</param>
    [TestMethod]
    [DataRow(0x3000, 0, 0xC000)]
    [DataRow(0x3000, 7, 0xF800)]
    [DataRow(0x33FF, 1, 0xCFFE)]
    [DataRow(0x3400, 1, 0xC800)]
    [DataRow(0x1028, 0, 0x4050)]
    public void ScreenAddresses(int address, int line, int expected) =>
        CpcVideo.ScreenAddress(address, line).Should().Be(expected);

    /// <summary>
    ///  The disk controller answers at $FB7E and $FB7F, and $FA7E runs both drives' motors.
    /// </summary>
    [TestMethod]
    public void DiskPorts()
    {
        CpcBus bus = Machine(CpcModel.Cpc6128).Bus;
        Upd765FloppyDrives disks = bus.Disks.Should().NotBeNull().And.Subject.As<Upd765FloppyDrives>();
        bus.Drives.Should().HaveCount(2);
        bus.In(0xFB7E).Should().Be(0x80);
        bus.Out(0xFA7E, 1);
        disks.IsMotorOn(0).Should().BeTrue();
        disks.IsMotorOn(1).Should().BeTrue();
        bus.Out(0xFA7E, 0);
        disks.IsMotorOn(0).Should().BeFalse();

        // Sense Interrupt Status with none to tell of: an invalid command's one byte, $80.
        bus.Out(0xFB7F, 0x08);
        for (int i = 0; i < 1000 && bus.In(0xFB7E) != 0xD0; i++) { disks.Controller.Advance(1); }
        bus.In(0xFB7E).Should().Be(0xD0);
        bus.In(0xFB7F).Should().Be(0x80);
    }

    /// <summary>
    ///  SHIFT is down for a frame before its key and until it is let go, so the scan that first finds the key
    ///  finds SHIFT.
    /// </summary>
    [TestMethod]
    public void AShiftIsTypedBeforeItsKey()
    {
        CpcKeyboard keyboard = new();
        CpcTyping typing = new(keyboard);
        typing.Type('A').Should().BeTrue();
        typing.Tick();
        int shifted = 0;
        int pressed = 0;
        keyboard.IsDown(CpcKey.Shift).Should().BeTrue();
        for (; !keyboard.IsDown(CpcKey.A); typing.Tick()) { shifted++; }
        for (; keyboard.IsDown(CpcKey.A); typing.Tick())
        {
            if (!keyboard.IsDown(CpcKey.Shift)) { break; }
            pressed++;
        }

        shifted.Should().Be(CpcTyping.ShiftFrames * CpcVideo.FrameCycles);
        pressed.Should().Be(CpcTyping.Frames * CpcVideo.FrameCycles);
        keyboard.IsDown(CpcKey.Shift).Should().BeFalse();
    }

    /// <summary>
    ///  Every printing character has a key, and a key is down for three frames and up for three.
    /// </summary>
    [TestMethod]
    public void Typing()
    {
        for (int code = ' '; code < 0x7F; code++)
        {
            if (code == '~') { continue; }
            CpcTyping.Key(code).Should().NotBeNull($"of '{(char)code}'");
        }

        CpcTyping.Key('~').Should().BeNull();
        CpcTyping.Key('"').Should().Be((CpcKey.D2, (CpcKey?)CpcKey.Shift));
        CpcTyping.Key('\u00A3').Should().Be((CpcKey.Caret, (CpcKey?)CpcKey.Shift));
        CpcTyping.Key('|').Should().Be((CpcKey.At, (CpcKey?)CpcKey.Shift));

        CpcMachine machine = Machine();
        IKeyboard keyboard = machine;
        CpcTyping.Key(keyboard.MaximumCode).Should().NotBeNull();
        Enumerable.Range(keyboard.MaximumCode + 1, 0x100).Any(code => CpcTyping.Key(code) is not null).Should().BeFalse();
        keyboard.Type('A').Should().BeTrue();
        keyboard.Type('~').Should().BeFalse();
        keyboard.Type('\r').Should().BeTrue();
        keyboard.Type('\n').Should().BeTrue();
        keyboard.Pending.Should().Be(2);
        machine.Run(1 + (CpcTyping.ShiftFrames * CpcVideo.FrameCycles));
        machine.Bus.Keyboard.IsDown(CpcKey.A).Should().BeTrue();
        machine.Bus.Keyboard.IsDown(CpcKey.Shift).Should().BeTrue();
        machine.Run(3 * CpcVideo.FrameCycles);
        machine.Bus.Keyboard.IsDown(CpcKey.A).Should().BeFalse();
        machine.Run(3 * CpcVideo.FrameCycles);
        machine.Bus.Keyboard.IsDown(CpcKey.Return).Should().BeTrue();
        machine.Bus.Keyboard.IsDown(CpcKey.Shift).Should().BeFalse();
    }

    /// <summary>
    ///  A reset puts the ROMs and the first arrangement of the RAM back, and keeps what the RAM holds.
    /// </summary>
    [TestMethod]
    public void ResetKeepsRam()
    {
        CpcMachine machine = Machine(CpcModel.Cpc6128);
        machine.Bus.Out(GateArray, 0x8C);
        machine.Bus.Out(GateArray, 0xC2);
        machine.Bus.Out(0xDF00, 7);
        machine.Bus.Write(0x1234, 0x56);
        machine.Reset();
        machine.Bus.Ram[0x11234].Should().Be(0x56);
        machine.Bus.Arrangement.Should().Be(0);
        machine.Bus.AreaAt(0x0000).Should().Be(CpcMemoryArea.Firmware);
        machine.Bus.AreaAt(0xC000).Should().Be(CpcMemoryArea.Basic);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
    }

    private const ulong Line = 64 * 4;

    // Where the picture starts in the frame: 72 lines after the vertical sync does, of which it leaves out 36, and 18
    // microseconds after the horizontal one, of which it leaves out 15, but the gate array shows it one late.
    private const int PictureLine = 72 - 36;
    private const int PictureDot = (18 - 15 + 1) * 16;

    // A pen's colour as the frame has it, from the border when it has that colour.
    private static uint Dot(CpcBus bus, int pen)
    {
        bus.Out(GateArray, CpcVideo.BorderPen);
        bus.Out(GateArray, (byte)(0x40 | bus.Video.Colour(pen)));
        byte[] pixels = new byte[bus.Video.Width * bus.Video.Height * 4];
        bus.Video.Render(pixels, scanned: false);
        return MemoryMarshal.Read<uint>(pixels);
    }

    // The firmware's registers for 50 Hz (SOFT 968, Appendix XII).
    private static void SetCrtc(CpcBus bus)
    {
        ReadOnlySpan<byte> values = [63, 40, 46, 0x8E, 38, 0, 25, 30, 0, 7, 0, 0, 0x30, 0];
        for (int register = 0; register < values.Length; register++)
        {
            bus.Out(0xBC00, (byte)register);
            bus.Out(0xBD00, values[register]);
        }
    }

    // Runs to the start of a vertical sync, acknowledging each interrupt at once.
    private static void WaitForSync(CpcMachine machine)
    {
        CpcVideo video = machine.Bus.Video;
        bool wasSync = true;
        while (wasSync || !video.Crtc.VerticalSync)
        {
            wasSync = video.Crtc.VerticalSync;
            machine.StepCycle();
            if (video.InterruptRequest) { video.Acknowledge(); }
        }
    }

    private static CpcMachine Machine(CpcModel model = CpcModel.Cpc464, params ReadOnlySpan<byte> program) =>
        new(model, Roms(model != CpcModel.Cpc464, program));

    // ROMs that are $11, $22 and $33 throughout, but for a program at $0000.
    private static CpcRoms Roms(bool disk, params ReadOnlySpan<byte> program)
    {
        byte[] system = new byte[0x8000];
        system.AsSpan(0, 0x4000).Fill(0x11);
        system.AsSpan(0x4000).Fill(0x22);
        program.CopyTo(system);
        byte[] diskRom = new byte[0x4000];
        diskRom.AsSpan().Fill(0x33);
        return disk ? new(system, diskRom) : new(system);
    }
}
