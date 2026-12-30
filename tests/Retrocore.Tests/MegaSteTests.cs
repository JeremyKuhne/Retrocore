// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  What the Mega STE adds to the STE, from its schematic and what TOS does with it: the clock switch and the cache,
///  the system control unit, the two serial ports and the high-density drive.
/// </summary>
[TestClass]
public class MegaSteTests
{
    private const uint Switch = 0xFF_8E21;
    private const uint SystemMask = 0xFF_8E01;
    private const uint SystemState = 0xFF_8E03;
    private const uint SoftwareInterrupt = 0xFF_8E05;
    private const uint SlotInterrupt = 0xFF_8E07;
    private const uint FirstByte = 0xFF_8E09;
    private const uint SlotMask = 0xFF_8E0D;
    private const uint SlotState = 0xFF_8E0F;
    private const uint Density = 0xFF_860E;
    private const uint SerialControl = 0xFF_8C85;
    private const uint SerialData = 0xFF_8C87;
    private const uint Configuration = 0xFF_9200;
    private const uint Program = 0x1000;
    private const int Fast = 0xFE;
    private const int FastWithCache = 0xFF;

    /// <summary>
    ///  Its registers are the STE's with its own, and switches where the STE has controller ports. Nothing answers for
    ///  the coprocessor and the VME slot.
    /// </summary>
    [TestMethod]
    public void Decoding()
    {
        StBus bus = StBoard.CreateMegaSte();
        bus.ReadWord(0xE0_1000).Should().Be(0x800);
        bus.ReadWord(Configuration).Should().Be(0xBFFF);
        bus.ReadWord(Configuration + 2).Should().Be(0xFFFF);
        bus.Controllers.Should().BeNull();
        bus.Area(0xFF_FC21).Should().Be(StMemoryArea.Clock);
        bus.Area(0xFF_FA40).Should().Be(StMemoryArea.None);
        bus.Area(0xDF_0000).Should().Be(StMemoryArea.None);
        bus.Area(0xFF_8C80).Should().Be(StMemoryArea.SerialController);
        bus.ReadWord(Density).Should().Be(0xFFFC);
        bus.WriteWord(Density, 3);
        bus.ReadWord(Density).Should().Be(0xFFFF);
        bus.FloppyController.IsHighDensity.Should().BeTrue();
        bus.ReadByte(Switch).Should().Be(0xFC);
        bus.WriteByte(Switch, FastWithCache);
        bus.Peek(Switch).Should().Be(0xFF);
        bus.Reset();
        bus.ReadByte(Switch).Should().Be(0xFC);
        bus.FloppyController.IsHighDensity.Should().BeFalse();

        StBus ste = StBoard.CreateSte();
        ste.Area(Switch).Should().Be(StMemoryArea.None);
        ste.Area(SystemMask).Should().Be(StMemoryArea.None);
        ste.Area(0xFF_8C81).Should().Be(StMemoryArea.None);
    }

