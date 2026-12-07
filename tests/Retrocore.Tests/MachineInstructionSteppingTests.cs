// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  HALT wakeup through machine instruction stepping, using independent byte programs without external fixtures.
/// </summary>
[TestClass]
public class MachineInstructionSteppingTests
{
    /// <summary>
    ///  A reset press enters NMI once, even with maskable interrupts disabled.
    /// </summary>
    [TestMethod]
    public void ModelOneResetWakesHaltThroughInstructionStepping()
    {
        Trs80Machine machine = ModelOne();
        machine.StepInstruction().Cycles.Should().Be(4);
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.Waiting,
            Cycles = 0
        });

        machine.Reset();
        machine.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.InterruptEntered,
            Cycles = 11
        });

        machine.Processor.Registers.PC.Should().Be(Trs80Machine.ResetHandler);
        machine.Processor.Registers.SP.Should().Be(0x4FFE);
        machine.Bus.Peek(0x4FFE).Should().Be(1, "NMI returns after HALT");
        machine.Processor.Registers.Iff1.Should().BeFalse();

        machine.StepInstruction(); // RETN
        machine.Processor.Registers.PC.Should().Be(1);
        machine.StepInstruction(); // HALT
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting, "one press is one edge");
        machine.Reset();
        machine.StepInstruction().Cycles.Should().Be(11, "a second press raises another edge");
    }

    /// <summary>
    ///  A reset edge during refresh waits for the boundary before interrupt entry.
    /// </summary>
    /// <param name="elapsed">T-states already spent in the HALT refresh.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(3)]
    public void ModelOneResetLatchesDuringHaltRefresh(int elapsed)
    {
        Trs80Machine machine = ModelOne();
        machine.StepInstruction();
        machine.Run((ulong)elapsed);
        machine.Processor.IsInstructionBoundary.Should().BeFalse();
        machine.Reset();
        machine.StepInstruction().Cycles.Should().Be((ulong)(4 - elapsed), "finish the refresh before taking NMI");
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Processor.Registers.PC.Should().Be(1);
        machine.StepInstruction(1).Stop.Should().Be(StepStop.BudgetExhausted);
        machine.Processor.IsTakingInterrupt.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(10);
        machine.Processor.Registers.PC.Should().Be(Trs80Machine.ResetHandler);
    }

    /// <summary>
    ///  An NMI sampled during a stretched refresh stays pending after the button releases.
    /// </summary>
    [TestMethod]
    public void ModelOneLatchedResetSurvivesThePinBeingReleased()
    {
        Trs80Machine machine = ModelOne();
        machine.StepInstruction();
        machine.Processor.Signals = Z80Signals.Wait;
        machine.Run(2);
        machine.Reset();
        machine.Run(5);
        machine.Processor.IsHeld.Should().BeTrue();
        (machine.Processor.Signals & Z80Signals.NonMaskableInterrupt).Should().Be(Z80Signals.None);
        machine.Processor.Signals = Z80Signals.None;
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(11, "the sampled edge remains pending after the pulse");
        machine.Processor.Registers.PC.Should().Be(Trs80Machine.ResetHandler);
    }

    /// <summary>
    ///  Only an enabled clock interrupt ends HALT; NMI is independent of its mask.
    /// </summary>
    /// <param name="enabled">Whether maskable interrupts are enabled.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ModelOneHaltRespectsTheClockInterruptMask(bool enabled)
    {
        Trs80Machine machine = ModelOne();
        machine.Processor.Registers = machine.Processor.Registers with { Iff1 = enabled, InterruptMode = 1 };
        machine.StepInstruction();
        machine.Run(Trs80Timing.CyclesPerTick - 4);
        machine.Bus.InterruptRequested.Should().BeTrue();
        machine.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = enabled ? StepStop.InterruptEntered : StepStop.Waiting,
            Cycles = enabled ? 13UL : 0UL
        });

        machine.Processor.IsWaiting.Should().Be(!enabled);
        machine.Processor.Registers.PC.Should().Be(enabled ? (ushort)0x38 : (ushort)1);
        if (!enabled)
        {
            machine.Reset();
            machine.StepInstruction().Cycles.Should().Be(11, "NMI still wakes with INT masked");
            machine.Processor.Registers.PC.Should().Be(Trs80Machine.ResetHandler);
        }
    }

    /// <summary>
    ///  WAIT still stretches NMI entry and consumes the requested budget.
    /// </summary>
    [TestMethod]
    public void ModelOneResetDoesNotBypassWait()
    {
        Trs80Machine machine = ModelOne();
        machine.StepInstruction();
        machine.Processor.Signals = Z80Signals.Wait;
        machine.Reset();
        machine.StepInstruction(8).Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.BudgetExhausted,
            Cycles = 8
        });

        machine.Processor.IsHeld.Should().BeTrue();
        machine.Processor.IsInstructionBoundary.Should().BeFalse();
        machine.Processor.Signals = Z80Signals.None;
        machine.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        machine.Processor.Registers.PC.Should().Be(Trs80Machine.ResetHandler);
    }

    /// <summary>
    ///  Kaypro's gated disk NMI and direct reset do not lose a HALT wakeup.
    /// </summary>
    [TestMethod]
    public void KayproDiskNmiAndResetAlreadyWakeHalt()
    {
        KayproMachine machine = Kaypro();
        machine.StepInstruction();
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        machine.Bus.Disks.Write(0, 0xD8); // Force interrupt immediately, without a disk.
        machine.NmiRequested.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(11);
        machine.Processor.Registers.PC.Should().Be(0x66);
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0 };
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Reset();
        machine.Processor.IsWaiting.Should().BeFalse();
        machine.StepInstruction().Cycles.Should().Be(4);
        machine.Processor.Registers.PC.Should().Be(1);
    }

    /// <summary>
    ///  A disk NMI latched during a stretched HALT refresh survives acknowledgement of the disk request.
    /// </summary>
    [TestMethod]
    public void KayproLatchedDiskNmiSurvivesAcknowledgement()
    {
        KayproMachine machine = Kaypro();
        machine.StepInstruction();
        machine.Processor.Signals = Z80Signals.Wait;
        machine.Run(2);
        machine.Bus.Disks.Write(0, 0xD8);
        machine.Run(1);
        machine.Bus.Disks.Read(0);
        machine.Bus.DiskRequest.Should().BeFalse();
        machine.Processor.Signals = Z80Signals.None;
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(11);
        machine.Processor.Registers.PC.Should().Be(0x66);
    }

    /// <summary>
    ///  The Kaypro's general PIO, whose inputs are pulled up, does not interrupt when its bit control mode watches an
    ///  input that is already active: a PIO interrupts only when its condition becomes true. HALT keeps waiting.
    /// </summary>
    [TestMethod]
    public void KayproPioWithSteadyInputsDoesNotInterrupt()
    {
        KayproMachine machine = Kaypro();
        machine.StepInstruction();
        machine.Bus.Out(0x09, 0x20); // Vector
        machine.Bus.Out(0x09, 0xCF); // Bit control
        machine.Bus.Out(0x09, 0xFF); // All inputs
        machine.Bus.Out(0x09, 0xB7); // Enabled, active high, mask follows
        machine.Bus.Out(0x09, 0xFE); // Watch bit 0
        machine.Processor.Registers = machine.Processor.Registers with { Iff1 = true, InterruptMode = 1 };
        machine.Bus.Tick();
        machine.InterruptRequested.Should().BeFalse("the watched input was already high");
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Bus.GeneralPio.InService.Should().BeFalse();
    }

    /// <summary>
    ///  Altair's serial interrupt and direct reset wake HALT.
    /// </summary>
    [TestMethod]
    public void AltairReceiveInterruptAndResetWakeHalt()
    {
        AltairMachine machine = new(new());
        machine.Bus.Write(0, 0x76);
        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x8000 };
        machine.Bus.Out(0x10, 3);
        machine.Bus.Out(0x10, 0x95);
        machine.StepInstruction();
        machine.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        machine.Terminal.Type((byte)'K');
        for (int cycle = 0; cycle < 3000; cycle++) { machine.Bus.Tick(); }
        machine.Bus.Interrupt.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(0, "INT is masked");
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Processor.Registers = machine.Processor.Registers with { InterruptEnable = true };
        machine.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.InterruptEntered,
            Cycles = 11
        });

        machine.Processor.IsWaiting.Should().BeFalse();
        machine.Processor.Registers.PC.Should().Be(0x38);
        machine.Bus.Peek(0x7FFE).Should().Be(1, "the interrupt returns after HLT");
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0 };
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Reset();
        machine.Processor.IsWaiting.Should().BeFalse();
        machine.StepInstruction().Cycles.Should().Be(7);
        machine.Processor.Registers.PC.Should().Be(1);
        machine.Bus.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  A masked Model III clock interrupt leaves HALT waiting; enabling IFF1 takes it.
    /// </summary>
    [TestMethod]
    public void ModelThreeHaltRespectsTheClockInterruptMask()
    {
        Trs80Model3Machine machine = ModelThree();
        machine.StepInstruction();
        machine.Bus.Out(0xE0, 0x04); // Clock interrupt enabled
        while (!machine.Bus.InterruptRequested) { machine.Run(1); }
        while (!machine.Processor.IsInstructionBoundary) { machine.Run(1); }
        machine.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.Waiting,
            Cycles = 0
        });

        machine.Processor.Registers = machine.Processor.Registers with { Iff1 = true, InterruptMode = 1 };
        machine.StepInstruction().Cycles.Should().Be(13);
        machine.Processor.Registers.PC.Should().Be(0x38);
        machine.Processor.Registers = machine.Processor.Registers with { PC = 0 };
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Reset();
        machine.StepInstruction().Cycles.Should().Be(11, "the reset NMI wakes HALT");
        machine.Processor.Registers.PC.Should().Be(0x66);
    }

    /// <summary>
    ///  At 4 MHz, a Model 4 halted wakeup still ticks the 2 MHz devices on every other T-state.
    /// </summary>
    [TestMethod]
    public void ModelFourFastHaltWakeupKeepsDeviceTime()
    {
        byte[] rom = new byte[Trs80Model3Roms.SystemSize];
        rom[0] = 0x76;
        rom[0x38] = 0x76;
        Trs80Model3Machine machine = new(
            new() { Variant = Trs80Model3Variant.Model4, RamKilobytes = 64 },
            new(rom, new byte[Trs80Model3Roms.CharacterGeneratorSize]));

        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x5000, Iff1 = true, InterruptMode = 1 };
        machine.Bus.Out(0xEC, 0x40); // 4 MHz
        machine.Bus.Out(0xE0, 0x04); // Clock interrupt enabled
        machine.Bus.Fast.Should().BeTrue();
        machine.StepInstruction();
        while (!machine.Bus.InterruptRequested) { machine.Run(1); }
        while (!machine.Processor.IsInstructionBoundary) { machine.Run(1); }
        machine.StepInstruction().Cycles.Should().Be(13);
        machine.Processor.Registers.PC.Should().Be(0x38);
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Reset();
        machine.StepInstruction().Cycles.Should().Be(11);
        machine.Processor.Registers.PC.Should().Be(0x66);

        // The video counts 2 MHz device ticks; its CyclesPerFrame is in CPU cycles, doubled at 4 MHz.
        ulong deviceCycles = machine.Bus.Video.Frames * (ulong)Trs80Model3Timing.CyclesPerFrame
            + (ulong)machine.Bus.Video.CycleInFrame;

        deviceCycles.Should().Be(machine.Processor.CycleCount / 2);
    }

    /// <summary>
    ///  A masked Model II daisy-chain interrupt leaves HALT waiting.
    /// </summary>
    [TestMethod]
    public void ModelTwoHaltRespectsThePioInterruptMask()
    {
        Trs80Model2Machine machine = ModelTwo();
        machine.StepInstruction();
        machine.Bus.Out(0xE2, 0x20); // Port A's vector
        machine.Bus.Out(0xE2, 0xCF); // Bit control
        machine.Bus.Out(0xE2, 0xFF); // All inputs
        machine.Bus.Out(0xE2, 0xB7); // Enabled, active high, mask follows
        machine.Bus.Out(0xE4, 0xD8); // Force interrupt now: INTRQ is high
        machine.Bus.Out(0xE2, 0xFE); // Watch bit 0, the FD1791's INTRQ
        machine.Bus.Tick();
        machine.InterruptRequested.Should().BeFalse("INTRQ was already high when the mask was written");
        machine.Bus.In(0xE4);
        machine.Bus.Tick();
        machine.Bus.Out(0xE4, 0xD8); // INTRQ rises
        machine.Bus.Tick();
        machine.InterruptRequested.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(0, "IFF1 is clear");
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.Processor.Registers = machine.Processor.Registers with { Iff1 = true, InterruptMode = 1 };
        machine.StepInstruction().Cycles.Should().Be(15, "the boot ROM's wait states stretch the pushes, not the acknowledge");
        machine.Processor.Registers.PC.Should().Be(0x38);
        machine.Bus.Pio.InService.Should().BeTrue();
    }

    /// <summary>
    ///  A Model II clock NMI latched during a stretched HALT refresh survives its acknowledgement.
    /// </summary>
    [TestMethod]
    public void ModelTwoLatchedClockNmiSurvivesAcknowledgement()
    {
        Trs80Model2Machine machine = ModelTwo();
        machine.StepInstruction();
        machine.Processor.Signals = Z80Signals.Wait;
        machine.Run(2);
        machine.Bus.Out(0xFF, 0x20); // Clock enabled
        while (!machine.Bus.NmiRequested) { machine.Run(1); }
        machine.Run(1);
        machine.Bus.In(0xFE);
        machine.Bus.NmiRequested.Should().BeFalse();
        machine.Processor.IsInstructionBoundary.Should().BeFalse();
        machine.Processor.Signals = Z80Signals.None;
        machine.StepInstruction();
        machine.Processor.IsWaiting.Should().BeTrue();
        machine.StepInstruction().Cycles.Should().Be(14, "the board's wait states stretch the fetch and the pushes");
        machine.Processor.Registers.PC.Should().Be(0x66);
    }

    private static Trs80Model3Machine ModelThree()
    {
        byte[] rom = new byte[Trs80Model3Roms.SystemSize];
        rom[0] = 0x76;
        Trs80Model3Machine machine = new(new(), new(rom, new byte[Trs80Model3Roms.CharacterGeneratorSize]));
        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x5000 };
        return machine;
    }

    private static Trs80Model2Machine ModelTwo()
    {
        byte[] rom = new byte[Trs80Model2Roms.BootSize];
        rom[0] = 0x76;
        Trs80Model2Machine machine = new(new(), new(rom, new byte[Trs80Model2Roms.CharacterGeneratorSize]));
        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x4000 };
        return machine;
    }

    private static Trs80Machine ModelOne()
    {
        byte[] rom = new byte[0x3000];
        rom[0] = 0x76;
        rom[1] = 0x76;
        rom[0x66] = 0xED;
        rom[0x67] = 0x45; // RETN
        Trs80Machine machine = new(new(), new(rom, new byte[Trs80Roms.CharacterGeneratorSize]));
        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x5000 };
        return machine;
    }

    private static KayproMachine Kaypro()
    {
        byte[] rom = new byte[KayproRoms.MonitorSize];
        rom[0] = 0x76;
        KayproMachine machine = new(new(rom, new byte[KayproRoms.CharacterGeneratorSize]));
        machine.Processor.Registers = machine.Processor.Registers with { SP = 0x8000 };
        return machine;
    }
}
