// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The CX5M's board, without its ROMs: its slots, its FM unit and the music keyboard.
/// </summary>
[TestClass]
public class Cx5mMachineTests
{
    // Port A of the 8255 with slot 3 in page 0 and slot 0 in the others, and with slot 3 in every page.
    private const byte UnitInPage0 = 0x03;
    private const byte UnitEverywhere = 0xFF;

    /// <summary>
    ///  Slot 0 has the ROM in the lower half and the RAM in the upper, and slots 1 and 2 are cartridges.
    /// </summary>
    [TestMethod]
    public void SlotsAreTheManuals()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        bus.Ram.Length.Should().Be(0x8000);
        bus.Read(0x7FFF).Should().Be(0x11);
        bus.AreaAt(0x7FFF).Should().Be(MsxMemoryArea.Rom);
        bus.AreaAt(0x8000).Should().Be(MsxMemoryArea.Ram);
        bus.Write(0x8000, 0x55);
        bus.Write(0xFFFF, 0x66);
        bus.Write(0x7FFF, 0x77);
        bus.Read(0x7FFF).Should().Be(0x11);
        bus.Read(0x8000).Should().Be(0x55);
        bus.Read(0xFFFF).Should().Be(0x66, "no slot is expanded");
        bus.Ram[0].Should().Be(0x55);
        bus.Ram[0x7FFF].Should().Be(0x66);
        bus.SubslotAt(0xFFFF).Should().BeNull();

