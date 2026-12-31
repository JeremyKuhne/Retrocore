// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's memory maps, ports and DMA, with ROMs written here, and SmartWriter's start with MAME's ROMs.
/// </summary>
[TestClass]
public class AdamTests
{
    /// <summary>
    ///  The memory map register's lower 32K: SmartWriter with EOS's second half (or its first, with EOS enabled),
    ///  RAM, expansion RAM (absent here: see <see cref="MemoryExpanderMaps"/>), or OS7 with RAM above it. ROM ignores
    ///  writes.
    /// </summary>
    [TestMethod]
    public void LowerMemoryMaps()
    {
        AdamMachine machine = new(Roms(), memoryExpander: false);
        AdamBus bus = machine.Bus;
        bus.MemoryMap.Should().Be(0, "the computer reset picks SmartWriter and RAM");
        bus.Read(0x0000).Should().Be(0x51);
        bus.Read(0x5FFF).Should().Be(0x52);
        bus.Read(0x6000).Should().Be(0xE2, "EOS's second half without EOS enabled");
        bus.Out(0x20, 0x02);
        bus.Read(0x6000).Should().Be(0xE1, "EOS's first half");
        bus.Read(0x7FFF).Should().Be(0xE3);
        bus.Write(0x0000, 0x00);
        bus.Read(0x0000).Should().Be(0x51, "SmartWriter is ROM");

        bus.Out(0x60, 0x01);
        bus.Read(0x0000).Should().Be(0x00, "the 64K RAM's lower half");
        bus.Write(0x0000, 0x77);
        bus.Read(0x0000).Should().Be(0x77);
        bus.Ram[0x0000].Should().Be(0x77);

        bus.Out(0x60, 0x02);
        bus.Read(0x0000).Should().Be(0xFF, "no expansion RAM");

        bus.Out(0x60, 0x03);
        bus.Read(0x0000).Should().Be(0x0F, "OS7");
        bus.Read(0x2000).Should().Be(0x00, "RAM above OS7");
        bus.Write(0x1FFF, 0x99);
        bus.Ram[0x1FFF].Should().Be(0x00, "OS7 is ROM");
        bus.Write(0x2000, 0x99);
        bus.Read(0x2000).Should().Be(0x99);
    }

    /// <summary>
    ///  The upper 32K: RAM, absent expansion ROM, expansion RAM (absent, but the cartridge after the cartridge
    ///  reset), or the cartridge.
    /// </summary>
    [TestMethod]
    public void UpperMemoryMaps()
    {
        AdamMachine machine = new(Roms(), memoryExpander: false);
        AdamBus bus = machine.Bus;
        bus.Cartridge = new([0xC1, 0xC2]);
        bus.Write(0x8000, 0x44);
        bus.Read(0x8000).Should().Be(0x44);
        bus.Ram[0x8000].Should().Be(0x44);

        bus.Out(0x60, 0x04);
        bus.Read(0x8000).Should().Be(0xFF, "no expansion ROM");
        bus.Out(0x60, 0x08);
        bus.Read(0x8000).Should().Be(0xFF, "no expansion RAM");
        bus.Out(0x60, 0x0C);
        bus.Read(0x8001).Should().Be(0xC2);
        bus.Write(0x8000, 0x00);
        bus.Read(0x8000).Should().Be(0xC1, "the cartridge is ROM");
        bus.Ram[0x8000].Should().Be(0x44);

        machine.ResetToCartridge();
        bus.GameMode.Should().BeTrue();
        bus.MemoryMap.Should().Be(0x0F, "the cartridge reset picks OS7 and the cartridge");
        bus.Read(0x0000).Should().Be(0x0F);
        bus.Read(0x8000).Should().Be(0xC1);
        bus.Out(0x60, 0x0B);
        bus.Read(0x8000).Should().Be(0xC1, "in game mode expansion RAM selects the cartridge");

        machine.Reset();
        bus.GameMode.Should().BeFalse();
        bus.MemoryMap.Should().Be(0);
    }

