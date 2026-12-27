// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The MSX's board, without its ROM: slots, ports, keyboard, joysticks, printer and timing.
/// </summary>
[TestClass]
public class MsxMachineTests
{
    /// <summary>
    ///  Connecting a printer starts its clock even if the board has no other adapter work to do.
    /// </summary>
    /// <param name="enhanced">Whether to use an MSX2+ instead of a first-generation MSX.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ConnectingPrinterStartsItsClock(bool enhanced)
    {
        MsxMachine machine = enhanced ? MsxMachine.CreateFsA1wx(FsA1wxMachineTests.Roms()) : Machine(0);
        MsxBus bus = machine.Bus;
        SlowPrinter printer = new(7);
        machine.Run(100);
        bus.PrinterPort.Connect(printer);
        bus.Out(0x91, 0x41);
        bus.Out(0x90, 0);
        machine.Run(6);
        bus.In(0x90).Should().Be(0xFF);
        machine.StepCycle();
        bus.In(0x90).Should().Be(0xFD);
        printer.Characters.Should().Equal((byte)0x41);
    }

    /// <summary>
    ///  Every page shows the ROM from a reset until the 8255 is written, and port A then selects each page's slot.
    /// </summary>
    [TestMethod]
    public void SlotsSelectEachPage()
    {
        MsxMachine machine = Machine(0x11);
        MsxBus bus = machine.Bus;
        bus.Cartridge = new(Cartridge(0x4000, init: 0x4010));
        bus.AreaAt(0xC000).Should().Be(MsxMemoryArea.Rom);
        bus.Read(0x8000).Should().Be(0x11, "the ROM repeats");

        // Page 0 the ROM, 1 the cartridge, 2 the expansion bus and 3 the RAM.
        bus.Out(0xAB, 0x82);
        bus.Out(0xA8, 0b01_11_10_00);
        bus.In(0xA8).Should().Be(0b01_11_10_00);
        bus.SlotAt(0x7FFF).Should().Be(2);
        bus.Read(0x4000).Should().Be((byte)'A');
        bus.Read(0x8000).Should().Be(0xFF, "nothing is there");
        bus.Write(0xC123, 0x77);
        bus.Write(0x0000, 0x88);
        bus.Read(0xC123).Should().Be(0x77);
        bus.Read(0x0000).Should().Be(0x11, "a ROM isn't written");
        bus.Out(0xA8, 0x55);
        bus.Read(0x0000).Should().Be(0, "the RAM under the ROM wasn't either");

        machine.Reset();
        bus.AreaAt(0xC123).Should().Be(MsxMemoryArea.Rom);
        bus.Ram[0xC123].Should().Be(0x77, "a reset leaves the RAM");
    }

    /// <summary>
    ///  A cartridge goes where its header says, and an 8K one repeats through its page.
    /// </summary>
    /// <param name="size">Its size.</param>
    /// <param name="init">Its header's INIT, or 0 for one with only TEXT, at <c>$8010</c>.</param>
    /// <param name="start">Where it goes.</param>
    [TestMethod]
    [DataRow(0x2000, 0x4010, 0x4000)]
    [DataRow(0x4000, 0x4010, 0x4000)]
    [DataRow(0x4000, 0x8010, 0x8000)]
    [DataRow(0x4000, 0, 0x8000)]
    [DataRow(0x8000, 0x8010, 0x4000)]
    [DataRow(0xC000, 0x4010, 0x4000)]
    [DataRow(0x10000, 0x4010, 0)]
    public void HeaderPlacesCartridge(int size, int init, int start)
    {
        MsxCartridge cartridge = new(Cartridge(size, init));
        cartridge.Start.Should().Be((ushort)start);
        cartridge.Read((ushort)(start + 1)).Should().Be((byte)'B');
        cartridge.Answers((ushort)(start + 0x2000)).Should().BeTrue();
        cartridge.Read((ushort)(start + 0x2001)).Should().Be(size == 0x2000 ? (byte)'B' : (byte)0);
        if (start > 0) { cartridge.Answers((ushort)(start - 1)).Should().BeFalse(); }
        if (start + size < 0x10000) { cartridge.Read((ushort)(start + Math.Max(size, 0x4000))).Should().Be(0xFF); }
    }

