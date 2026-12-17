// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  RESB conditions the processor independently of RDY, then reads the reset vector without writing the stack.
    /// </summary>
    [TestMethod]
    public void ResetConditionsStateAndReadsTheEmulationStackBeforeTheVector()
    {
        TestBus bus = new(
        [
            (0x8765, 0xDB), (0x0101, 0x11), (0x0100, 0x22), (0x01FF, 0x33), (0xFFFC, 0x67), (0xFFFD, 0x45)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Ready = false,
            Registers = new(0xABCD, 0x789A, 0xBCDE, 0x3401, 0x5555, 0x56, 0x12, 0x8765, 0xC9, Emulation: false),
            ResetAsserted = true
        };

        for (int i = 0; i < 3; i++)
        {
            cpu.StepCycle();
            cpu.LastCycle.Operation.Should().Be(BusOperation.None);
            cpu.LastCycle.IsStalled.Should().BeFalse();
            cpu.LastCycle.IsW65C816RwbLow.Should().BeFalse();
            cpu.IsInstructionBoundary.Should().BeFalse();
        }

        bus.Transfers.Should().Be(0);
        cpu.Registers.Should().Be(new W65C816Registers(0xABCD, 0x9A, 0xDE, 0x0101, 0, 0, 0, 0x8765, 0xF5, Emulation: true));

        cpu.ResetAsserted = false;
        cpu.StepCycle();
        cpu.LastCycle.IsStalled.Should().BeTrue();
        bus.Transfers.Should().Be(0);

        cpu.Ready = true;
        uint[] addresses = [0x8765, 0x8765, 0x0101, 0x0100, 0x01FF, 0xFFFC, 0xFFFD];
        for (int i = 0; i < addresses.Length; i++)
        {
            cpu.StepCycle();
            cpu.FetchedOpcode.Should().BeFalse();
            cpu.LastCycle.Address.Should().Be(addresses[i]);
            cpu.LastCycle.IsW65C816RwbLow.Should().BeFalse();
            cpu.LastCycle.W65C816Access.Should().Be(i switch
            {
                0 => W65C816BusAccess.OpcodeFetch,
                1 => W65C816BusAccess.None,
                >= 5 => W65C816BusAccess.Data | W65C816BusAccess.VectorPull,
                _ => W65C816BusAccess.Data
            });

            cpu.IsInstructionBoundary.Should().Be(i == addresses.Length - 1);
        }

        bus.Transfers.Should().Be(6);
        bus.ValueAt(0x0101).Should().Be(0x11);
        bus.ValueAt(0x0100).Should().Be(0x22);
        bus.ValueAt(0x01FF).Should().Be(0x33);
        cpu.Registers.ProgramCounter.Should().Be(0x4567);
        cpu.Registers.StackPointer.Should().Be(0x01FE);
    }

    /// <summary>
    ///  An IRQ asserted mid-instruction saves that instruction's successor and uses the correct frame and vector for E.
    /// </summary>
    /// <param name="emulation">Whether the frame omits the bank and clears the stacked break bit.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void IrqIsTakenBetweenInstructionsAndReturnsThroughTheMatchingFrame(bool emulation)
    {
        uint vector = emulation ? 0xFFFEu : 0xFFEEu;
        TestBus bus = new([(0x128000, 0xEA), (0x128001, 0xDB), (vector, 0x34), (vector + 1, 0x12), (0x1234, 0x40)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, emulation ? (ushort)0x0100 : (ushort)0, 0, 0x56, 0x12, 0x8000, 0x89, emulation)
        };

        cpu.StepCycle();
        cpu.IrqAsserted = true;
        Clock(cpu, 1);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);

        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(0x128001u);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.OpcodeFetch);
        cpu.FetchedOpcode.Should().BeFalse();
        cpu.Registers.ProgramCounter.Should().Be(0x8001);
        Clock(cpu, emulation ? 6 : 7);
        cpu.LastCycle.Address.Should().Be(vector + 1);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Data | W65C816BusAccess.VectorPull);
        cpu.Registers.ProgramCounter.Should().Be(0x1234);
        cpu.Registers.ProgramBank.Should().Be(0);
        cpu.Registers.Status.Should().Be(emulation ? (byte)0xB5 : (byte)0x85);
        cpu.Registers.DataBank.Should().Be(0x56);

        if (emulation)
        {
            bus.ValueAt(0x0100).Should().Be(0x80);
            bus.ValueAt(0x01FF).Should().Be(1);
            bus.ValueAt(0x01FE).Should().Be(0xA9);
        }
        else
        {
            bus.ValueAt(0).Should().Be(0x12);
            bus.ValueAt(0xFFFF).Should().Be(0x80);
            bus.ValueAt(0xFFFE).Should().Be(1);
            bus.ValueAt(0xFFFD).Should().Be(0x89);
        }

        cpu.IrqAsserted = false;
        Clock(cpu, emulation ? 6 : 7);
        cpu.Registers.Should().Be(new W65C816Registers(
            0, 0, 0, emulation ? (ushort)0x0100 : (ushort)0, 0, 0x56, emulation ? (byte)0 : (byte)0x12,
            0x8001, emulation ? (byte)0xB9 : (byte)0x89, emulation));
    }

    /// <summary>
    ///  An NMI edge survives a held CPU clock and wins over an eligible IRQ; holding NMIB low does not relatch it.
    /// </summary>
    /// <param name="keepAsserted">Whether to leave NMIB low past the edge rather than releasing it while held.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void NmiLatchesDuringRdyAndHasPriorityOverIrq(bool keepAsserted)
    {
        TestBus bus = new([(0, 0xEA), (1, 0xEA), (0xFFFA, 0x34), (0xFFFB, 0x12), (0x1234, 0x40)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0, 0, 0x30, Emulation: true)
        };

        cpu.StepCycle();
        cpu.Ready = false;
        cpu.NmiAsserted = cpu.IrqAsserted = true;
        cpu.StepCycle();
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.NmiAsserted = keepAsserted;
        cpu.StepCycle();
        bus.Transfers.Should().Be(1);

        cpu.Ready = true;
        Clock(cpu, 1);
        Clock(cpu, 7);
        cpu.LastCycle.Address.Should().Be(0xFFFBu);
        cpu.Registers.ProgramCounter.Should().Be(0x1234);
        cpu.IrqAsserted = false;
        Clock(cpu, 6);
        Clock(cpu, 2);
        cpu.Registers.ProgramCounter.Should().Be(2);
        cpu.Registers.StackPointer.Should().Be(0x01FF);
    }

    /// <summary>
    ///  Clearing IRQ before the boundary cancels it; it does not latch like NMI.
    /// </summary>
    [TestMethod]
    public void IrqNotPresentAtTheBoundaryDoesNotVector()
    {
        TestBus bus = new([(0, 0xA9), (1, 0x34), (2, 0x12), (3, 0xEA)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0, 0, 0, Emulation: false)
        };

        cpu.StepCycle();
        cpu.IrqAsserted = true;
        cpu.StepCycle();
        cpu.IrqAsserted = false;
        Clock(cpu, 1);
        Clock(cpu, 2);
        cpu.Registers.Accumulator.Should().Be(0x1234);
        cpu.Registers.ProgramCounter.Should().Be(4);
        bus.Transfers.Should().Be(4);
    }

    /// <summary>
    ///  WAI drives RDY low until even a masked IRQ arrives; external RDY can still hold the resumed clock.
    /// </summary>
    [TestMethod]
    public void MaskedIrqReleasesWaiWithoutTakingAnInterrupt()
    {
        TestBus bus = new([(0, 0xCB), (1, 0xEA)]);
        W65C816Processor<TestBus> cpu = new(bus);

        Clock(cpu, 2);
        cpu.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        cpu.PullsReadyLow.Should().BeTrue();
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.Registers.ProgramCounter.Should().Be(1);
        bus.Transfers.Should().Be(1);

        cpu.IrqAsserted = true;
        CheckWaitClock(cpu);
        CheckWaitClock(cpu);
        cpu.Ready = false;
        cpu.StepCycle();
        cpu.PullsReadyLow.Should().BeFalse();
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.Ready = true;
        Clock(cpu, 1);
        cpu.Status.Should().Be(ProcessorExecutionStatus.Running);
        bus.Transfers.Should().Be(1);
        Clock(cpu, 2);
        cpu.Registers.ProgramCounter.Should().Be(2);
        bus.Transfers.Should().Be(2);
    }

    /// <summary>
    ///  NMI wakes WAI after two held clocks and one internal completion clock, before the first qualified read.
    /// </summary>
    [TestMethod]
    public void NmiWakeLeavesTwoWaitClocksBeforeTheInternalCompletion()
    {
        TestBus bus = new([(0, 0xCB), (1, 0xEA), (0xFFFA, 0x34), (0xFFFB, 0x12)]);
        W65C816Processor<TestBus> cpu = new(bus);

        Clock(cpu, 2);
        cpu.NmiAsserted = true;
        CheckWaitClock(cpu);
        cpu.NmiAsserted = false;
        CheckWaitClock(cpu);
        Clock(cpu, 1);
        cpu.PullsReadyLow.Should().BeFalse();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastCycle.IsStalled.Should().BeFalse();
        bus.Transfers.Should().Be(1);

        cpu.StepCycle();
        cpu.FetchedOpcode.Should().BeFalse();
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.OpcodeFetch);
        cpu.LastCycle.Address.Should().Be(1u);
        bus.Transfers.Should().Be(2);
        Clock(cpu, 6);
        cpu.Registers.ProgramCounter.Should().Be(0x1234);
    }

    /// <summary>
    ///  An unmasked IRQ accepted by WAI still vectors if the input is released before the first interrupt clock.
    /// </summary>
    /// <param name="alreadyAsserted">Whether WAI sees the request on its second clock instead of after waiting.</param>
    /// <param name="nmiOnEntry">Whether a new NMI edge takes priority when the wake sequence finishes.</param>
    [TestMethod]
    [DataRow(true, false)]
    [DataRow(false, false)]
    [DataRow(false, true)]
    public void WaiRetainsAnAcceptedUnmaskedIrqUntilEntry(bool alreadyAsserted, bool nmiOnEntry)
    {
        TestBus bus = new(
        [
            (0x8000, 0xCB), (0x8001, 0xEA), (0xFFFE, 0x34), (0xFFFF, 0x12),
            (0xFFFA, 0x78), (0xFFFB, 0x56), (0x5678, 0x40)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0, 0x8000, 0x30, Emulation: true)
        };

        cpu.StepCycle();
        cpu.IrqAsserted = alreadyAsserted;
        cpu.StepCycle();
        cpu.PullsReadyLow.Should().BeTrue();
        if (!alreadyAsserted)
        {
            cpu.IrqAsserted = true;
            CheckWaitClock(cpu);
        }

        cpu.IrqAsserted = false;
        CheckWaitClock(cpu);
        Clock(cpu, 1);
        cpu.IrqAsserted = false;
        cpu.NmiAsserted = nmiOnEntry;
        bus.Transfers.Should().Be(1);

        Clock(cpu, 7);
        cpu.LastCycle.Address.Should().Be(nmiOnEntry ? 0xFFFBu : 0xFFFFu);
        cpu.Registers.ProgramCounter.Should().Be(nmiOnEntry ? (ushort)0x5678 : (ushort)0x1234);
        bus.ValueAt(0x01FF).Should().Be(0x80);
        bus.ValueAt(0x01FE).Should().Be(1);
        bus.ValueAt(0x01FD).Should().Be(0x20);

        if (nmiOnEntry)
        {
            cpu.NmiAsserted = false;
            Clock(cpu, 6);
            Clock(cpu, 2);
            cpu.Registers.ProgramCounter.Should().Be(0x8002);
        }
    }

    private static void CheckWaitClock(W65C816Processor<TestBus> cpu)
    {
        cpu.StepCycle();
        cpu.PullsReadyLow.Should().BeTrue();
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
    }

    /// <summary>
    ///  COP consumes its signature, stacks a software frame and takes its own vector in either mode.
    /// </summary>
    /// <param name="emulation">The CPU's E bit.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void CopTakesItsOwnVectorAndStacksTheAddressAfterTheSignature(bool emulation)
    {
        uint vector = emulation ? 0xFFF4u : 0xFFE4u;
        TestBus bus = new([(0x12FFFF, 0x02), (0x120000, 0x7F), (vector, 0x34), (vector + 1, 0x12)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0x12, 0xFFFF, 0x08, emulation)
        };

        cpu.StepCycle();
        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(0x120000u);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Program);
        for (int i = 0; i < (emulation ? 4 : 5); i++)
        {
            cpu.StepCycle();
            cpu.IsInstructionBoundary.Should().BeFalse();
        }

        cpu.LastCycle.Address.Should().Be(vector);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Data | W65C816BusAccess.VectorPull);
        Clock(cpu, 1);
        cpu.LastCycle.Address.Should().Be(vector + 1);
        cpu.Registers.ProgramCounter.Should().Be(0x1234);
        cpu.Registers.ProgramBank.Should().Be(0);
        uint frame = emulation ? 0x01FFu : 0x01FEu;
        if (!emulation) { bus.ValueAt(0x01FF).Should().Be(0x12); }
        bus.ValueAt(frame).Should().Be(0);
        bus.ValueAt(frame - 1).Should().Be(1);
        bus.ValueAt(frame - 2).Should().Be(emulation ? (byte)0x38 : (byte)0x08);
    }

    /// <summary>
    ///  Reset clears either halt. Unlike WAI, STP neither drives RDY nor resumes for either interrupt input.
    /// </summary>
    /// <param name="opcode">WAI or STP.</param>
    /// <param name="clocks">Clock count to enter the hold.</param>
    /// <param name="status">The state after entering the hold.</param>
    [TestMethod]
    [DataRow(0xCB, 2, ProcessorExecutionStatus.Waiting)]
    [DataRow(0xDB, 3, ProcessorExecutionStatus.Stopped)]
    public void ResetReleasesEitherHalt(int opcode, int clocks, ProcessorExecutionStatus status)
    {
        TestBus bus = new(
        [
            (0, (byte)opcode), (1, 0xEA), (0x01FF, 0x11), (0x01FE, 0x22), (0x01FD, 0x33),
            (0xFFFC, 0x34), (0xFFFD, 0x12), (0x1234, 0xCB)
        ]);

        W65C816Processor<TestBus> cpu = new(bus);
        Clock(cpu, clocks);
        cpu.Status.Should().Be(status);
        cpu.PullsReadyLow.Should().Be(status == ProcessorExecutionStatus.Waiting);
        if (status == ProcessorExecutionStatus.Stopped)
        {
            cpu.IrqAsserted = cpu.NmiAsserted = true;
            cpu.StepCycle();
            cpu.StepCycle();
            cpu.Status.Should().Be(ProcessorExecutionStatus.Stopped);
            bus.Transfers.Should().Be(1);
        }
        else
        {
            cpu.NmiAsserted = true;
            CheckWaitClock(cpu);
        }

        cpu.ResetAsserted = true;
        cpu.StepCycle();
        cpu.StepCycle();
        cpu.ResetAsserted = false;
        Clock(cpu, 7);
        cpu.Status.Should().Be(ProcessorExecutionStatus.Running);
        cpu.PullsReadyLow.Should().BeFalse();
        cpu.Registers.ProgramCounter.Should().Be(0x1234);
        cpu.IrqAsserted = false;
        Clock(cpu, 2);
        CheckWaitClock(cpu);
        CheckWaitClock(cpu);
        CheckWaitClock(cpu);
    }

    /// <summary>
    ///  A delayed block write completes once before NMI, and RTI resumes at the move with the remaining byte count.
    /// </summary>
    [TestMethod]
    public void BlockMoveInterruptStacksTheRestartAddressAfterTheHeldByte()
    {
        TestBus bus = new(
        [
            (0x128000, 0x54), (0x128001, 0x56), (0x128002, 0x34), (0x3400FE, 0x19), (0x3400FF, 0xA2),
            (0xFFEA, 0x34), (0xFFEB, 0x12), (0x1234, 0x40)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(1, 0xFE, 0xFF, 0x01FF, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        for (int i = 0; i < 4; i++) { cpu.StepCycle(); }
        bus.NextWait = 2;
        cpu.StepCycle();
        cpu.Ready = false;
        cpu.NmiAsserted = true;
        cpu.StepCycle();
        cpu.NmiAsserted = false;
        cpu.StepCycle();
        cpu.LastCycle.IsStalled.Should().BeTrue();
        bus.Transfers.Should().Be(5);
        cpu.Registers.Accumulator.Should().Be(1);

        cpu.Ready = true;
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.Write);
        cpu.StepCycle();
        cpu.StepCycle();
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.Registers.Accumulator.Should().Be(0);
        bus.Transfers.Should().Be(5);

        Clock(cpu, 8);
        bus.ValueAt(0x01FF).Should().Be(0x12);
        bus.ValueAt(0x01FE).Should().Be(0x80);
        bus.ValueAt(0x01FD).Should().Be(0);
        Clock(cpu, 7);
        cpu.Registers.ProgramCounter.Should().Be(0x8000);
        Clock(cpu, 7);
        cpu.Registers.Should().Be(new W65C816Registers(0xFFFF, 0x100, 0x101, 0x01FF, 0, 0x56, 0x12, 0x8003, 0x04, Emulation: false));
        bus.ValueAt(0x5600FF).Should().Be(0x19);
        bus.ValueAt(0x560100).Should().Be(0xA2);
        bus.Transfers.Should().Be(22);
    }
}