    /// <summary>
    ///  The memory expander's RAM, there by default: the lower 32K's expansion RAM setting reaches its lower half and
    ///  the upper 32K's its upper half, at the same address, apart from the board's RAM; the cartridge reset's game
    ///  mode still gives the upper half's setting to the cartridge, and the master's DMA reaches only the board's RAM.
    /// </summary>
    [TestMethod]
    public void MemoryExpanderMaps()
    {
        AdamMachine machine = new(Roms());
        AdamBus bus = machine.Bus;
        bus.HasMemoryExpander.Should().BeTrue("MAME's Adam has it in the right slot");
        bus.ExpanderRam.Length.Should().Be(0x10000);
        bus.Cartridge = new([0xC1, 0xC2]);

        bus.Out(0x60, 0x0A);
        bus.AreaAt(0x0000).Should().Be(AdamMemoryArea.ExpanderRam);
        bus.AreaAt(0x8000).Should().Be(AdamMemoryArea.ExpanderRam);
        bus.Read(0x1234).Should().Be(0x00);
        bus.Write(0x1234, 0x5A);
        bus.Write(0x9234, 0xA5);
        bus.Read(0x1234).Should().Be(0x5A);
        bus.Read(0x9234).Should().Be(0xA5);
        bus.ExpanderRam[0x1234].Should().Be(0x5A, "the lower 32K is the expander's lower half");
        bus.ExpanderRam[0x9234].Should().Be(0xA5, "the upper 32K is its upper half");
        bus.Ram[0x1234].Should().Be(0x00, "the board's RAM is apart");
        bus.Ram[0x9234].Should().Be(0x00);

        bus.Out(0x60, 0x05);
        bus.Read(0x1234).Should().Be(0x00, "the board's RAM again");
        bus.Read(0x8000).Should().Be(0xFF, "the expansion ROM setting is still empty");

        IMemoryInspection inspection = machine;
        bus.Out(0x60, 0x0A);
        inspection.KindAt(0x1234).Should().Be(MemoryKind.Ram);
        inspection.CanPoke(0x9234).Should().BeTrue();
        inspection.Poke(0x9235, 0x66);
        bus.ExpanderRam[0x9235].Should().Be(0x66);

        AdamMasterPins pins = machine.Bus.MasterPins;
        pins.WritePort(1, 0x12, 0xFF);
        pins.WritePort(4, 0x34, 0xFF);
        pins.WritePort(3, 0xEE, 0xFF);
        pins.WritePort(2, 0xFA, 0xFF);
        pins.StrobeOutput();
        bus.Ram[0x1234].Should().Be(0xEE, "DMA goes to the board's RAM, whatever the map");
        bus.ExpanderRam[0x1234].Should().Be(0x5A);

        machine.ResetToCartridge();
        bus.Out(0x60, 0x0A);
        bus.Read(0x8000).Should().Be(0xC1, "in game mode the upper expansion RAM setting selects the cartridge");
        bus.Read(0x1234).Should().Be(0x5A, "the lower half's setting still reaches the expander");
    }

    /// <summary>
    ///  The memory map and ADAMnet ports read back their low four bits; ports nothing answers read 0.
    /// </summary>
    [TestMethod]
    public void Ports()
    {
        AdamMachine machine = new(Roms());
        AdamBus bus = machine.Bus;
        bus.Out(0x7F, 0xF5);
        bus.In(0x60).Should().Be(0x05);
        bus.Out(0x3F, 0xF3);
        bus.In(0x20).Should().Be(0x03);
        bus.In(0x00).Should().Be(0x00);
        bus.In(0x40).Should().Be(0x00);
        bus.In(0x80).Should().Be(0x00);

        bus.Out(0xC0, 0x00);
        bus.KeypadMode.Should().BeFalse();
        bus.Out(0x80, 0x00);
        bus.KeypadMode.Should().BeTrue();
    }

