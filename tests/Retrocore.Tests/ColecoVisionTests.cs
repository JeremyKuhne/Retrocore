// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The ColecoVision's memory map, ports, controllers and wait states, with programs written here in place of OS7.
/// </summary>
[TestClass]
public class ColecoVisionTests
{
    /// <summary>
    ///  OS7 at <c>$0000</c>, nothing at <c>$2000</c>-<c>$5FFF</c>, 1K of RAM repeated through
    ///  <c>$6000</c>-<c>$7FFF</c>, and the cartridge from <c>$8000</c>, reading <c>$FF</c> past its end or with none.
    /// </summary>
    [TestMethod]
    public void MemoryMap()
    {
        byte[] os7 = new byte[ColecoRoms.Os7Size];
        os7[0x1FFF] = 0x5A;
        ColecoVisionMachine machine = new(new(os7));
        ColecoBus bus = machine.Bus;
        bus.Read(0x1FFF).Should().Be(0x5A);
        bus.Write(0x1FFF, 0x00);
        bus.Read(0x1FFF).Should().Be(0x5A, "OS7 is ROM");
        bus.Read(0x2000).Should().Be(0x00);
        bus.Read(0x5FFF).Should().Be(0x00);

        bus.Write(0x6000, 0x11);
        bus.Read(0x6400).Should().Be(0x11, "the 1K repeats");
        bus.Read(0x7C00).Should().Be(0x11);
        bus.Write(0x7FFF, 0x22);
        bus.Read(0x63FF).Should().Be(0x22);

        bus.Read(0x8000).Should().Be(0xFF, "the slot is empty");
        bus.Cartridge = new([0xAA, 0x55, 0x01]);
        bus.Read(0x8000).Should().Be(0xAA);
        bus.Read(0x8002).Should().Be(0x01);
        bus.Read(0x8003).Should().Be(0xFF, "past the cartridge's end");
        bus.Write(0x8000, 0x00);
        bus.Read(0x8000).Should().Be(0xAA);

        ColecoBus.Area(0x1FFF).Should().Be(ColecoMemoryArea.Rom);
        ColecoBus.Area(0x2000).Should().Be(ColecoMemoryArea.Expansion);
        ColecoBus.Area(0x6000).Should().Be(ColecoMemoryArea.Ram);
        ColecoBus.Area(0xFFFF).Should().Be(ColecoMemoryArea.Cartridge);

        IMemoryInspection inspection = machine;
        inspection.KindAt(0x8002).Should().Be(MemoryKind.Rom);
        inspection.KindAt(0x8003).Should().Be(MemoryKind.None);
        inspection.KindAt(0x4000).Should().Be(MemoryKind.None);
        inspection.CanPoke(0x6123).Should().BeTrue();
        inspection.CanPoke(0x0000).Should().BeFalse();
        Action poke = () => inspection.Poke(0x8000, 0);
        poke.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A cartridge without bank switching is 1 byte to 32K, and an image is at most 2M.
    /// </summary>
    [TestMethod]
    public void CartridgeSizes()
    {
        Action empty = () => _ = new ColecoCartridge([]);
        empty.Should().Throw<ArgumentException>();
        Action large = () => _ = new ColecoCartridge(new byte[ColecoCartridge.MaximumImageSize + 1]);
        large.Should().Throw<ArgumentException>().WithMessage("A cartridge image is 1 byte to 2048K*");
        new ColecoCartridge(new byte[0xC000]).IsBanked.Should().BeTrue("three 16K banks switch");
        new ColecoCartridge(new byte[0xBFFF]).IsBanked.Should().BeFalse("two whole banks don't");
        Action standard = () => _ = new ColecoCartridge(
            new byte[ColecoCartridge.MaximumSize + 1],
            ColecoCartridgeKind.Standard);

        standard.Should().Throw<ArgumentException>().WithMessage("*without bank switching*");
        new ColecoCartridge(new byte[ColecoCartridge.MaximumSize]).Size.Should().Be(0x8000);
        Action os7 = () => _ = new ColecoRoms(new byte[0x1000]);
        os7.Should().Throw<ArgumentException>();
        Action model = () => _ = new ColecoVisionMachine(new(new byte[ColecoRoms.Os7Size]), Tms9918Model.Tms9918A);
        model.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Ports <c>$A0</c>-<c>$BF</c> reach the video display processor through all their mirrors, and the other read
    ///  ports outside the controllers' read <c>$FF</c>.
    /// </summary>
    [TestMethod]
    public void VideoPorts()
    {
        ColecoBus bus = new ColecoVisionMachine(new(new byte[ColecoRoms.Os7Size])).Bus;
        bus.Out(0xBF, 0x34);
        bus.Out(0xA1, 0x52);
        bus.Video.Address.Should().Be(0x1234);
        bus.Out(0xBE, 0x77);
        bus.Video.Memory[0x1234].Should().Be(0x77);
        bus.Out(0xA1, 0x07);
        bus.Out(0xBD, 0x87);
        bus.Video.Registers[7].Should().Be(0x07);
        bus.In(0xA1).Should().Be(0x00, "the status");
        bus.In(0x00).Should().Be(0xFF);
        bus.In(0x80).Should().Be(0xFF);
        bus.In(0xC0).Should().Be(0xFF);
    }

    /// <summary>
    ///  Writes to <c>$80</c>-<c>$9F</c> and <c>$C0</c>-<c>$DF</c> choose the halves both controllers show at
    ///  <c>$E0</c>-<c>$FF</c>, A1 choosing the controller; held lines read 0, and the keypad's keys read their codes.
    /// </summary>
    [TestMethod]
    public void Controllers()
    {
        ColecoBus bus = new ColecoVisionMachine(new(new byte[ColecoRoms.Os7Size])).Bus;
        bus.Out(0xC0, 0);
        bus.In(0xFC).Should().Be(0x7F, "nothing held");
        bus.Controller1.Press(ColecoButton.Up);
        bus.Controller1.Press(ColecoButton.LeftFire);
        bus.In(0xE0).Should().Be(0x3E);
        bus.In(0xE2).Should().Be(0x7F, "the second controller");
        bus.Controller2.Press(ColecoButton.Left);
        bus.Controller2.Press(ColecoButton.Down);
        bus.In(0xFF).Should().Be(0x73);

        bus.Out(0x9F, 0);
        bus.KeypadMode.Should().BeTrue();
        bus.In(0xE0).Should().Be(0x7F, "no key and the right button up");
        ColecoButton[] keys =
        [
            ColecoButton.Key0, ColecoButton.Key1, ColecoButton.Key2, ColecoButton.Key3, ColecoButton.Key4,
            ColecoButton.Key5, ColecoButton.Key6, ColecoButton.Key7, ColecoButton.Key8, ColecoButton.Key9,
            ColecoButton.Star, ColecoButton.Pound
        ];

        byte[] codes = [0x0A, 0x0D, 0x07, 0x0C, 0x02, 0x03, 0x0E, 0x05, 0x01, 0x0B, 0x09, 0x06];
        for (int index = 0; index < keys.Length; index++)
        {
            bus.Controller1.Press(keys[index]);
            bus.In(0xE0).Should().Be((byte)(0x70 | codes[index]), keys[index].ToString());
            bus.Controller1.Release(keys[index]);
        }

        bus.Controller1.Press(ColecoButton.Key1);
        bus.Controller1.Press(ColecoButton.Key2);
        bus.In(0xE0).Should().Be(0x75, "two keys read as the lines both leave high");
        bus.Controller1.Press(ColecoButton.RightFire);
        bus.In(0xE0).Should().Be(0x35);
        bus.Controller1.ReleaseAll();
        bus.In(0xE0).Should().Be(0x7F);
        bus.Controller1.IsPressed(ColecoButton.RightFire).Should().BeFalse();
    }

    /// <summary>
    ///  Each opcode fetch takes a wait state, and an output to the sound chip lasts 32 T-states while the other
    ///  outputs take their 4.
    /// </summary>
    [TestMethod]
    public void WaitStates()
    {
        // NOP / LD A,$90 / OUT [$FF],A / OUT [$C0],A / OUT [$80],A
        ColecoVisionMachine machine = Machine(0x00, 0x3E, 0x90, 0xD3, 0xFF, 0xD3, 0xC0, 0xD3, 0x80);
        machine.Bus.KeypadMode.Should().BeTrue("the keypad halves at power-on, as in MAME");
        machine.Bus.Audio.Chip.Attenuation(0).Should().Be(15);
        machine.StepInstruction().Cycles.Should().Be(5, "NOP's 4 and the M1 wait");
        machine.StepInstruction().Cycles.Should().Be(8);
        machine.StepInstruction().Cycles.Should().Be(40, "M1, the port's read and the 32 T-state output");
        machine.Bus.Audio.Chip.Attenuation(0).Should().Be(0, "the write reached the chip");
        machine.StepInstruction().Cycles.Should().Be(12);
        machine.Bus.KeypadMode.Should().BeFalse();
        machine.StepInstruction().Cycles.Should().Be(12);
        machine.Bus.KeypadMode.Should().BeTrue();
    }

    /// <summary>
    ///  The frame interrupt, enabled by register 1's bit 5, is the Z80's NMI, which jumps to <c>$0066</c>: at power-on
    ///  the beam is on the line after the frame shown (line 244), so the frame flag comes 251 lines and 37 dots later.
    /// </summary>
    /// <param name="enable">Whether the program enables the interrupt.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void FrameInterruptIsTheNmi(bool enable)
    {
        // LD A,$20 or $00 / OUT [$BF],A / LD A,$81 / OUT [$BF],A / JR $
        byte[] program = [0x3E, enable ? (byte)0x20 : (byte)0x00, 0xD3, 0xBF, 0x3E, 0x81, 0xD3, 0xBF, 0x18, 0xFE];
        ColecoVisionMachine machine = Machine(program);
        ulong flag = (ulong)(((251 * Tms9918.ClocksPerLine) + 74 - ColecoTiming.VideoClocksPerCycle) / 3);
        bool tookNmi = false;
        while (!tookNmi && machine.Processor.CycleCount < flag + 1000)
        {
            tookNmi = machine.StepInstruction().Stop == StepStop.InterruptEntered;
        }

        (machine.Bus.Video.Status & 0x80).Should().Be(0x80);
        tookNmi.Should().Be(enable);
        if (!enable) { return; }
        machine.Processor.Registers.PC.Should().Be(0x0066);
        machine.Processor.CycleCount.Should().BeInRange(flag + 11, flag + 13 + 11, "the loop's JR, then the response");
        machine.Bus.Video.InterruptRequest.Should().BeTrue("until the status is read");
    }

    /// <summary>
    ///  Reset restarts the Z80 at <c>$0000</c> and leaves the RAM as it was.
    /// </summary>
    [TestMethod]
    public void ResetKeepsRam()
    {
        ColecoVisionMachine machine = Machine(0x00, 0x00, 0x00);
        machine.Bus.Write(0x6010, 0x42);
        machine.StepInstruction();
        machine.Reset();
        machine.Processor.Registers.PC.Should().Be(0);
        machine.Bus.Read(0x6010).Should().Be(0x42);
        ((IMachineLifecycle)machine).AtResetEntry.Should().BeTrue();
        ((IMachine)machine).Id.Should().Be("colecovision");
        ((IMachineClock)machine).TicksPerSecond.Should().Be(ClockRate.FromHertz(3_579_545));
    }

    // A machine whose OS7 is the program given.
    private static ColecoVisionMachine Machine(params byte[] program)
    {
        byte[] os7 = new byte[ColecoRoms.Os7Size];
        program.CopyTo(os7, 0);
        return new(new(os7));
    }
}
