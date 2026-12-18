// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Verifies observed caller frames survive nested calls, stack data, interrupts, and wrapping.
/// </summary>
[TestClass]
public class DebugCallStackTests
{
    /// <summary>
    ///  Verifies nested caller snapshots are pushed on JSR and removed on RTS, not on data pushes.
    /// </summary>
    [TestMethod]
    public void NestedCallsRetainCallerRegistersAndUnwindOnReturn()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20,0x00,0x21,0xEA]);
        Load(machine, address: 0x2100, [0x48,0x20,0x00,0x22,0x68,0x60]);
        Load(machine, address: 0x2200, [0xE8,0x60]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x2100, (ushort)0x2000);

        Advance(machine, stack);
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x2200, (ushort)0x2101, (ushort)0x2000);

        Advance(machine, stack);
        DebugFrame[] frames = stack.Frames(M6502Frames.Of(machine.Processor.Registers));
        DebugRegisters registers = new(M6502Isa.Description);
        registers.Value(frames[0], "X").Should().Be(1);
        registers.Value(frames[1], "X").Should().Be(0);
        stack.ReturnTarget().Should().Be(((uint)0x2104, 0xFA));
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().HaveCount(2);
        Advance(machine, stack);
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().ContainSingle();
        machine.Processor.Registers.ProgramCounter.Should().Be(0x2003);
    }

    /// <summary>
    ///  Recursion keeps each call, the same call site again and again, until it wraps the stack page: that overflows the
    ///  stack, which forgets the calls on it, and the calls made after are tracked from there.
    /// </summary>
    [TestMethod]
    public void RecursionThatWrapsTheStackForgetsItsCalls()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20, 0x00, 0x20]);
        DebugCallStack stack = new(machine.Bus);

        // From S = $FD, 126 calls bring S to $01; the 127th wraps it to $FF.
        for (int i = 0; i < 126; i++) { Advance(machine, stack); }
        DebugFrame[] frames = stack.Frames(M6502Frames.Of(machine.Processor.Registers));
        frames.Should().HaveCount(127);
        frames.Should().OnlyContain(frame => frame.ProgramCounter == 0x2000);

        for (int i = 0; i < 4; i++) { Advance(machine, stack); }
        stack.Depth().Should().Be(4, "the wrap forgot the calls before it");
        stack.Reset();
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().ContainSingle();
    }

    /// <summary>
    ///  Verifies IRQ frames coexist with interrupted subroutines and calls made inside the handler.
    /// </summary>
    [TestMethod]
    public void InterruptAndHandlerCallsUnwindIndependently()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20,0x00,0x21]);
        Load(machine, address: 0x2100, [0xEA,0xEA,0x60]);
        Load(machine, address: 0x3000, [0x20,0x00,0x31,0x40]);
        Load(machine, address: 0x3100, [0xE8,0x60]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        machine.Processor.Signals = ProcessorSignals.InterruptRequest;
        Advance(machine, stack);
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x3100, (ushort)0x3000, (ushort)0x2101, (ushort)0x2000);

        Advance(machine, stack);
        Advance(machine, stack);
        machine.Processor.Signals = ProcessorSignals.None;
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x2101, (ushort)0x2000);
    }

    /// <summary>
    ///  A handler that pulls the stacked P and pushes it back, as the BBC Micro's MOS does to test for BRK, keeps the
    ///  interrupt's frame: S rose past P, not past the return address. RTI ends it.
    /// </summary>
    [TestMethod]
    public void PullingTheStackedStatusKeepsTheInterrupt()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0xEA, 0xEA]);
        Load(machine, address: 0x3000, [0x68, 0x48, 0x40]);
        DebugCallStack stack = new(machine.Bus);
        machine.Processor.Signals = ProcessorSignals.InterruptRequest;
        Advance(machine, stack);
        machine.Processor.Signals = ProcessorSignals.None;
        machine.Processor.Registers.ProgramCounter.Should().Be(0x3001, "the response, then the handler's PLA");
        machine.Processor.Registers.StackPointer.Should().Be(0xFB);
        stack.Depth().Should().Be(1, "the PLA pulled P, not the return address");
        stack.InInterrupt().Should().BeTrue();

        Advance(machine, stack);
        stack.Depth().Should().Be(1);
        stack.InInterrupt().Should().BeTrue();

        Advance(machine, stack);
        machine.Processor.Registers.ProgramCounter.Should().Be(0x2000);
        stack.Depth().Should().Be(0);
        stack.InInterrupt().Should().BeFalse();
    }

    /// <summary>
    ///  A routine that pulls its return address to discard it ends its call at the pull of the address's last byte,
    ///  not its first.
    /// </summary>
    [TestMethod]
    public void PullingAReturnAddressEndsTheCallAtItsLastByte()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21]);
        Load(machine, address: 0x2100, [0x68, 0x68]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        stack.Depth().Should().Be(1);

        Advance(machine, stack);
        stack.Depth().Should().Be(1, "the high byte of the return address is still on the stack");
        Advance(machine, stack);
        stack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A push that brings S back to a suspended call, writing over its return address's last byte to be pulled, means
    ///  its stack was reused: the call is lost, not made active again.
    /// </summary>
    [TestMethod]
    public void PushingOverASuspendedCallLosesIt()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21]);
        Load(machine, address: 0x2100, [0xA2, 0xFD, 0x9A, 0xA9, 0x00, 0x48]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        Advance(machine, stack);
        Advance(machine, stack);
        stack.Depth().Should().Be(1);
        stack.IsSuspended(1).Should().BeTrue("TXS moved S past the return address");

        Advance(machine, stack);
        Advance(machine, stack);
        machine.Processor.Registers.StackPointer.Should().Be(0xFC);
        stack.Depth().Should().Be(0, "the PHA wrote over the return address's high byte");
    }

    /// <summary>
    ///  A call still on the stack keeps its caller when its return bytes are rewritten, as a routine that changes where
    ///  it returns does; once S moves away from it, by TXS, rewritten bytes mean its stack was reused, and it is lost.
    /// </summary>
    [TestMethod]
    public void RewrittenReturnKeepsAnActiveCallerAndLosesASuspendedOne()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21]);
        Load(machine, address: 0x2100, [0xA2, 0xFF, 0x9A]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        machine.Bus.SetRam(auxiliary: false, address: 0x1FC, value: 0);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().HaveCount(2);

        // LDX #$FF; TXS moves S above the call, which is suspended, and its rewritten bytes now lose it.
        Advance(machine, stack);
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().ContainSingle();
    }

    /// <summary>
    ///  Verifies RDY stalls do not push duplicate caller frames.
    /// </summary>
    [TestMethod]
    public void StalledJsrRetainsExactlyOneCaller()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20,0x00,0x21]);
        DebugCallStack stack = new(machine.Bus);
        Cycle(machine, stack);
        machine.Processor.Signals = ProcessorSignals.ReadyStall;
        for (int i = 0; i < 4; i++) { Cycle(machine, stack); }
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().ContainSingle();
        machine.Processor.Signals = ProcessorSignals.None;
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().HaveCount(2);
    }

    /// <summary>
    ///  Fast PET tape boot slices keep the state single stepping would expose, even across a split interrupt or jam.
    /// </summary>
    [TestMethod]
    public void PetTapeBootSlicesRetainDebuggerStateAndStopOnTheJamCycle()
    {
        byte[] image = new byte[0x10000 - PetRoms.Base];
        image[0xFFFD - PetRoms.Base] = 0x08; // Reset at $0800.
        image[0xFFFB - PetRoms.Base] = 0x0A; // NMI at $0A00.
        PetRoms roms = new(image, new byte[0x800]);
        PetDebugTarget reference = CreatePet();
        PetDebugTarget batched = CreatePet();

        Compare(10, frames: 1); // Reset and the first three cycles of JSR.
        Compare(2, frames: 1);

        // On JSR's last cycle, which polls it, so the NMI comes before GONE's first instruction.
        reference.Machine.Processor.Signals = ProcessorSignals.NonMaskableInterrupt;
        batched.Machine.Processor.Signals = ProcessorSignals.NonMaskableInterrupt;
        Compare(1, frames: 2);
        batched.BasicStatementStart((ushort)batched.ProgramCounter).Should().NotBeNull();
        Compare(4, frames: 2); // The NMI is still stacking its return state.
        Compare(3, frames: 3);
        Compare(8, frames: 2); // NOP, then RTI back to GONE: no new BASIC statement began.
        batched.BasicStatementStart((ushort)batched.ProgramCounter).Should().BeNull();
        Compare(8, frames: 1); // NOP, then RTS to the JAM.

        Action step = () =>
        {
            for (int i = 0; i < 32; i++) { reference.StepCycle(); }
        };

        Action run = () => batched.RunTapeBootCycles(32);
        step.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Jammed.");
        run.Should().Throw<InvalidOperationException>().WithMessage("CPU stopped: Jammed.");
        CompareState(frames: 1);

        PetDebugTarget CreatePet()
        {
            PetDebugTarget target = new(new PetMachine(roms));
            target.Load(0x0800, [0x20, 0x00, 0x09, 0x02]); // JSR $0900; JAM.
            target.Load(0x0900, [0xEA, 0x60]); // NOP; RTS.
            target.Load(0x0A00, [0xEA, 0x40]); // NOP; RTI.
            target.SetBasicSymbols(new Dictionary<string, long>
            {
                ["GONE"] = 0x0900, ["NEWSTT"] = 0x0900, ["CURLIN"] = 0x20, ["TXTPTR"] = 0x22,
                ["MAIN"] = 0x0800, ["RUN"] = 0x0801, ["CONT"] = 0x0802, ["ERROR"] = 0x0803,
                ["STOP"] = 0x0804, ["END"] = 0x0805, ["ENDCON"] = 0x0806
            });

            return target;
        }

        void Compare(int cycles, int frames)
        {
            for (int i = 0; i < cycles; i++) { reference.StepCycle(); }
            batched.RunTapeBootCycles(cycles);
            CompareState(frames);
        }

        void CompareState(int frames)
        {
            batched.LastCycle.Should().Be(reference.LastCycle);
            batched.IsInstructionBoundary.Should().Be(reference.IsInstructionBoundary);
            batched.Machine.Processor.Registers.Should().Be(reference.Machine.Processor.Registers);
            batched.Machine.Bus.FrameCycle.Should().Be(reference.Machine.Bus.FrameCycle);
            uint[] expected = [.. reference.CallStack.Frames(reference.Frame).Select(frame => frame.ProgramCounter)];
            expected.Should().HaveCount(frames);
            batched.CallStack.Frames(batched.Frame).Select(frame => frame.ProgramCounter).Should().Equal(expected);
            batched.CallStack.ReturnTarget().Should().Be(reference.CallStack.ReturnTarget());
        }
    }

    /// <summary>
    ///  A TRS-80's tape-load slices run the Model I's and the Model III's ROMs as single cycles do, ending inside
    ///  instructions as slices of any length do, and keep the same calls, with the same callers' registers.
    /// </summary>
    /// <param name="model3">Whether the machine is the Model III rather than the Model I.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void Trs80TapeBootSlicesMatchSingleCycles(bool model3)
    {
        (IDebugTarget reference, Action<int> _) = Create();
        (IDebugTarget batched, Action<int> run) = Create();
        int[] slices = [1, 2, 3, 5, 7, 11, 13, 64, 4096, 997];
        int deepest = 0;
        for (int slice = 0; reference.CycleCount < 1_000_000; slice++)
        {
            int cycles = slices[slice % slices.Length];
            for (int i = 0; i < cycles; i++) { reference.Processor.StepCycle(); }
            run(cycles);

            batched.CycleCount.Should().Be(reference.CycleCount);
            batched.Processor.IsInstructionBoundary.Should().Be(reference.Processor.IsInstructionBoundary);
            Registers(batched.Processor.Frame).Should().Equal(Registers(reference.Processor.Frame));
            DebugFrame[] expected = reference.Processor.CallStack.Frames(reference.Processor.Frame);
            DebugFrame[] actual = batched.Processor.CallStack.Frames(batched.Processor.Frame);
            actual.Select(Registers).Should().BeEquivalentTo(expected.Select(Registers), options => options.WithStrictOrdering());
            deepest = Math.Max(deepest, expected.Length - 1);
        }

        deepest.Should().BeGreaterThanOrEqualTo(2, "the ROM's start-up calls routines that call others");

        (IDebugTarget, Action<int>) Create()
        {
            if (model3)
            {
                Trs80Model3DebugTarget modelIII = Trs80Model3DebugTarget.Launch(new() { ["diskController"] = false });
                return (modelIII, modelIII.RunTapeBootCycles);
            }

            Trs80DebugTarget modelI = Trs80DebugTarget.Launch(new() { ["expansionInterface"] = false });
            return (modelI, modelI.RunTapeBootCycles);
        }

        static uint[] Registers(DebugFrame frame)
        {
            uint[] values = new uint[22];
            for (int index = 0; index < values.Length; index++) { values[index] = frame[index]; }
            return [frame.ProgramCounter, (uint)frame.StackPointer, .. values];
        }
    }

    private static Apple2Machine Create()
    {
        byte[] rom = new byte[16384];
        rom[0x3FFE] = 0;
        rom[0x3FFF] = 0x30;
        Apple2Machine machine = new(Apple2Model.IIe, new Apple2Roms(rom, new byte[4096]));
        machine.Run(cycles: 7);
        machine.Processor.Registers = new()
        {
            ProgramCounter = 0x2000, StackPointer = 0xFD, Status = StatusRegister.Unused
        };

        return machine;
    }

    private static void Load(Apple2Machine machine, ushort address, ReadOnlySpan<byte> bytes)
    {
        for (int i = 0; i < bytes.Length; i++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(address + i), bytes[i]);
        }
    }

    private static ProcessorCycle Cycle(Apple2Machine machine, DebugCallStack stack)
    {
        ProcessorRegisters before = machine.Processor.Registers;
        bool wasBoundary = machine.Processor.IsInstructionBoundary;
        ProcessorCycle cycle = machine.NextCycle();
        stack.Observe(cycle, before, machine.Processor.Registers, wasBoundary, machine.Processor.IsInstructionBoundary);
        return cycle;
    }

    private static void Advance(Apple2Machine machine, DebugCallStack stack)
    {
        bool instruction = machine.Processor.CurrentOpCode is not null;
        for (int i = 0; i < 32; i++)
        {
            ProcessorCycle cycle = Cycle(machine, stack);
            instruction |= cycle.IsOpcodeFetch && !cycle.IsStalled;
            if (instruction && machine.Processor.IsInstructionBoundary) { return; }
        }

        throw new InvalidOperationException("Test instruction did not complete.");
    }
}