        byte[] first = new byte[0x4000];
        byte[] second = new byte[0x4000];
        first[0] = 0x41;
        second[0] = 0x42;
        bus.Cartridge = new(first);
        bus.SecondCartridge = new(second);
        Select(bus, 0b0101);
        bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.Cartridge);
        bus.Read(0x4000).Should().Be(0x41);
        Select(bus, 0b1010);
        bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.Cartridge2);
        bus.Read(0x4000).Should().Be(0x42);
        Select(bus, UnitEverywhere);
        bus.SubslotAt(0x4000).Should().BeNull();
        machine.Reset();
        bus.Read(0x0000).Should().Be(0x11);
        bus.Read(0x8000).Should().Be(0x55, "a reset leaves the RAM");
    }

    /// <summary>
    ///  A disk interface takes slot 2, which then has no cartridge.
    /// </summary>
    [TestMethod]
    public void DiskInterfaceTakesTheSecondSlot()
    {
        byte[] rom = new byte[0x4000];
        rom.AsSpan().Fill(0x33);
        MsxMachine machine = MsxMachine.CreateCx5m(Roms(), Unit(), diskInterface: new(rom, MsxModel.Cx5m));
        machine.Bus.SecondCartridgeSlot.Should().BeNull();
        Select(machine.Bus, 0b1010);
        machine.Bus.AreaAt(0x4000).Should().Be(MsxMemoryArea.DiskInterface);
        machine.Bus.Read(0x4000).Should().Be(0x33);
        machine.Devices.Select(device => device.Id).Should().Contain("midi");
        machine.Bus.DiskInterface?.Drives[0].Info.Controller.Should().Be("FD1793 in slot 2");
    }

    /// <summary>
    ///  The video display processor is the 9929A, or the CX5MU's 9918A, and no other.
    /// </summary>
    [TestMethod]
    public void VideoIsPalOrNtsc()
    {
        Machine().Bus.Tms9918?.LinesPerFrame.Should().Be(313);
        MsxMachine.CreateCx5m(Roms(), fmUnit: null, Tms9918Model.Tms9918A).Bus.Tms9918?.LinesPerFrame.Should().Be(262);
        Action other = () => MsxMachine.CreateCx5m(Roms(), fmUnit: null, Tms9918Model.Tms9928A);
        other.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The sound chip reads at <c>$A2</c> and <c>$A6</c>, and nothing at the odd ports beside them.
    /// </summary>
    [TestMethod]
    public void SoundChipReadsAtEvenPorts()
    {
        MsxBus bus = Machine().Bus;
        bus.Out(0xA0, 7);
        bus.Out(0xA1, 0xB8);
        bus.In(0xA2).Should().Be(0xB8);
        bus.In(0xA6).Should().Be(0xB8);
        bus.In(0xA3).Should().Be(0xFF);
        bus.In(0xA7).Should().Be(0xFF);
    }

    /// <summary>
    ///  The FM unit's ROM repeats in every page but for the last 128 bytes of each, which have the registers. The larger
    ///  one takes two pages.
    /// </summary>
    /// <param name="size">The ROM's size.</param>
    [TestMethod]
    [DataRow(MsxFmUnit.RomSize)]
    [DataRow(MsxFmUnit.LargeRomSize)]
    public void UnitAnswersInItsSlot(int size)
    {
        MsxBus bus = Machine(size).Bus;
        Select(bus, UnitEverywhere);
        for (int page = 0; page < 4; page++)
        {
            int start = page << 14;
            byte expected = (byte)(size == MsxFmUnit.LargeRomSize ? 0x80 + (page & 1) : 0x80);
            bus.Read((ushort)start).Should().Be(expected);
            bus.Read((ushort)(start + 0x3F7F)).Should().Be(expected);
            bus.AreaAt((ushort)(start + 0x3F7F)).Should().Be(MsxMemoryArea.FmRom);
            bus.AreaAt((ushort)(start + 0x3F80)).Should().Be(MsxMemoryArea.Empty);
            bus.Read((ushort)(start + 0x3FEF)).Should().Be(0xFF);
            bus.AreaAt((ushort)(start + 0x3FF0)).Should().Be(MsxMemoryArea.FmRegisters);
            bus.AreaAt((ushort)(start + 0x3FF7)).Should().Be(MsxMemoryArea.FmRegisters);
            bus.AreaAt((ushort)(start + 0x3FF8)).Should().Be(MsxMemoryArea.Empty);
        }

        Action wrong = () => Unit(0x2000);
        wrong.Should().Throw<ArgumentException>().WithMessage("*16K or 32K, not 8192 bytes*");
    }

    /// <summary>
    ///  Without the unit, as in a YIS503F, slot 3 is empty.
    /// </summary>
    [TestMethod]
    public void SlotIsEmptyWithoutTheUnit()
    {
        MsxMachine machine = MsxMachine.CreateCx5m(Roms(), fmUnit: null);
        Select(machine.Bus, UnitEverywhere);
        machine.Bus.AreaAt(0x3FF0).Should().Be(MsxMemoryArea.Empty);
        machine.Bus.Read(0x0000).Should().Be(0xFF);
        machine.Devices.Select(device => device.Id).Should().NotContain("midi");
    }

    /// <summary>
    ///  Registers 0 and 1 are the YM2151's, whose timer asks for an interrupt, and the rest the YM2148's. A debugger's
    ///  read takes no byte from MIDI.
    /// </summary>
    [TestMethod]
    public void RegistersReachBothChips()
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        MsxFmUnit unit = bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        Select(bus, UnitInPage0);
        bus.Write(0x3FF0, 0x14);
        bus.Write(0x3FF1, 0x05);
        bus.Read(0x3FF0).Should().Be(0x80, "busy");
        bus.Read(0x3FF1).Should().Be(0x80);
        machine.Run(80_000);
        bus.InterruptRequest.Should().BeTrue("timer A has run out");
        bus.Read(0x3FF1).Should().Be(1);

        bus.Write(0x3FF6, 0x05);
        unit.MidiSender.Send(0x90);
        machine.Run(10);
        bus.Read(0x3FF6).Should().Be(3);
        bus.Peek(0x3FF5).Should().Be(0x90);
        bus.Read(0x3FF6).Should().Be(3);
        bus.Read(0x3FF5).Should().Be(0x90);
        bus.Read(0x3FF6).Should().Be(1);
        ((IMemoryInspection)machine).KindAt(0x3FF0).Should().Be(MemoryKind.Io);
        ((IMemoryInspection)machine).CanPoke(0x3FF0).Should().BeFalse();

        machine.Reset();
        bus.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  The Z80 waits a clock for a register, for reads and writes, and none for the ROM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="clocks">The clocks of <c>LD A,(address)</c>: 13 and the fetch's one, and the register's.</param>
    [TestMethod]
    [DataRow(0x3F00, 14)]
    [DataRow(0x3FF1, 15)]
    [DataRow(0x3FF5, 15)]
    [DataRow(0x3FF8, 14)]
    public void RegistersWait(int address, int clocks)
    {
        foreach (byte opcode in new byte[] { 0x3A, 0x32 })
        {
            MsxMachine machine = Machine();
            Select(machine.Bus, UnitInPage0);
            byte[] program = [opcode, (byte)address, (byte)(address >> 8)];
            program.CopyTo(machine.Bus.Ram);
            machine.Processor.Registers = machine.Processor.Registers with { PC = 0x8000 };
            machine.StepInstruction().Cycles.Should().Be((ulong)clocks);
        }
    }

    /// <summary>
    ///  Two accesses in a row wait once, since the unit's flip-flops aren't ready for the second, unless the Z80 takes a
    ///  T-state between them.
    /// </summary>
    /// <param name="opcode">The instruction's first byte, with <c>$3FF0</c> after it and in HL; SP is $3FF2.</param>
    /// <param name="clocks">Its clocks, the fetch's one and the registers' among them.</param>
    [TestMethod]
    [DataRow(0x22, 18, DisplayName = "LD [$3FF0],HL")]
    [DataRow(0x2A, 18, DisplayName = "LD HL,[$3FF0]")]
    [DataRow(0xE5, 13, DisplayName = "PUSH HL")]
    [DataRow(0x34, 14, DisplayName = "INC [HL]")]
    public void RegistersInARowWaitOnce(int opcode, int clocks)
    {
        MsxMachine machine = Machine();
        Select(machine.Bus, UnitInPage0);
        new byte[] { (byte)opcode, 0xF0, 0x3F }.CopyTo(machine.Bus.Ram);
        for (int run = 0; run < 2; run++)
        {
            machine.Processor.Registers = machine.Processor.Registers with { PC = 0x8000, HL = 0x3FF0, SP = 0x3FF2 };
            machine.StepInstruction().Cycles.Should().Be((ulong)clocks);
        }
    }

    /// <summary>
    ///  In interrupt mode 2 the unit gives the vector for its own interrupts, and another for the rest.
    /// </summary>
    /// <param name="midi">Whether MIDI interrupts, or else the YM2151's timer.</param>
    /// <param name="handler">The handler that runs.</param>
    [TestMethod]
    [DataRow(true, 0x9100)]
    [DataRow(false, 0x9200)]
    public void VectorsTellInterruptsApart(bool midi, int handler)
    {
        MsxMachine machine = Machine();
        MsxBus bus = machine.Bus;
        Select(bus, UnitInPage0);
        bus.Write(0x3FF3, 0x10);
        bus.Write(0x3FF4, 0x12);
        new byte[] { 0x00, 0x91, 0x00, 0x92 }.CopyTo(bus.Ram[0x1010..]);

        // LD A,$90 / LD I,A / IM 2 / EI / JR -2
        new byte[] { 0x3E, 0x90, 0xED, 0x47, 0xED, 0x5E, 0xFB, 0x18, 0xFE }.CopyTo(bus.Ram);
        bus.Ram[0x1100] = 0x76;
        bus.Ram[0x1200] = 0x76;
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0x8000, SP = 0xF000 };
        if (midi)
        {
            bus.Write(0x3FF6, 0x0D);
            bus.FmUnit?.MidiSender.Send(0xFE);
        }
        else
        {
            bus.Write(0x3FF0, 0x10);
            bus.Write(0x3FF1, 0xFF);
            bus.Write(0x3FF0, 0x14);
            bus.Write(0x3FF1, 0x05);
        }

        machine.Run(2000);
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Processor.Registers.PC.Should().BeInRange((ushort)handler, (ushort)(handler + 1));
    }

    /// <summary>
    ///  Each of the music keyboard's lines selects six keys, on bits 0 to 2 and 4 to 6, and the first the lowest C on
    ///  bit 7 as well.
    /// </summary>
    [TestMethod]
    public void MusicKeyboardIsAMatrix()
    {
        MsxBus bus = Machine().Bus;
        MsxMusicKeyboard keyboard = bus.FmUnit?.Keyboard ?? throw new AssertFailedException("There is no unit.");
        Select(bus, UnitInPage0);
        int[] bits = [0x01, 0x02, 0x04, 0x10, 0x20, 0x40];
        for (int key = 0; key < MsxMusicKeyboard.Keys; key++)
        {
            keyboard.SetKey(key, down: true);
            keyboard.IsDown(key).Should().BeTrue();
            int expected = key == 0 ? 0x80 : bits[(key - 1) % 6];
            for (int line = 0; line < 8; line++)
            {
                bus.Write(0x3FF2, (byte)(1 << line));
                bool isItsLine = line == Math.Max(key - 1, 0) / 6;
                bus.Read(0x3FF2).Should().Be((byte)(isItsLine ? ~expected : 0xFF), $"key {key}, line {line}");
            }

            keyboard.SetKey(key, down: false);
        }

        keyboard.SetKey(1, down: true);
        keyboard.SetKey(14, down: true);
        bus.Write(0x3FF2, 0xFF);
        bus.Read(0x3FF2).Should().Be(0xFC, "two lines at once");
        keyboard.ReleaseAll();
        bus.Read(0x3FF2).Should().Be(0xFF);
        Action high = () => keyboard.SetKey(MsxMusicKeyboard.Keys, down: true);
        high.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  MIDI OUT's bytes reach the host at 31,250 baud.
    /// </summary>
    [TestMethod]
    public void MidiGoesOut()
    {
        MsxMachine machine = Machine();
        MsxFmUnit unit = machine.Bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        Select(machine.Bus, UnitInPage0);
        machine.Bus.Write(0x3FF6, 0x01);
        machine.Bus.Write(0x3FF5, 0xF8);
        machine.Run(1145);
        unit.Midi.Held.IsEmpty.Should().BeTrue();
        machine.Run(1);
        unit.Midi.Held.SequenceEqual<byte>([0xF8]).Should().BeTrue();
        unit.Midi.Input.Should().BeSameAs(unit.MidiSender);
    }

    /// <summary>
    ///  The FM unit is heard, a silent one not.
    /// </summary>
    [TestMethod]
    public void UnitIsHeard()
    {
        MsxMachine machine = Machine();
        Select(machine.Bus, UnitInPage0);
        CollectingAudioSink sink = new();
        ((IAudioSource)machine).Attach(sink);
        machine.Run(100_000);
        ((IAudioSource)machine).Flush();
        float silent = Peak(sink);
        foreach ((int register, int value) in new[]
        {
            (0x20, 0xC7), (0x28, 0x4A), (0x40, 1), (0x80, 0x1F), (0x08, 0x08)
        })
        {
            machine.Bus.Write(0x3FF0, (byte)register);
            machine.Bus.Write(0x3FF1, (byte)value);
        }

        machine.Run(100_000);
        ((IAudioSource)machine).Flush();
        (Peak(sink) - silent).Should().BeApproximately(0.225f, 0.01f, "a quarter of the chip's level, times the unit's");
    }

    /// <summary>
    ///  The keyboard has no keypad.
    /// </summary>
    [TestMethod]
    public void KeyboardHasNoKeypad()
    {
        MsxKeyboard keyboard = Machine().Bus.Keyboard;
        keyboard.Has(MsxKey.Space).Should().BeTrue();
        keyboard.Has(MsxKey.Keypad5).Should().BeFalse();
        keyboard.Has(MsxKey.KeypadPlus).Should().BeFalse();
        keyboard.Has(MsxKey.Execute).Should().BeFalse();
        keyboard.IsJapanese.Should().BeFalse();
    }

    private static MsxMachine Machine(int unitSize = MsxFmUnit.LargeRomSize) =>
        MsxMachine.CreateCx5m(Roms(), Unit(unitSize));

    private static MsxRoms Roms()
    {
        byte[] bios = new byte[MsxRoms.BiosSize];
        bios.AsSpan().Fill(0x11);
        return new(bios);
    }

    private static MsxFmUnit Unit(int size = MsxFmUnit.LargeRomSize)
    {
        byte[] rom = new byte[size];
        for (int i = 0; i < size; i++) { rom[i] = (byte)(0x80 + (i >> 14)); }
        return new(rom);
    }

    private static void Select(MsxBus bus, byte slots)
    {
        bus.Out(0xAB, 0x82);
        bus.Out(0xA8, slots);
    }

    private static float Peak(CollectingAudioSink sink)
    {
        float peak = float.MinValue;
        foreach (float sample in sink.Samples) { peak = Math.Max(peak, sample); }
        return peak;
    }
}