    /// <summary>
    ///  The control unit holds every interrupt until its mask lets it through: the system's for blanking, the slot's
    ///  for the serial controller and the 68901. The reset switch clears the masks, and the reset line doesn't.
    /// </summary>
    [TestMethod]
    public void ControlUnitMasksInterrupts()
    {
        StBus bus = StBoard.CreateMegaSte();
        bus.RunTo(1000);
        bus.ReadByte(SystemState).Should().Be(0x14, "a line and a frame have started");
        bus.InterruptLevel.Should().Be(0);
        bus.WriteByte(SystemMask, 0x04);
        bus.InterruptLevel.Should().Be(2);
        bus.WriteByte(SystemMask, 0x15);
        bus.ReadByte(SystemMask).Should().Be(0x14, "it has no bit 0");
        bus.InterruptLevel.Should().Be(4);
        Acknowledge(bus, 4).Ending.Should().Be(BusEnding.Peripheral);
        Acknowledge(bus, 2).Ending.Should().Be(BusEnding.Peripheral);
        bus.ReadByte(SystemState).Should().Be(0);
        bus.InterruptLevel.Should().Be(0);

        bus.WriteByte(SoftwareInterrupt, 1);
        bus.InterruptLevel.Should().Be(0);
        bus.WriteByte(SystemMask, 0x02);
        bus.InterruptLevel.Should().Be(1);
        bus.WriteByte(SlotInterrupt, 1);
        bus.ReadByte(SlotState).Should().Be(0x08);
        bus.WriteByte(SlotMask, 0x08);
        bus.InterruptLevel.Should().Be(3);
        bus.WriteByte(SlotInterrupt, 0);
        bus.InterruptLevel.Should().Be(1);

        bus.RunTo(2000);
        bus.ReadByte(SystemState).Should().Be(0x06, "another line has started");
        Acknowledge(bus, 1).Ending.Should().Be(BusEnding.Peripheral);
        Acknowledge(bus, 3).Ending.Should().Be(BusEnding.Peripheral);
        bus.ReadByte(SystemState).Should().Be(0x06, "these are not blanking's, and wait until a program ends them");

        bus.WriteByte(FirstByte, 0x5A);
        bus.Reset();
        bus.ReadByte(SystemMask).Should().Be(0x02);
        bus.PressReset();
        bus.ReadByte(SystemMask).Should().Be(0);
        bus.ReadByte(SlotMask).Should().Be(0);
        bus.ReadByte(SoftwareInterrupt).Should().Be(0);
        bus.ReadByte(FirstByte).Should().Be(0x5A);
    }

    /// <summary>
    ///  The serial controller interrupts at level 5 with its own vector, here as TOS sets it up, and its channel B
    ///  sends at the rate of the 68000's 8 MHz.
    /// </summary>
    [TestMethod]
    public void SerialPortSendsAndInterrupts()
    {
        StBus bus = StBoard.CreateMegaSte();
        byte[] setup = [4, 0x44, 2, 0x60, 9, 0x01, 11, 0x50, 12, 24, 13, 0, 14, 0x02, 14, 0x03, 5, 0xEA, 1, 0x02, 9, 0x09];
        foreach (byte value in setup) { bus.WriteByte(SerialControl, value); }
        bus.WriteByte(SlotMask, 0x60);
        bus.WriteByte(SerialData, 'A');
        bus.RunTo(100);
        bus.InterruptLevel.Should().Be(5, "its buffer is empty as the byte goes out");
        bus.ReadByte(SlotState).Should().Be(0x20);
        bus.Read(0xFF_FFFB, Vector, out ushort vector).Ending.Should().Be(BusEnding.Acknowledged);
        vector.Should().Be(0xFF60, "channel B's transmitter is status 0");
        bus.WriteByte(SerialControl, 0x28);
        bus.InterruptLevel.Should().Be(0);

        // Ten bits of 16 times 2 x (24 + 2) clocks.
        bus.RunTo(8300);
        bus.Modem2?.Device.Held.ToArray().Should().BeEmpty();
        bus.RunTo(8500);
        bus.Modem2?.Device.Held.ToArray().Should().Equal((byte)'A');
        bus.Serial2?.Device.Held.ToArray().Should().BeEmpty();
    }

    /// <summary>
    ///  A loop of a <c>NOP</c> and a branch reads three words and works two clocks inside: 14 clocks at 8 MHz with the
    ///  ROM's words, which don't wait; at 16 MHz only the two take half the time, and with the cache all do.
    /// </summary>
    /// <param name="speed">The clock switch.</param>
    /// <param name="clocks">The clocks of 8 MHz that a time around takes.</param>
    [TestMethod]
    [DataRow(0xF4, 14)]
    [DataRow(Fast, 13)]
    [DataRow(FastWithCache, 7)]
    public void SwitchChangesTheSpeed(int speed, int clocks)
    {
        // MOVE.B #speed,$FFFF8E21; NOP; BRA.S -4
        StMachine machine = Create([0x11, 0xFC, 0x00, (byte)speed, 0x8E, 0x21, 0x4E, 0x71, 0x60, 0xFC]);
        for (int i = 0; i < 20; i++) { machine.StepInstruction(); }
        ulong start = machine.Clock;
        for (int i = 0; i < 200; i++) { machine.StepInstruction(); }
        (machine.Clock - start).Should().Be((ulong)(100 * clocks));
        machine.PressReset();
        machine.Bus.Accelerator?.IsFast.Should().BeFalse();
    }