    /// <summary>
    ///  An image whose header is 16K in starts at <c>$0000</c>, one without any at <c>$4000</c>, and one that is empty,
    ///  doesn't fit where it is put or is over 64K but not whole banks is refused.
    /// </summary>
    [TestMethod]
    public void OtherImages()
    {
        byte[] image = new byte[0xC000];
        Cartridge(0x4000, 0x4010).CopyTo(image, 0x4000);
        new MsxCartridge(image).Start.Should().Be(0);
        new MsxCartridge(new byte[0x4000]).Start.Should().Be(0x4000);
        ((Action)(() => _ = new MsxCartridge([]))).Should().Throw<ArgumentException>();
        Action tooLong = () => _ = new MsxCartridge(new byte[0x10001]);
        tooLong.Should().Throw<ArgumentException>().WithMessage("*whole 8K banks*");
        ((Action)(() => _ = new MsxCartridge(new byte[0x8001], 0x8000))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new MsxRoms(new byte[0x4000]))).Should().Throw<ArgumentException>();
        ((Action)(() => _ = new MsxMachine(new(new byte[MsxRoms.BiosSize]), Tms9918Model.Tms9928A))).Should()
            .Throw<ArgumentException>();
    }

    /// <summary>
    ///  Each opcode fetch takes one wait state: <c>NOP</c> takes 5 T-states and <c>RLC B</c>, which has two, 10.
    /// </summary>
    [TestMethod]
    public void OpcodeFetchesWait()
    {
        MsxMachine machine = Machine(0x00, 0xCB, 0x00, 0x3A, 0x00, 0x00);
        machine.StepInstruction().Cycles.Should().Be(5);
        machine.StepInstruction().Cycles.Should().Be(10);
        machine.StepInstruction().Cycles.Should().Be(14, "the wait is not for LD A,(nn)'s other reads");
    }

    /// <summary>
    ///  The video display processor's frame interrupt is the Z80's INT, answered in mode 1 in 13 T-states: its
    ///  acknowledge gets no wait state.
    /// </summary>
    [TestMethod]
    public void FrameInterrupts()
    {
        // IM 1; EI; JR $.
        MsxMachine machine = Machine(0xED, 0x56, 0xFB, 0x18, 0xFE);
        machine.Bus.Out(0x99, 0x20);
        machine.Bus.Out(0x99, 0x81);
        int instructions = 0;
        while (machine.Processor.Registers.PC != 0x0038)
        {
            instructions++.Should().BeLessThan(10_000, "a frame is under 60,000 T-states");
            ulong cycles = machine.StepInstruction().Cycles;
            if (machine.Processor.Registers.PC == 0x0038) { cycles.Should().Be(13); }
        }

        machine.Bus.In(0x99).Should().Be(0x80, "the frame flag");
        machine.Bus.InterruptRequest.Should().BeFalse("reading the status lets go of INT");
    }

    /// <summary>
    ///  The video display processor and the sound chip answer where their ports repeat, and the ports on either side of
    ///  the devices are empty.
    /// </summary>
    [TestMethod]
    public void PortsRepeat()
    {
        MsxBus bus = Machine().Bus;
        bus.Out(0x9F, 0x34);
        bus.Out(0x99, 0x52);
        bus.Out(0x9E, 0x77);
        MsxMameTraces.VideoMemory(bus)[0x1234].Should().Be(0x77);
        bus.Out(0xA4, 0);
        bus.Out(0xA5, 0x5A);
        bus.In(0xA2).Should().Be(0x5A);
        bus.In(0xA7).Should().Be(0x5A);
        bus.In(0xA0).Should().Be(0xFF, "the sound chip is read only with A1 set");
        bus.In(0x88).Should().Be(0xFF);
        bus.In(0xB0).Should().Be(0xFF);
    }

    /// <summary>
    ///  A key is read in its row and column, and keys held and typed don't let go of each other.
    /// </summary>
    [TestMethod]
    public void KeyboardMatrix()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.Out(0xAB, 0x82);
        bus.Keyboard.SetKey(MsxKey.A, down: true);
        bus.Keyboard.SetKey(MsxKey.Return, down: true);
        bus.Out(0xAA, 0x02);
        bus.In(0xA9).Should().Be(0xBF);
        bus.Out(0xAA, 0x07);
        bus.In(0xA9).Should().Be(0x7F);
        bus.Out(0xAA, 0x0F);
        bus.In(0xA9).Should().Be(0xFF, "no row");
        bus.Typing.Type('a').Should().BeTrue();
        machine.Run((ulong)(bus.Video.CyclesPerFrame * MsxTyping.Frames * 3));
        bus.Typing.IsActive.Should().BeFalse();
        bus.Keyboard.IsDown(MsxKey.A).Should().BeTrue("the user still holds it");

        IKeyMatrix matrix = machine;
        matrix.Press(MsxMachine.FirstMatrixKey + (int)MsxKey.F1).Should().BeTrue();
        bus.Keyboard.IsDown(MsxKey.F1).Should().BeTrue();
        matrix.Release(MsxMachine.FirstMatrixKey + (int)MsxKey.F1);
        bus.Keyboard.IsDown(MsxKey.F1).Should().BeFalse();
        matrix.Press(MsxMachine.FirstMatrixKey + 0x94).Should().BeFalse("row 9 has four keys");
        matrix.Press('a').Should().BeFalse();
    }

    /// <summary>
    ///  Every printable character has a key, some with SHIFT, and a control code has its letter with CTRL.
    /// </summary>
    [TestMethod]
    public void TypingCharacters()
    {
        for (int code = ' '; code < 0x7F; code++) { MsxTyping.Key(code).Should().NotBeNull($"${code:X2}"); }
        MsxTyping.Key('z').Should().Be(((MsxKey, MsxKey?))(MsxKey.Z, null));
        MsxTyping.Key('C').Should().Be(((MsxKey, MsxKey?))(MsxKey.C, MsxKey.Shift));
        MsxTyping.Key('!').Should().Be(((MsxKey, MsxKey?))(MsxKey.D1, MsxKey.Shift));
        MsxTyping.Key('9').Should().Be(((MsxKey, MsxKey?))(MsxKey.D9, null));
        MsxTyping.Key(11).Should().Be(((MsxKey, MsxKey?))(MsxKey.Home, null));
        MsxTyping.Key(18).Should().Be(((MsxKey, MsxKey?))(MsxKey.Insert, null));
        MsxTyping.Key(24).Should().Be(((MsxKey, MsxKey?))(MsxKey.Select, null));
        MsxTyping.Key(1).Should().Be(((MsxKey, MsxKey?))(MsxKey.A, MsxKey.Control));
        MsxTyping.Key(3).Should().Be(((MsxKey, MsxKey?))(MsxKey.Stop, MsxKey.Control));
        MsxTyping.Key(0x80).Should().BeNull();
    }

    /// <summary>
    ///  The sound chip's port A reads the joystick that port B selects, whose switches close only while its pin 8 is
    ///  low, and whose trigger lines the port can pull low itself.
    /// </summary>
    [TestMethod]
    public void Joysticks()
    {
        MsxBus bus = Machine().Bus;
        bus.SetJoystick(0, MsxJoystick.Up | MsxJoystick.TriggerA);
        bus.SetJoystick(1, MsxJoystick.Right | MsxJoystick.TriggerB);
        Joystick(bus, 0b0000_1111).Should().Be(0x2E);
        Joystick(bus, 0b0100_1111).Should().Be(0x17);
        Joystick(bus, 0b0001_1111).Should().Be(0x3F, "pin 8 is high");
        Joystick(bus, 0b0001_1101).Should().Be(0x1F, "pin 7 is pulled low");
    }

    /// <summary>
    ///  A character goes to the printer as STROBE falls.
    /// </summary>
    [TestMethod]
    public void Printer()
    {
        MsxMachine machine = Machine();
        foreach (char character in "MSX")
        {
            (machine.Bus.In(0x90) & 2).Should().Be(0, "the printer isn't busy");
            machine.Bus.Out(0x91, (byte)character);
            machine.Bus.Out(0x90, 0);
            machine.Bus.Out(0x90, 1);
        }

        machine.Bus.PrinterPort.Device.Held.ToArray().Should().Equal("MSX"u8.ToArray());
    }

    // Reads the joystick port with port B as given, port A an input.
    private static int Joystick(MsxBus bus, int portB)
    {
        bus.Out(0xA0, 7);
        bus.Out(0xA1, 0x80);
        bus.Out(0xA0, 15);
        bus.Out(0xA1, (byte)portB);
        bus.Out(0xA0, 14);
        return bus.In(0xA2) & 0x7F;
    }

    private static MsxMachine Machine(params byte[] program)
    {
        byte[] bios = new byte[MsxRoms.BiosSize];
        program.CopyTo(bios, 0);
        return new(new(bios));
    }

    private static byte[] Cartridge(int size, int init)
    {
        byte[] image = new byte[size];
        image[0] = (byte)'A';
        image[1] = (byte)'B';
        image[2] = (byte)init;
        image[3] = (byte)(init >> 8);
        if (init == 0)
        {
            image[8] = 0x10;
            image[9] = 0x80;
        }

        return image;
    }
}
