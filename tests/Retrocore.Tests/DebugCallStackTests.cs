// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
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
        stack.ReturnTarget().Should().Be(((ushort)0x2104, 0xFA));
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().HaveCount(2);
        Advance(machine, stack);
        Advance(machine, stack);
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().ContainSingle();
        machine.Processor.Registers.ProgramCounter.Should().Be(0x2003);
    }

    /// <summary>
    ///  Verifies recursion retains duplicate call sites and full stack rollover bounds physical frames.
    /// </summary>
    [TestMethod]
    public void RecursiveCallsWrapWithoutGuessingAdditionalFrames()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20,0x00,0x20]);
        DebugCallStack stack = new(machine.Bus);
        for (int i = 0; i < 130; i++) { Advance(machine, stack); }
        DebugFrame[] frames = stack.Frames(M6502Frames.Of(machine.Processor.Registers));
        frames.Should().HaveCount(129);
        frames.Should().OnlyContain(frame => frame.ProgramCounter == 0x2000);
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
    ///  Restoring S inside an interrupt handler retains the interrupt and its enclosing call across stack wrap.
    /// </summary>
    [TestMethod]
    public void RestoredInterruptStackRetainsNestedCallerAcrossWrap()
    {
        Apple2Machine machine = Create();
        machine.Processor.Registers = machine.Processor.Registers with { StackPointer = 0x02 };
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21]);
        Load(machine, address: 0x2100, [0xEA, 0xEA, 0x60]);
        Load(machine, address: 0x3000, [0xBA, 0x48, 0x9A, 0x40]); // TSX; PHA; TXS; RTI
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        machine.Processor.Signals = ProcessorSignals.InterruptRequest;
        Advance(machine, stack);
        Advance(machine, stack);
        stack.ReturnTarget().Should().Be(((ushort)0x2101, 0x00));
        Advance(machine, stack);
        Advance(machine, stack);
        stack.ReturnTarget().Should().Be(((ushort)0x2101, 0x00));
        stack.Frames(M6502Frames.Of(machine.Processor.Registers)).Should().HaveCount(3);
        machine.Processor.Signals = ProcessorSignals.None;
        Advance(machine, stack);
        stack.ReturnTarget().Should().Be(((ushort)0x2003, 0x02));
        Advance(machine, stack);
        Advance(machine, stack);
        stack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  The tracked depth permits a restoration of 128 bytes, including stack wrap.
    /// </summary>
    /// <param name="pushes">The number of local bytes to discard.</param>
    /// <param name="derived">Whether X was copied from the stack pointer.</param>
    [TestMethod]
    [DataRow(127, true)]
    [DataRow(128, true)]
    [DataRow(128, false)]
    public void RestoringLargeLocalStackKeepsTheCaller(int pushes, bool derived)
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21]);
        int start = derived ? 1 : 2;
        byte[] routine = new byte[pushes + start + 2];
        routine[0] = derived ? (byte)0xBA : (byte)0xA2;
        if (!derived) { routine[1] = 0xFB; }
        Array.Fill(routine, (byte)0x48, start, pushes);
        routine[^2] = 0x9A;
        routine[^1] = 0x60;
        Load(machine, address: 0x2100, routine);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        Advance(machine, stack);
        for (int index = 0; index < pushes; index++) { Advance(machine, stack); }
        ulong resets = stack.ResetCount;
        Advance(machine, stack);
        stack.ResetCount.Should().Be(resets);
        stack.ReturnTarget().Should().Be(((ushort)0x2003, 0xFD));
        Advance(machine, stack);
        machine.Processor.Registers.ProgramCounter.Should().Be(0x2003);
        stack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  Arithmetic on a stack-derived accumulator retains its depth for both NMOS and CMOS addressing modes.
    /// </summary>
    /// <param name="model">The processor variant.</param>
    /// <param name="operation">The arithmetic to use.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe, "zero-page")]
    [DataRow(Apple2Model.IIeEnhanced, "indirect")]
    [DataRow(Apple2Model.IIeEnhanced, "increment")]
    public void AccumulatorArithmeticRetainsStackDepth(Apple2Model model, string operation)
    {
        Apple2Machine machine = Create(model);
        machine.Processor.Registers = machine.Processor.Registers with { StackPointer = 0xE0 };
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21, 0xEA]);
        byte[] routine = operation switch
        {
            "zero-page" => [0xBA, 0x8A, 0x38, 0xE5, 0x40, 0xAA, 0x9A, 0x8A, 0x18, 0x65, 0x40, 0xAA, 0x9A, 0x60],
            "indirect" => [0xBA, 0x8A, 0x38, 0xF2, 0x40, 0xAA, 0x9A, 0x8A, 0x18, 0x72, 0x40, 0xAA, 0x9A, 0x60],
            _ => [0xBA, 0x8A, 0x3A, 0x3A, 0xAA, 0x9A, 0x8A, 0x1A, 0x1A, 0xAA, 0x9A, 0x60]
        };

        Load(machine, address: 0x2100, routine);
        if (operation == "indirect")
        {
            Load(machine, address: 0x0040, [0, 0x22]);
            Load(machine, address: 0x2200, [0x10]);
        }
        else
        {
            Load(machine, address: 0x0040, [0x10]);
        }

        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        ulong resets = stack.ResetCount;
        for (int step = 0; step < 16 && machine.Processor.Registers.ProgramCounter != 0x2003; step++)
        {
            Advance(machine, stack);
        }

        stack.ResetCount.Should().Be(resets);
        machine.Processor.Registers.ProgramCounter.Should().Be(0x2003);
        stack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  Arithmetic that unwinds past the active call still discards that call.
    /// </summary>
    /// <param name="nested">Whether an outer caller remains on the stack.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AccumulatorArithmeticCanDiscardTheActiveCaller(bool nested)
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20, 0x00, 0x21]);
        if (nested) { Load(machine, address: 0x2100, [0x20, 0x00, 0x22]); }
        Load(machine, address: nested ? (ushort)0x2200 : (ushort)0x2100, [0xBA, 0x8A, 0x18, 0x69, 0x02, 0xAA, 0x9A]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        if (nested) { Advance(machine, stack); }
        var target = stack.TrackedReturnTarget() ?? throw new AssertFailedException("Expected a tracked caller.");
        ulong identity = target.Identity;
        ulong resets = stack.ResetCount;
        for (int step = 0; step < 6; step++) { Advance(machine, stack); }
        stack.HasReturnTarget(identity).Should().BeFalse();
        stack.ResetCount.Should().Be(resets + 1);
        stack.Depth().Should().Be(nested ? 1 : 0);
    }

    /// <summary>
    ///  Verifies stale frames are removed when their return bytes are overwritten.
    /// </summary>
    [TestMethod]
    public void CorruptedReturnAddressDoesNotProduceAnInventedCaller()
    {
        Apple2Machine machine = Create();
        Load(machine, address: 0x2000, [0x20,0x00,0x21]);
        DebugCallStack stack = new(machine.Bus);
        Advance(machine, stack);
        machine.Bus.SetRam(auxiliary: false, address: 0x1FC, value: 0);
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
        batched.BasicStatementStart(batched.ProgramCounter).Should().NotBeNull();
        Compare(4, frames: 2); // The NMI is still stacking its return state.
        Compare(3, frames: 3);
        Compare(8, frames: 2); // NOP, then RTI back to GONE: no new BASIC statement began.
        batched.BasicStatementStart(batched.ProgramCounter).Should().BeNull();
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
            ushort[] expected = reference.CallStack.Frames(reference.Frame).Select(frame => frame.ProgramCounter).ToArray();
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
            for (int i = 0; i < cycles; i++) { reference.StepCycle(); }
            run(cycles);

            batched.CycleCount.Should().Be(reference.CycleCount);
            batched.IsInstructionBoundary.Should().Be(reference.IsInstructionBoundary);
            Registers(batched.Frame).Should().Equal(Registers(reference.Frame));
            DebugFrame[] expected = reference.CallStack.Frames(reference.Frame);
            DebugFrame[] actual = batched.CallStack.Frames(batched.Frame);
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

        static ushort[] Registers(DebugFrame frame)
        {
            ushort[] values = new ushort[22];
            for (int index = 0; index < values.Length; index++) { values[index] = frame[index]; }
            return [frame.ProgramCounter, (ushort)frame.StackPointer, .. values];
        }
    }

    private static Apple2Machine Create(Apple2Model model = Apple2Model.IIe)
    {
        byte[] rom = new byte[16384];
        rom[0x3FFE] = 0;
        rom[0x3FFF] = 0x30;
        Apple2Machine machine = new(model, new Apple2Roms(rom, new byte[4096]));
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