    /// <summary>
    ///  The faster processor does not halve the delay of the display signal on the 8 MHz board.
    /// </summary>
    [TestMethod]
    public void TimerBDelayUsesBoardClocksInFastMode()
    {
        StBus bus = StBoard.CreateMegaSte();
        bus.WriteByte(Switch, FastWithCache);
        bus.Accelerator?.IsFast.Should().BeTrue();
        bus.RunToBeam(34, 372);
        ulong comparison = bus.Glue.NextSlot;
        bus.WriteByte(0xFF_FA21, 2);
        bus.WriteByte(0xFF_FA1B, 8);

        bus.PassMegaSteTo(comparison);
        bus.PassMegaSteTo(comparison + 16);
        bus.ReadByte(0xFF_FA21).Should().Be(2);
        bus.PassMegaSteTo(comparison + 17);
        bus.ReadByte(0xFF_FA21).Should().Be(1);
    }

    /// <summary>
    ///  Batches see the same SCU lines at each boundary, including across writes that change the processor's clock.
    /// </summary>
    /// <param name="speed">The fast setting, with or without the cache.</param>
    [TestMethod]
    [DataRow(Fast)]
    [DataRow(FastWithCache)]
    public void BatchesPreserveInterruptsAcrossSpeedChanges(int speed)
    {
        byte[] code =
        [
            0x11, 0xFC, 0x00, (byte)speed, 0x8E, 0x21, // MOVE.B #speed,$FFFF8E21
            0x4E, 0x71, 0x4E, 0x71,                   // NOP; NOP
            0x11, 0xFC, 0x00, 0x00, 0x8E, 0x21,       // MOVE.B #0,$FFFF8E21
            0x12, 0x38, 0x8E, 0x03,                   // MOVE.B $FFFF8E03,D1
            0x60, 0xEA                                // BRA.S to the start
        ];

        StMachine eager = Create(code);
        StMachine batched = Create(code);
        eager.Bus.WriteByte(SystemMask, 0x14);
        batched.Bus.WriteByte(SystemMask, 0x14);
        Random random = new(8530);
        int horizontal = 0;
        int vertical = 0;
        while (eager.Clock < 200_000)
        {
            int count = random.Next(1, 25);
            for (int step = 0; step < count; step++) { eager.Step(); }
            batched.RunSteps(count);
            Assert.AreEqual(eager.Clock, batched.Clock);
            Assert.AreEqual(eager.Processor.Clocks, batched.Processor.Clocks);
            Assert.AreEqual(eager.Processor.Registers, batched.Processor.Registers);
            Assert.AreEqual(eager.LastCycle, batched.LastCycle);
            Assert.AreEqual(eager.Processor.InterruptLevel, batched.Processor.InterruptLevel);
            Assert.AreEqual(eager.Bus.InterruptLevel, batched.Bus.InterruptLevel);
            Assert.AreEqual(eager.Bus.ControlUnit?.Read(1), batched.Bus.ControlUnit?.Read(1));
            Assert.AreEqual(eager.Bus.SerialController?.Now, batched.Bus.SerialController?.Now);
            int level = eager.Bus.InterruptLevel;
            if (level is 2 or 4)
            {
                if (level == 2) { horizontal++; }
                else { vertical++; }
                Acknowledge(eager.Bus, level);
                Acknowledge(batched.Bus, level);
            }
        }

        Assert.IsGreaterThan(100, horizontal);
        Assert.IsGreaterThanOrEqualTo(2, vertical);
    }