    /// <summary>
    ///  With _DMA low, the master's port 3 output strobe writes port 3 to the Z80's RAM at ports 1 and 4's address
    ///  (_BWR low), or reads that RAM onto port 3's input and asks for the input strobe (_BWR high).
    /// </summary>
    [TestMethod]
    public void MasterDma()
    {
        AdamMachine machine = new(Roms());
        AdamMasterPins pins = machine.Bus.MasterPins;
        pins.WritePort(1, 0x12, 0xFF);
        pins.WritePort(4, 0x34, 0xFF);
        pins.Address.Should().Be(0x1234);
        pins.WritePort(3, 0xAB, 0xFF);

        pins.WritePort(2, 0xFA, 0x00);
        pins.DmaRequested.Should().BeFalse("undriven pins float high");
        pins.StrobeOutput();
        machine.Bus.Ram[0x1234].Should().Be(0x00, "without _DMA nothing happens");

        pins.WritePort(2, 0xFA, 0xFF);
        pins.DmaRequested.Should().BeTrue();
        pins.Writing.Should().BeTrue();
        pins.StrobeOutput();
        machine.Bus.Ram[0x1234].Should().Be(0xAB);

        machine.Bus.Ram[0x1234] = 0xCD;
        pins.DataOut.Should().Be(0x00);
        pins.WritePort(2, 0xFE, 0xFF);
        pins.Writing.Should().BeFalse();
        pins.StrobeOutput();
        pins.DataOut.Should().Be(0xCD);
        pins.InputStrobePending.Should().BeTrue();
        pins.ReadPort(3).Should().Be(0xCD);

        machine.Bus.TickNet();
        pins.InputStrobePending.Should().BeFalse("the next E cycle strobes it in");
    }

    /// <summary>
    ///  While the master holds _DMA low the Z80 gives up its bus between machine cycles, unless bus requests are off,
    ///  as in MAME.
    /// </summary>
    [TestMethod]
    public void DmaHoldsTheZ80()
    {
        AdamMachine machine = new(Roms());
        Step(machine, 100);
        machine.Processor.IsBusReleased.Should().BeFalse();

        machine.Bus.MasterPins.WritePort(2, 0xFE, 0xFF);
        Step(machine, 10);
        machine.Processor.IsBusReleased.Should().BeTrue();
        ushort pc = machine.Processor.Registers.PC;
        ulong cycles = machine.Processor.CycleCount;
        Step(machine, 100);
        machine.Processor.Registers.PC.Should().Be(pc);
        machine.Processor.CycleCount.Should().Be(cycles + 100, "held T-states still count");

        machine.Bus.MasterPins.WritePort(2, 0xFF, 0xFF);
        Step(machine, 10);
        machine.Processor.IsBusReleased.Should().BeFalse();

        machine.BusRequests = false;
        machine.Bus.MasterPins.WritePort(2, 0xFE, 0xFF);
        Step(machine, 10);
        machine.Processor.IsBusReleased.Should().BeFalse();
    }

    /// <summary>
    ///  Each key is its place in MAME's matrix: the row times 8 plus the column.
    /// </summary>
    [TestMethod]
    public void KeysAreMatrixPlaces()
    {
        ((int)AdamKey.WildCard).Should().Be(0);
        ((int)AdamKey.Undo).Should().Be(7);
        ((int)AdamKey.D1).Should().Be(8);
        ((int)AdamKey.A).Should().Be(3 * 8);
        ((int)AdamKey.Return).Should().Be((6 * 8) + 7);
        ((int)AdamKey.Space).Should().Be((7 * 8) + 4);
        ((int)AdamKey.Delete).Should().Be((8 * 8) + 7);
        ((int)AdamKey.Shift).Should().Be(10 * 8);
        ((int)AdamKey.Home).Should().Be(12 * 8);
        Enum.GetValues<AdamKey>().Should().HaveCount(74).And.OnlyHaveUniqueItems();
    }

    /// <summary>
    ///  Characters map to MAME's keys, with SHIFT for the second character on a key and for capitals; characters the
    ///  keyboard has no key for are left out.
    /// </summary>
    [TestMethod]
    public void TypedCharactersMapToKeys()
    {
        AdamTyping.Key('a').Should().Be((AdamKey.A, false));
        AdamTyping.Key('Z').Should().Be((AdamKey.Z, true));
        AdamTyping.Key('6').Should().Be((AdamKey.D6, false));
        AdamTyping.Key('_').Should().Be((AdamKey.D6, true));
        AdamTyping.Key('+').Should().Be((AdamKey.Plus, false));
        AdamTyping.Key('=').Should().Be((AdamKey.Plus, true));
        AdamTyping.Key('"').Should().Be((AdamKey.Quote, true));
        AdamTyping.Key('\n').Should().Be((AdamKey.Return, false));
        AdamTyping.Key('\b').Should().Be((AdamKey.Backspace, false));
        AdamTyping.Key(0x1B).Should().Be((AdamKey.Escape, false));
        AdamTyping.Key(0x7F).Should().BeNull();
        AdamTyping.Key('é').Should().BeNull();

        for (char c = ' '; c < (char)0x7F; c++)
        {
            AdamTyping.Key(c).Should().NotBeNull($"'{c}' has a key");
        }
    }

    /// <summary>
    ///  A shifted character holds SHIFT alone for <see cref="AdamTyping.ShiftCycles"/>, then the key with it for
    ///  <see cref="AdamTyping.HoldCycles"/>, then lets both go; the keyboard's columns show the typed keys in their
    ///  rows. RETURN's steps are <see cref="AdamTyping.ReturnCycles"/>, a key waits its own step before it goes down,
    ///  after the last is let go or typed while idle, and a line feed after a carriage return types nothing.
    /// </summary>
    [TestMethod]
    public void TypingHoldsShiftFirst()
    {
        AdamMachine machine = new(Roms());
        AdamKeyboardPins pins = machine.Bus.Keyboard.Pins;
        AdamTyping typing = machine.Bus.Typing;
        typing.Type('Q').Should().BeTrue();
        typing.Type('\u00E9').Should().BeFalse();
        typing.Pending.Should().Be(1);
        typing.IsActive.Should().BeTrue();

        Tick(typing, AdamTyping.HoldCycles - 1);
        Columns(pins, row: 10).Should().Be(0xFF, "a key typed while idle waits its step");
        typing.Tick();
        Columns(pins, row: 10).Should().Be(0xFE, "SHIFT goes down alone");
        Columns(pins, row: 2).Should().Be(0xFF);
        Tick(typing, AdamTyping.ShiftCycles);
        Columns(pins, row: 10).Should().Be(0xFE);
        Columns(pins, row: 2).Should().Be(0xFD, "Q goes down with SHIFT");
        Tick(typing, AdamTyping.HoldCycles);
        Columns(pins, row: 10).Should().Be(0xFF, "both are let go");
        Columns(pins, row: 2).Should().Be(0xFF);
        typing.Pending.Should().Be(0);
        typing.IsActive.Should().BeFalse("with no key left, typing is idle");

        typing.Type('a').Should().BeTrue();
        typing.Type('\r').Should().BeTrue();
        typing.Type('\n').Should().BeTrue();
        typing.Pending.Should().Be(2, "the line feed goes with the carriage return");
        Tick(typing, AdamTyping.HoldCycles);
        Columns(pins, row: 3).Should().Be(0xFE, "A is down");
        Tick(typing, AdamTyping.HoldCycles);
        Columns(pins, row: 3).Should().Be(0xFF);
        Tick(typing, AdamTyping.ReturnCycles - 1);
        Columns(pins, row: 6).Should().Be(0xFF, "RETURN waits its own step");
        typing.Tick();
        Columns(pins, row: 6).Should().Be(0x7F, "RETURN is down");
        Tick(typing, AdamTyping.ReturnCycles - 1);
        Columns(pins, row: 6).Should().Be(0x7F);
        typing.Tick();
        Columns(pins, row: 6).Should().Be(0xFF);
        typing.IsActive.Should().BeFalse();

        machine.Bus.Keyboard.SetKey(AdamKey.Home, down: true);
        Columns(pins, row: 12).Should().Be(0xFE);
        machine.Bus.Keyboard.ReleaseAll();
        Columns(pins, row: 12).Should().Be(0xFF);
    }