    /// <summary>
    ///  A write to the switch takes the time of the speed it started at, as the change comes with its end.
    /// </summary>
    [TestMethod]
    public void SwitchChangesAfterItsWrite()
    {
        StBus bus = StBoard.CreateMegaSte();
        M68000BusAccess odd = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);
        int board = Switch(Fast);
        Switch(Fast).Should().Be((2 * (4 + board)) - 4);
        Switch(0xF4).Should().Be((2 * (4 + board)) - 4);
        Switch(0xF4).Should().Be(board);

        int Switch(ushort value) => bus.Write(0xFF_8E21, odd, value).WaitClocks;
    }

    /// <summary>
    ///  The cache answers a second read of a word in four of the 68000's clocks, until another word takes its place or
    ///  another master has the bus. A register is never in it.
    /// </summary>
    [TestMethod]
    public void CacheHoldsWords()
    {
        const int hit = 0;
        const int miss = 4;
        StBus bus = StBoard.CreateMegaSte();
        Wait(bus, Program).Should().Be(0, "it isn't on");
        bus.WriteByte(Switch, FastWithCache);
        Wait(bus, Program).Should().Be(miss);
        Wait(bus, Program).Should().Be(hit);
        Wait(bus, Program + 2).Should().Be(miss);
        Wait(bus, Program + 0x4000).Should().Be(miss);
        Wait(bus, Program).Should().Be(miss, "16 KB on is the same word of the cache");
        Wait(bus, 0xFF_820A).Should().Be(miss);
        Wait(bus, 0xFF_820A).Should().Be(miss);

        // A write takes the board's time, and the next read has it.
        bus.Write(Program, Data, 0x1234).WaitClocks.Should().Be(miss);
        Wait(bus, Program).Should().Be(hit);
        bus.ReadWord(Program).Should().Be(0x1234);

        bus.WriteByte(Switch, Fast);
        Wait(bus, Program).Should().Be(miss);
        bus.WriteByte(Switch, FastWithCache);
        Wait(bus, Program).Should().Be(miss, "it was emptied as it went off");
        Wait(bus, Program).Should().Be(hit);

        // One word of the blitter's.
        bus.WriteWord(0xFF_8A36, 1);
        bus.WriteWord(0xFF_8A38, 1);
        bus.WriteWord(0xFF_8A32, 0);
        bus.WriteWord(0xFF_8A34, 0x2000);
        bus.WriteWord(0xFF_8A3A, 0);
        bus.WriteByte(0xFF_8A3C, 0x80);
        bus.RunTo(100);
        bus.Blitter?.IsBusy.Should().BeFalse();
        Wait(bus, Program).Should().Be(miss);
    }

    /// <summary>
    ///  With its clock doubled the floppy controller reads and writes a disk of 18 sectors to a track, and can't read
    ///  one of 9, which it reads without.
    /// </summary>
    /// <param name="sectors">The disk's sectors to a track.</param>
    /// <param name="highDensity">Whether the clock is doubled.</param>
    /// <param name="found">Whether it finds the sector.</param>
    [TestMethod]
    [DataRow(18, true, true)]
    [DataRow(18, false, false)]
    [DataRow(9, true, false)]
    [DataRow(9, false, true)]
    public void HighDensityDisksNeedTheFastClock(int sectors, bool highDensity, bool found)
    {
        byte[] image = new byte[80 * 2 * sectors * StBoard.SectorSize];
        int last = (sectors - 1) * StBoard.SectorSize;
        image[last] = 0xA5;
        StBus bus = StBoard.CreateMegaSte();
        bus.FloppyController.Insert(0, StDiskFormat.Read(image));
        bus.WriteByte(0xFF_8800, 7);
        bus.WriteByte(0xFF_8802, 0xC0);
        bus.WriteByte(0xFF_8800, 14);
        bus.WriteByte(0xFF_8802, 0x05);
        if (highDensity) { bus.WriteWord(Density, 3); }

        // The sector register, a count of one sector, and the command.
        bus.WriteByte(0xFF_860D - 4, 0);
        bus.WriteByte(0xFF_860B, 0x10);
        bus.WriteByte(0xFF_860D, 0);
        bus.WriteWord(0xFF_8606, 0x90);
        bus.WriteWord(0xFF_8606, 0x190);
        bus.WriteWord(0xFF_8606, 0x90);
        bus.WriteWord(0xFF_8604, 1);
        bus.WriteWord(0xFF_8606, 0x84);
        bus.WriteWord(0xFF_8604, sectors);
        bus.WriteWord(0xFF_8606, 0x80);
        bus.WriteWord(0xFF_8604, 0x80);
        ulong clock = bus.DeviceClock;
        while (!bus.FloppyController.InterruptRequest) { bus.RunTo(clock += 64); }
        (bus.ReadWord(0xFF_8604) & 0x10).Should().Be(found ? 0 : 0x10);
        bus.ReadByte(Program).Should().Be(found ? 0xA5 : 0);
    }

    /// <summary>
    ///  TOS 2.05 and 2.06 find the machine they are on, by their cookies, and reach a desktop, once a key ends their
    ///  wait of 80 seconds for a hard disk. They read a disk of either density as they start.
    /// </summary>
    /// <param name="tos">The ROM.</param>
    /// <param name="highDensity">Whether the disk is a high-density one.</param>
    [TestMethod]
    [DataRow("tos205", true)]
    [DataRow("tos206.bin", false)]
    [DataRow("tos206.bin", true)]
    public void TosReachesTheDesktop(string tos, bool highDensity)
    {
        const int screen = 0x1F_8000;
        StMachine machine = StRoms.LoadMachineOrSkip(tos, StMonitor.Color, model: StModel.MegaSte);
        byte[] image = highDensity ? new byte[80 * 2 * 18 * 512] : StBoard.FormattedImage();
        machine.Drives[0].Insert(StDiskFormat.Read(image), "Test", "ST");
        machine.RunTo(2 * StMachine.ClocksPerSecond);
        machine.Bus.Keyboard.Type((byte)' ');
        machine.RunTo(10 * StMachine.ClocksPerSecond);
        Cookie(machine, "_MCH").Should().Be(0x1_0010u);
        Cookie(machine, "_SWI").Should().Be(0xBFu);
        Cookie(machine, "_SND").Should().Be(3u);
        Cookie(machine, "_FPU").Should().Be(0u);
        machine.Bus.ControlUnit?.SystemMask.Should().Be(0x14);
        machine.Bus.ControlUnit?.SlotMask.Should().Be(0x60);
        machine.Bus.Accelerator?.IsFast.Should().BeFalse();
        machine.Bus.FloppyController.IsHighDensity.Should().Be(highDensity);
        Convert.ToHexStringLower(SHA256.HashData(machine.Bus.MemoryController.Ram.Slice(screen, 32_000)))
            .Should().Be("478a0dabeeb4eb005e33654ae4530a796a7c2d9a947ed35619fa17616f960c2d");
    }

    /// <summary>
    ///  TOS formats a high-density track, and reads all its sectors back.
    /// </summary>
    [TestMethod]
    public void TosFormatsAHighDensityTrack()
    {
        const uint code = 0x5_0000;
        const uint results = 0x5_FF00;
        const int sectors = 18;
        const int track = 3;
        StMachine machine = StRoms.LoadMachineOrSkip("tos206.bin", StMonitor.Color, model: StModel.MegaSte);
        FloppyDrive drive = machine.Drives[0];
        drive.Insert(StDiskFormat.Read(new byte[80 * 2 * sectors * StBoard.SectorSize]), "Test", "ST");
        machine.RunTo(3 * StMachine.ClocksPerSecond);
        machine.Bus.Keyboard.Type(' ');
        machine.RunTo(11 * StMachine.ClocksPerSecond);

        // Flopfmt of side 1 in drive A, filled with $E5E5, then Floprd, each with its result kept.
        ushort[] program =
        [
            0x3F3C, 0xE5E5, 0x2F3C, 0x8765, 0x4321, 0x3F3C, 1, 0x3F3C, 1, 0x3F3C, track, 0x3F3C, sectors, 0x3F3C, 0,
            0x42A7, 0x2F3C, 0x0006, 0x0000, 0x3F3C, 10, 0x4E4E, 0x4FEF, 26, 0x23C0, (ushort)(results >> 16), 0xFF00,
            0x3F3C, sectors, 0x3F3C, 1, 0x3F3C, track, 0x3F3C, 1, 0x3F3C, 0, 0x42A7, 0x2F3C, 0x0006, 0x8000,
            0x3F3C, 8, 0x4E4E, 0x4FEF, 20, 0x23C0, (ushort)(results >> 16), 0xFF04,
            0x60FE
        ];

        for (int i = 0; i < program.Length; i++) { Poke(machine, code + (uint)(i * 2), program[i]); }
        for (uint i = 0; i < 8; i++) { machine.Bus.TryPoke(results + i, 0x55).Should().BeTrue(); }
        while (!machine.Processor.IsInstructionBoundary || machine.Processor.Registers.StatusRegister >> 8 != 0x23)
        {
            machine.Step();
        }

        M68000Registers registers = machine.Processor.Registers;
        registers.ProgramCounter = code;
        machine.Processor.Registers = registers;
        machine.RunTo(14 * StMachine.ClocksPerSecond);
        (Long(machine, results), Long(machine, results + 4)).Should().Be((0u, 0u));
        IReadOnlyList<FloppySector>? formatted = drive.Disk?.Track(track, 1);
        formatted.Should().HaveCount(sectors);
        foreach (FloppySector sector in formatted ?? []) { sector.Data.ToArray().Should().OnlyContain(b => b == 0xE5); }
    }

    private static M68000BusAccess Data => new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);

    private static M68000BusAccess Vector => new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);

    private static BusResponse Acknowledge(StBus bus, int level) =>
        bus.Read(0xFF_FFF1 | ((uint)level << 1), Vector, out _);

    private static int Wait(StBus bus, uint address) => bus.Read(address, Data, out _).WaitClocks;

    // A cookie's value in the jar at $5A0.
    private static uint Cookie(StMachine machine, string name)
    {
        for (uint entry = Long(machine, 0x5A0); Long(machine, entry) != 0; entry += 8)
        {
            string found = new([.. Enumerable.Range(0, 4).Select(i => (char)machine.Peek(entry + (uint)i))]);
            if (found == name) { return Long(machine, entry + 4); }
        }

        throw new InvalidOperationException($"No cookie {name}.");
    }

    private static void Poke(StMachine machine, uint address, ushort value)
    {
        machine.Bus.TryPoke(address, (byte)(value >> 8)).Should().BeTrue();
        machine.Bus.TryPoke(address + 1, (byte)value).Should().BeTrue();
    }

    private static uint Long(StMachine machine, uint address) =>
        Enumerable.Range(0, 4).Aggregate(0u, (value, i) => (value << 8) | machine.Peek(address + (uint)i));

    // A machine whose ROM starts at $E00010 with a program.
    private static StMachine Create(byte[] program)
    {
        byte[] rom = new byte[StModel.SteRomSize];
        byte[] start = [0x00, 0x00, 0x80, 0x00, 0x00, 0xE0, 0x00, 0x10];
        start.CopyTo(rom, 0);
        program.CopyTo(rom, 0x10);
        return new(StModel.MegaSte, rom, new byte[StKeyboard.RomSize]);
    }
}