    /// <summary>
    ///  Control-C, which stops a SmartBASIC program, holds CONTROL alone and then C with it, and lets both go.
    /// </summary>
    [TestMethod]
    public void TypingHoldsControlForBreak()
    {
        AdamMachine machine = new(Roms());
        AdamKeyboardPins pins = machine.Bus.Keyboard.Pins;
        AdamTyping typing = machine.Bus.Typing;
        typing.Type(AdamTyping.Break).Should().BeTrue();
        Tick(typing, AdamTyping.HoldCycles);
        Columns(pins, row: 9).Should().Be(0xFE, "CONTROL goes down alone");
        Columns(pins, row: 4).Should().Be(0xFF);
        Tick(typing, AdamTyping.ShiftCycles);
        Columns(pins, row: 9).Should().Be(0xFE);
        Columns(pins, row: 4).Should().Be(0xFB, "C goes down with it");
        Tick(typing, AdamTyping.HoldCycles);
        Columns(pins, row: 9).Should().Be(0xFF);
        Columns(pins, row: 4).Should().Be(0xFF);
        typing.IsActive.Should().BeFalse();
    }

    // Selects one row as the firmware does, with only its direction bit set, and reads the columns.
    private static byte Columns(AdamKeyboardPins pins, int row)
    {
        pins.WritePort(3, 0x00, row < 8 ? (byte)(1 << row) : (byte)0);
        pins.WritePort(4, 0x00, row < 8 ? (byte)0 : (byte)(1 << (row - 8)));
        return pins.ReadPort(1);
    }

    private static void Tick(AdamTyping typing, int cycles)
    {
        for (int i = 0; i < cycles; i++) { typing.Tick(); }
    }

    /// <summary>
    ///  With the master's DMA holding the Z80 off the bus, as the board does, SmartWriter starts and shows the screen
    ///  it shows without (as MAME runs it, which <see cref="AdamOracleTests"/> checks).
    /// </summary>
    [TestMethod]
    public void SmartWriterStartsWithBusRequests()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms();
        byte[] Screen(bool busRequests)
        {
            AdamMachine machine = new(roms) { BusRequests = busRequests };
            machine.Run((ulong)(10.0 * ColecoTiming.ClockHertz));
            byte[] pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
            machine.Bus.Video.Render(pixels, scanned: true);
            return pixels;
        }

        Screen(busRequests: true).Should().Equal(Screen(busRequests: false));
    }

    private static void Step(AdamMachine machine, int cycles)
    {
        for (int i = 0; i < cycles; i++) { machine.StepCycle(); }
    }

    // ROMs marked at their ends: the Z80's programs spin, and the 6801s' reset vectors point at a spin.
    private static AdamRoms Roms()
    {
        byte[] os7 = new byte[ColecoRoms.Os7Size];
        os7[0] = 0x0F;
        byte[] smartWriter = new byte[AdamRoms.SmartWriterSize];
        smartWriter[0] = 0x51;
        smartWriter[1] = 0x18;
        smartWriter[2] = 0xFD;
        smartWriter[^1] = 0x52;
        byte[] eos = new byte[AdamRoms.EosSize];
        eos[0] = 0xE1;
        eos[0x2000] = 0xE2;
        eos[0x1FFF] = 0xE3;
        byte[] microcontroller = new byte[AdamRoms.MicrocontrollerSize];
        microcontroller[0] = 0x20;
        microcontroller[1] = 0xFE;
        microcontroller[^2] = 0xF8;
        microcontroller[^1] = 0x00;
        return new(os7, smartWriter, eos, microcontroller, microcontroller);
    }
}
