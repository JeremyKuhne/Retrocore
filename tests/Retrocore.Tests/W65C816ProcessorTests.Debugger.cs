// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Hosting;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  A held first fetch still starts the move, and a later refetch does not start a second debugger instruction.
    /// </summary>
    [TestMethod]
    public void DebuggerStepsAWholeBlockMove()
    {
        TestBus bus = new([(0x128000, 0x54), (0x128001, 0x56), (0x128002, 0x34), (0x34FFFF, 0x21), (0x340000, 0x43)])
        {
            NextWait = 2
        };

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(1, 0xFFFF, 0, 0x2000, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        stepper.Step().Should().BeFalse();
        stepper.Step().Should().BeFalse();
        stepper.Step().Should().BeTrue();
        for (int i = 1; i < 14; i++)
        {
            stepper.Step().Should().BeFalse();
            stepper.InInstruction.Should().Be(i < 13);
            stepper.IsInstructionBoundary.Should().Be(i == 13);
            if (i == 7) { cpu.FetchedOpcode.Should().BeTrue(); }
        }

        stepper.CycleCount.Should().Be(16);
        bus.ValueAt(0x560000).Should().Be(0x21);
        bus.ValueAt(0x560001).Should().Be(0x43);
    }

    /// <summary>
    ///  An NMI between move bytes opens an interrupt frame with the banked restart address, not an opcode stop.
    /// </summary>
    [TestMethod]
    public void DebuggerTracksInterruptingARewoundBlockMove()
    {
        TestBus bus = new(
        [
            (0x128000, 0x54), (0x128001, 0x56), (0x128002, 0x34), (0x340001, 0x21), (0x340002, 0x43),
            (0xFFEA, 0x00), (0xFFEB, 0x90), (0x009000, 0x40)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(1, 1, 0, 0x2000, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        stepper.Step().Should().BeTrue();
        for (int i = 0; i < 6; i++) { stepper.Step().Should().BeFalse(); }
        stepper.InInstruction.Should().BeTrue();

        cpu.NmiAsserted = true;
        stepper.Step().Should().BeFalse();
        cpu.LastCycle.IsOpcodeFetch.Should().BeTrue("the hardware presents both qualifiers on the discarded read");
        stepper.IsTakingInterrupt.Should().BeTrue();
        stepper.InInstruction.Should().BeFalse();
        cpu.NmiAsserted = false;
        for (int i = 0; i < 7; i++) { stepper.Step().Should().BeFalse(); }

        stepper.IsInstructionBoundary.Should().BeTrue();
        stepper.IsTakingInterrupt.Should().BeFalse();
        stepper.Calls.InInterrupt().Should().BeTrue();
        stepper.Calls.ReturnTarget().Should().Be((0x128000u, 0x2000));

        DebugInstruction(ref stepper, 7);
        stepper.Calls.Depth().Should().Be(0);
        DebugInstruction(ref stepper, 7);
        bus.ValueAt(0x560000).Should().Be(0x21);
        bus.ValueAt(0x560001).Should().Be(0x43);
    }

    /// <summary>
    ///  The debugger follows a far call across the PC and stack seams and a nested near call in the destination bank.
    /// </summary>
    [TestMethod]
    public void DebuggerTracksNestedFarAndNearReturnSlots()
    {
        TestBus bus = new(
        [
            (0x12FFFF, 0x22), (0x120000, 0x20), (0x120001, 0x80), (0x120002, 0x56),
            (0x568020, 0x20), (0x568021, 0x00), (0x568022, 0x90), (0x568023, 0x6B),
            (0x569000, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 1, 0, 0, 0x12, 0xFFFF, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 8);
        ulong outer = stepper.Calls.Innermost ?? throw new AssertFailedException("No far call was tracked.");
        stepper.Calls.Watch(outer);
        stepper.Calls.ReturnTarget().Should().Be((0x120003u, 1));

        DebugInstruction(ref stepper, 6);
        stepper.Calls.ReturnTarget().Should().Be((0x568023u, 0xFFFE));
        DebugFrame[] frames = stepper.Calls.Frames(W65C816Frames.Of(cpu.Registers));
        frames.Select(frame => frame.ProgramCounter).Should().Equal(0x569000u, 0x568020u, 0x12FFFFu);

        DebugInstruction(ref stepper, 6);
        stepper.Calls.Innermost.Should().Be(outer);
        stepper.Calls.Ending(outer).Should().BeNull();
        DebugInstruction(ref stepper, 6);
        stepper.Calls.Ending(outer).Should().Be(FrameEnding.Returned);
        stepper.Calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A stack-pointer load or entering emulation suspends an inaccessible native frame without popping it.
    /// </summary>
    [TestMethod]
    public void DebuggerKeepsAFrameAcrossStackLoadsAndModeChanges()
    {
        TestBus bus = new(
        [
            (0x128000, 0x20), (0x128001, 0x00), (0x128002, 0x90),
            (0x129000, 0x1B), (0x129001, 0x38), (0x129002, 0xFB), (0x129003, 0x18), (0x129004, 0xFB),
            (0x129005, 0xC2), (0x129006, 0x20), (0x129007, 0xA9), (0x129008, 0xFE), (0x129009, 0x02),
            (0x12900A, 0x1B), (0x12900B, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x0340, 0, 0, 0x0300, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 2); // TCS
        stepper.Calls.IsSuspended(1).Should().BeTrue();
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE
        stepper.Calls.IsSuspended(1).Should().BeTrue();
        stepper.Calls.Ending(identity).Should().BeNull();

        DebugInstruction(ref stepper, 2); // CLC
        DebugInstruction(ref stepper, 2); // XCE
        DebugInstruction(ref stepper, 3); // REP
        DebugInstruction(ref stepper, 3); // LDA
        DebugInstruction(ref stepper, 2); // TCS
        stepper.Calls.IsSuspended(1).Should().BeFalse();
        DebugInstruction(ref stepper, 6); // RTS
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  Entering emulation after a native interrupt does not shorten the saved return slot.
    /// </summary>
    [TestMethod]
    public void DebuggerKeepsTheNativeFrameUntilItsSavedBankIsPulled()
    {
        TestBus bus = new(
        [
            (0x128000, 0xEA), (0xFFEA, 0x00), (0xFFEB, 0x90),
            (0x009000, 0x38), (0x009001, 0xFB), (0x009002, 0x68), (0x009003, 0x68), (0x009004, 0x68), (0x009005, 0x68)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0x12, 0x8000, 0x34, Emulation: false),
            NmiAsserted = true
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        for (int i = 0; i < 8; i++) { stepper.Step().Should().BeFalse(); }
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No native interrupt was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE
        cpu.Registers.Emulation.Should().BeTrue();
        for (int i = 0; i < 3; i++)
        {
            DebugInstruction(ref stepper, 4);
            stepper.Calls.Ending(identity).Should().BeNull();
        }

        DebugInstruction(ref stepper, 4);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  Emulation BRK and COP save no program bank; the debugger follows their return within bank zero.
    /// </summary>
    /// <param name="softwareBreak">Whether BRK rather than COP produced the frame.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void DebuggerTracksEmulationTrapReturnWithoutAStackedBank(bool softwareBreak)
    {
        uint vector = softwareBreak ? 0xFFFEu : 0xFFF4u;
        TestBus bus = new(
        [
            (0x128000, softwareBreak ? (byte)0 : (byte)0x02), (0x128001, 0x7F),
            (vector, 0), (vector + 1, 0x90), (0x009000, 0x40)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0x12, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 7);
        stepper.Calls.InInterrupt().Should().Be(softwareBreak);
        stepper.Calls.ReturnTarget().Should().Be((0x008002u, 0x01FF));
        DebugInstruction(ref stepper, 6);
        stepper.Calls.Depth().Should().Be(0);
        cpu.Registers.ProgramBank.Should().Be(0);
        cpu.Registers.ProgramCounter.Should().Be(0x8002);
    }

    /// <summary>
    ///  A wrap of the emulation stack loses tracked calls, rather than looking like a return.
    /// </summary>
    [TestMethod]
    public void DebuggerForgetsCallFramesAtTheEmulationStackWrap()
    {
        TestBus bus = new([(0, 0x20), (1, 0x34), (2, 0x12), (0x1234, 0x48)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0102, 0, 0, 0, 0, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No emulation call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 3);
        cpu.Registers.StackPointer.Should().Be(0x01FF);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Lost);
        stepper.Calls.Depth().Should().Be(0);
        stepper.Calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A wrap forgets older frames but still records an ordinary near call that wrote both page-one bytes.
    /// </summary>
    [TestMethod]
    public void DebuggerTracksTheNewNearFrameAcrossAnEmulationStackWrap()
    {
        TestBus bus = new([(0x128000, 0x20), (0x128001, 0x34), (0x128002, 0x12), (0x121234, 0x60)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0100, 0, 0, 0x12, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        stepper.Calls.ReturnTarget().Should().Be((0x128003u, 0x0100));
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No wrapped near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 6);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  The tracker finds the physical slot of a far call even when emulation normalizes S after saving it.
    /// </summary>
    [TestMethod]
    public void DebuggerTracksFarCallsWithTransientLinearEmulationStack()
    {
        TestBus bus = new(
        [
            (0x128000, 0x22), (0x128001, 0x00), (0x128002, 0x90), (0x128003, 0x56),
            (0x569000, 0x18), (0x569001, 0xFB), (0x569002, 0x1B), (0x569003, 0x6B)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x00FE, 0, 0, 0x0101, 0, 0, 0x12, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 8);
        stepper.Calls.ReturnTarget().Should().Be((0x128004u, 0x0101));
        stepper.Calls.IsSuspended(1).Should().BeTrue();
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No linear emulation call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 2); // CLC
        DebugInstruction(ref stepper, 2); // XCE
        DebugInstruction(ref stepper, 2); // TCS restores the physical pointer.
        stepper.Calls.IsSuspended(1).Should().BeFalse();
        DebugInstruction(ref stepper, 6); // RTL
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
    }

    /// <summary>
    ///  A frame that emulation RTL can pull stays live when its return reaches above page one.
    /// </summary>
    /// <param name="pushBank">Whether PHK and JSR build the far return instead of JSL.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerObservesALinearEmulationRtlBeyondPageOne(bool pushBank)
    {
        TestBus bus = new(
        [
            (0x128000, pushBank ? (byte)0x4B : (byte)0x22), (0x128001, pushBank ? (byte)0x20 : (byte)0x00),
            (0x128002, pushBank ? (byte)0x00 : (byte)0x90), (0x128003, pushBank ? (byte)0x90 : (byte)0x12),
            (0x129000, 0x38), (0x129001, 0xFB),
            (0x129002, 0xEE), (0x129003, 0xFF), (0x129004, 0x01), (0x129005, 0x6B)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0201, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        if (pushBank) { DebugInstruction(ref stepper, 3); }
        DebugInstruction(ref stepper, pushBank ? 6 : 8);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No call frame was tracked.");
        stepper.Calls.Watch(identity);
        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE
        DebugInstruction(ref stepper, 6); // INC changes the saved PCL of the live far call.
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeFalse();

        DebugInstruction(ref stepper, 6); // RTL
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.StackPointer.Should().Be(0x0101);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        cpu.Registers.ProgramCounter.Should().Be(0x8005);
    }

    /// <summary>
    ///  Returning through page one abandons a nested frame whose return slot became inaccessible on the mode change.
    /// </summary>
    [TestMethod]
    public void DebuggerAbandonsAFrameOnTheInaccessibleStackPage()
    {
        TestBus bus = new(
        [
            (0x128000, 0x20), (0x128001, 0x00), (0x128002, 0x90),
            (0x129000, 0x1B), (0x129001, 0x20), (0x129002, 0x00), (0x129003, 0xA0),
            (0x12A000, 0x38), (0x12A001, 0xFB), (0x12A002, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x03FD, 0, 0, 0x01FD, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6); // Outer JSR.
        DebugInstruction(ref stepper, 2); // TCS
        DebugInstruction(ref stepper, 6); // Inner JSR.
        ulong inner = stepper.Calls.Innermost ?? throw new AssertFailedException("No inner call was tracked.");
        stepper.Calls.Watch(inner);

        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE, projecting S=$03FB to $01FB.
        stepper.Calls.IsSuspended(1).Should().BeTrue();
        DebugInstruction(ref stepper, 6); // RTS pulls the outer slot.

        stepper.Calls.Depth().Should().Be(0);
        stepper.Calls.Ending(inner).Should().Be(FrameEnding.Lost);
        stepper.Calls.TrackedSince(inner).Should().BeFalse();
        cpu.Registers.ProgramCounter.Should().Be(0x8003);
    }

    /// <summary>
    ///  Reusing a consumed return byte does not lose the saved bank that is still accessible after entering emulation.
    /// </summary>
    [TestMethod]
    public void DebuggerKeepsTheRemainingBankByteAcrossAStackPageChange()
    {
        TestBus bus = new(
        [
            (0x128000, 0xEA), (0xFFEA, 0x00), (0xFFEB, 0x90),
            (0x009000, 0x68), (0x009001, 0x68), (0x009002, 0x68), (0x009003, 0xA9), (0x009004, 0x42),
            (0x009005, 0x85), (0x009006, 0xFF), (0x009007, 0x38), (0x009008, 0xFB), (0x009009, 0x68)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0101, 0, 0, 0x12, 0x8000, 0x34, Emulation: false),
            NmiAsserted = true
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        for (int i = 0; i < 8; i++) { stepper.Step().Should().BeFalse(); }
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No native interrupt was tracked.");
        stepper.Calls.Watch(identity);
        for (int i = 0; i < 3; i++) { DebugInstruction(ref stepper, 4); } // Pull P, PCL and PCH.
        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 3); // Reuse the consumed PCL slot.
        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE

        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeFalse();
        DebugInstruction(ref stepper, 4);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A cycle run can leave an instruction or interrupt in progress without any debugger call history.
    /// </summary>
    /// <param name="interrupt">Whether an IRQ entry rather than the NOP is in progress.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void DebuggerReportsLiveProgressAfterForgettingCallHistory(bool interrupt)
    {
        TestBus bus = new([(0, 0xEA), (1, 0xEA), (0xFFFE, 0x34), (0xFFFF, 0x12)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0, 0, 0x30, Emulation: true),
            IrqAsserted = interrupt
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        stepper.Run(1);
        stepper.IsInstructionBoundary.Should().BeFalse();
        stepper.InInstruction.Should().Be(!interrupt);
        stepper.IsTakingInterrupt.Should().Be(interrupt);
        for (int i = 0; i < (interrupt ? 6 : 1); i++) { stepper.Step().Should().BeFalse(); }
        stepper.IsInstructionBoundary.Should().BeTrue();
        stepper.InInstruction.Should().BeFalse();
        stepper.IsTakingInterrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Growing an emulation stack without wrapping does not suspend an active, rewritten return address.
    /// </summary>
    [TestMethod]
    public void DebuggerRetainsADeepUnwrappedEmulationFrame()
    {
        List<(uint Address, byte Value)> bytes = [(0, 0x20), (1, 0x34), (2, 0x12)];
        for (uint i = 0; i < 127; i++) { bytes.Add((0x1234 + i, 0x48)); }
        TestBus bus = new(bytes);
        W65C816Processor<TestBus> cpu = new(bus);
        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);

        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);
        bus.Write(0x01FE, W65C816BusAccess.Data, 0x05);
        for (int i = 0; i < 127; i++) { DebugInstruction(ref stepper, 3); }

        cpu.Registers.StackPointer.Should().Be(0x017E);
        stepper.Calls.IsSuspended(1).Should().BeFalse();
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.Innermost.Should().Be(identity);
    }

    /// <summary>
    ///  A nested near call can reuse the pulled low word of a far slot without replacing its still-saved bank.
    /// </summary>
    /// <param name="reloadStack">Whether the near routine reloads S before switching stacks.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerDoesNotReplaceAFarFrameWhenACallReusesItsPulledBytes(bool reloadStack)
    {
        TestBus bus = new(
        [
            (0x128000, 0x22), (0x128001, 0x00), (0x128002, 0x90), (0x128003, 0x00),
            (0x009000, 0x68), (0x009001, 0x20), (0x009002, 0x00), (0x009003, 0xA0),
            (0x00A000, reloadStack ? (byte)0x9A : (byte)0xEA),
            (0x00A001, 0xA2), (0x00A002, 0x00), (0x00A003, 0x03), (0x00A004, 0x9A),
            (0x00A005, 0xA2), (0x00A006, 0xFD), (0x00A007, 0x01), (0x00A008, 0x9A), (0x00A009, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0x01FD, 0, 0x0200, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 8);
        ulong far = stepper.Calls.Innermost ?? throw new AssertFailedException("No far call was tracked.");
        stepper.Calls.Watch(far);

        DebugInstruction(ref stepper, 5); // Pull just the low word.
        DebugInstruction(ref stepper, 6); // Use the two freed bytes.
        stepper.Calls.Depth().Should().Be(2);
        stepper.Calls.Ending(far).Should().BeNull();
        DebugInstruction(ref stepper, 2); // No-op TXS or NOP.
        DebugInstruction(ref stepper, 3); // LDX #$0300
        DebugInstruction(ref stepper, 2); // Park both frames.
        stepper.Calls.Ending(far).Should().BeNull();
        stepper.Calls.IsSuspended(2).Should().BeTrue();
        DebugInstruction(ref stepper, 3); // LDX #$01FD
        DebugInstruction(ref stepper, 2); // Resume the nested call.
        DebugInstruction(ref stepper, 6);
        stepper.Calls.Innermost.Should().Be(far);
    }

    /// <summary>
    ///  Pulling PCH after a stack load skips PCL, so a call overwriting PCL still loses the older frame.
    /// </summary>
    [TestMethod]
    public void DebuggerDoesNotReleaseAByteSkippedByAStackLoad()
    {
        TestBus bus = new(
        [
            (0x128000, 0x22), (0x128001, 0x00), (0x128002, 0x90), (0x128003, 0x00),
            (0x9000, 0x1B), (0x9001, 0x68), (0x9002, 0x20), (0x9003, 0x00), (0x9004, 0xA0)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x01FE, 0, 0, 0x0200, 0, 0, 0x12, 0x8000, 0x24, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 8);
        ulong far = stepper.Calls.Innermost ?? throw new AssertFailedException("No far call was tracked.");
        stepper.Calls.Watch(far);

        DebugInstruction(ref stepper, 2); // TCS skips the low byte.
        DebugInstruction(ref stepper, 4); // PLA pulls only the high byte.
        cpu.Registers.StackPointer.Should().Be(0x01FF);
        stepper.Calls.Ending(far).Should().BeNull();

        DebugInstruction(ref stepper, 6); // JSR overwrites the low word.
        bus.ValueAt(0x01FE).Should().Be(0x04);
        stepper.Calls.Ending(far).Should().Be(FrameEnding.Lost);
        stepper.Calls.Depth().Should().Be(1);
    }

    /// <summary>
    ///  Loading S at a wrapped frame's last saved byte parks it; loading its old S resumes it if still intact.
    /// </summary>
    /// <param name="resume">Whether the routine restores S instead of overwriting the parked return address.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerCanParkAWrappedFrame(bool resume)
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0x48), (0x9001, 0x9A), (0x9002, resume ? (byte)0xA2 : (byte)0x48), (0x9003, 0xFE),
            (0x9004, 0x9A), (0x9005, 0x68), (0x9006, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x42, 1, 0, 0x0101, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No wrapped call was tracked.");
        stepper.Calls.Watch(identity);
        DebugInstruction(ref stepper, 3); // Push a local to extend the wrapped side to $01FE.
        stepper.Calls.IsSuspended(1).Should().BeFalse();

        DebugInstruction(ref stepper, 2); // TXS loads $0101; the next pull would be at $0102.
        stepper.Calls.IsSuspended(1).Should().BeTrue();
        stepper.Calls.Ending(identity).Should().BeNull();
        if (resume)
        {
            DebugInstruction(ref stepper, 2); // LDX #$FE
            DebugInstruction(ref stepper, 2); // TXS restores $01FE.
            stepper.Calls.IsSuspended(1).Should().BeFalse();
            DebugInstruction(ref stepper, 4); // PLA discards the local.
            DebugInstruction(ref stepper, 6);
            stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        }
        else
        {
            DebugInstruction(ref stepper, 3); // PHA overwrites the parked return high byte.
            bus.ValueAt(0x0101).Should().Be(0x42);
            stepper.Calls.Ending(identity).Should().Be(FrameEnding.Lost);
        }
    }

    /// <summary>
    ///  Parking a wrapped frame does not reclaim the low byte which a pull released on the high side of the seam.
    /// </summary>
    [TestMethod]
    public void DebuggerKeepsTheUnpulledByteOfAParkedWrappedFrame()
    {
        TestBus bus = new(
        [
            (0x0200, 0x00),
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0x68), (0x9001, 0xAB), (0x9002, 0xA2), (0x9003, 0xFF), (0x9004, 0x9A),
            (0x9005, 0xA2), (0x9006, 0x00), (0x9007, 0x9A), (0x9008, 0xA9), (0x9009, 0x42),
            (0x900A, 0x8D), (0x900B, 0xFF), (0x900C, 0x01), (0x900D, 0x18), (0x900E, 0xFB),
            (0x900F, 0xFB), (0x9010, 0xA2), (0x9011, 0xFF), (0x9012, 0x9A), (0x9013, 0x68)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0100, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No wrapped call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 4); // PLA releases the byte at $01FF.
        DebugInstruction(ref stepper, 4); // PLB reads $0200 and normalizes S to $0100.
        DebugInstruction(ref stepper, 2); // LDX #$FF
        DebugInstruction(ref stepper, 2); // TXS resumes the high byte without reclaiming $01FF.
        DebugInstruction(ref stepper, 2); // LDX #$00
        DebugInstruction(ref stepper, 2); // TXS parks the return high byte at $0100.
        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 4); // Reuse $01FF without changing S.
        bus.ValueAt(0x01FF).Should().Be(0x42);
        DebugInstruction(ref stepper, 2); // CLC
        DebugInstruction(ref stepper, 2); // XCE leaves the frame suspended in native mode.
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeTrue();

        DebugInstruction(ref stepper, 2); // XCE uses the carry set by leaving emulation.
        DebugInstruction(ref stepper, 2); // LDX #$FF
        DebugInstruction(ref stepper, 2); // TXS restores the pointer before the high byte.
        DebugInstruction(ref stepper, 4);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A native stack load cannot restore a wrapped low byte that the processor would read after the high byte.
    /// </summary>
    [TestMethod]
    public void DebuggerDoesNotRestoreAReturnByteBeyondItsLastPull()
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0x68), (0x9001, 0xA9), (0x9002, 0x42), (0x9003, 0x8D), (0x9004, 0xFF),
            (0x9005, 0x01), (0x9006, 0x18), (0x9007, 0xFB), (0x9008, 0xA9), (0x9009, 0xFF),
            (0x900A, 0x1B), (0x900B, 0x68)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0100, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No wrapped call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 4); // PLA pulls $01FF.
        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 4); // Reuse the released byte.
        DebugInstruction(ref stepper, 2); // CLC
        DebugInstruction(ref stepper, 2); // XCE
        DebugInstruction(ref stepper, 2); // LDA #$FF
        DebugInstruction(ref stepper, 2); // TCS loads S=$00FF in native mode.
        cpu.Registers.StackPointer.Should().Be(0x00FF);
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeFalse();

        DebugInstruction(ref stepper, 4); // PLA pulls the remaining byte at $0100.
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  Either near call can keep its return slot live across S normalization and change where it returns.
    /// </summary>
    /// <param name="indexed">Whether JSR pushes using linear rather than page-local addressing.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerKeepsANearFrameLiveWhenEmulationNormalizesStackPointer(bool indexed)
    {
        TestBus bus = new(
        [
            (0x8000, indexed ? (byte)0xFC : (byte)0x20), (0x8001, 0x00), (0x8002, indexed ? (byte)0xA0 : (byte)0x90),
            (0xA000, 0x00), (0xA001, 0x90),
            (0x9000, 0xEE), (0x9001, 0x00), (0x9002, 0x01), (0x9003, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0101, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, indexed ? 8 : 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);
        cpu.Registers.StackPointer.Should().Be(0x01FF);
        bus.ValueAt(0x0100).Should().Be(0x02);

        DebugInstruction(ref stepper, 6); // INC changes the live saved address to skip an inline byte.
        bus.ValueAt(0x0100).Should().Be(0x03);
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeFalse();

        DebugInstruction(ref stepper, 6);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
    }

    /// <summary>
    ///  Normalizing S after a linear data push preserves older live slots, even if a later pull crosses the seam.
    /// </summary>
    /// <param name="pullLocals">
    ///  Whether to pull the locals instead of rewriting the return address and restoring S.
    /// </param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerKeepsAnExistingFrameAcrossLinearStackNormalization(bool pullLocals)
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0xF4), (0x9001, 0xCD), (0x9002, 0xAB),
            (0x9003, pullLocals ? (byte)0x68 : (byte)0xEE), (0x9004, pullLocals ? (byte)0x68 : (byte)0x02),
            (0x9005, pullLocals ? (byte)0x60 : (byte)0x01), (0x9006, 0xA2), (0x9007, 0x01), (0x9008, 0x9A),
            (0x9009, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0103, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 5); // PEA leaves S=$01FF after writing $0101 and $0100.
        cpu.Registers.StackPointer.Should().Be(0x01FF);
        if (pullLocals)
        {
            DebugInstruction(ref stepper, 4); // PLA crosses the seam but pulls only the local at $0100.
            cpu.Registers.StackPointer.Should().Be(0x0100);
            stepper.Calls.Ending(identity).Should().BeNull();
            stepper.Calls.IsSuspended(1).Should().BeFalse();
            DebugInstruction(ref stepper, 4);
        }
        else
        {
            DebugInstruction(ref stepper, 6); // INC rewrites the saved PCL at $0102 while still live.
            stepper.Calls.Ending(identity).Should().BeNull();
            stepper.Calls.IsSuspended(1).Should().BeFalse();
            DebugInstruction(ref stepper, 2); // LDX #$01
            DebugInstruction(ref stepper, 2); // TXS restores S=$0101.
        }

        DebugInstruction(ref stepper, 6);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramCounter.Should().Be(pullLocals ? (ushort)0x8003 : (ushort)0x8004);
    }

    /// <summary>
    ///  The frame resumes a known wrapped S whether a load or a physical pull puts S back there.
    /// </summary>
    /// <param name="pullIntoPosition">Whether a pull rather than a load puts S back at the wrapped position.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerResumesAWrappedFrameAfterStackMovement(bool pullIntoPosition)
    {
        TestBus bus = new(
        [
            (0x01FF, 0x00), (0x0200, 0x00), (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, pullIntoPosition ? (byte)0x9A : (byte)0xAB), (0x9001, pullIntoPosition ? (byte)0x68 : (byte)0x9A),
            (0x9002, 0xEE), (0x9003, 0x00), (0x9004, 0x01), (0x9005, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, pullIntoPosition ? (ushort)0xFE : (ushort)0xFF, 0, 0x0101, 0, 0, 0, 0x8000, 0x34,
                Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, pullIntoPosition ? 2 : 4); // TXS parks at $01FE, or PLB pulls from $0200.
        DebugInstruction(ref stepper, pullIntoPosition ? 4 : 2); // PLA or TXS brings S to the known $01FF.
        cpu.Registers.StackPointer.Should().Be(0x01FF);
        DebugInstruction(ref stepper, 6); // INC changes the saved PCL.
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, 6); // RTS pulls both bytes across the seam.
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
    }

    /// <summary>
    ///  A push that resumes a parked frame restores ownership of the return byte it pushed.
    /// </summary>
    [TestMethod]
    public void DebuggerRestoresOwnershipWhenAPushReactivatesTheFrame()
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0x68), (0x9001, 0x9A), (0x9002, 0xF4), (0x9003, 0x02), (0x9004, 0x80),
            (0x9005, 0x9A), (0x9006, 0xA9), (0x9007, 0x42), (0x9008, 0x8D), (0x9009, 0xFF), (0x900A, 0x01)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0x0200, 0, 0x0200, 0, 0, 0, 0x8000, 0x24, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 4); // PLA releases the low byte.
        DebugInstruction(ref stepper, 2); // TXS parks the frame.
        DebugInstruction(ref stepper, 5); // PEA resumes the frame with the original saved address.
        stepper.Calls.IsSuspended(1).Should().BeFalse();
        DebugInstruction(ref stepper, 2); // TXS parks it again.
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 4); // STA overwrites the low byte of the parked frame.
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Lost);
    }

    /// <summary>
    ///  An intact parked frame resumes when a linear push normalizes S back to its known wrapped position.
    /// </summary>
    [TestMethod]
    public void DebuggerResumesAWrappedFrameAfterALinearPush()
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0x9A), (0x9001, 0xF4), (0x9002, 0x02), (0x9003, 0x80),
            (0x9004, 0xEE), (0x9005, 0x00), (0x9006, 0x01), (0x9007, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 1, 0, 0x0101, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 2); // TXS parks the frame at $0101.
        DebugInstruction(ref stepper, 5); // PEA leaves the same bytes and restores the known $01FF.
        DebugInstruction(ref stepper, 6); // INC changes the now-live return.
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, 6);
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
    }

    /// <summary>
    ///  Normalizing S after a push does not reclaim a released return byte outside the write span.
    /// </summary>
    [TestMethod]
    public void DebuggerDoesNotReclaimAnUntouchedByteAfterANormalizingPush()
    {
        TestBus bus = new(
        [
            (0x0100, 0), (0x128000, 0x22), (0x128001, 0x00), (0x128002, 0x90), (0x128003, 0x00),
            (0x9000, 0x38), (0x9001, 0xFB), (0x9002, 0x68), (0x9003, 0x68), (0x9004, 0xF4),
            (0x9005, 0x42), (0x9006, 0x42), (0x9007, 0xA2), (0x9008, 0xFF), (0x9009, 0x9A),
            (0x900A, 0x20), (0x900B, 0x00), (0x900C, 0xA0), (0xA000, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0201, 0, 0, 0x12, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 8);
        ulong far = stepper.Calls.Innermost ?? throw new AssertFailedException("No far call was tracked.");
        stepper.Calls.Watch(far);

        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE
        DebugInstruction(ref stepper, 4); // PLA releases the byte at $01FF.
        DebugInstruction(ref stepper, 4); // PLA crosses the seam and reads $0100.
        DebugInstruction(ref stepper, 5); // PEA touches $0100 and $00FF, then normalizes to $01FE.
        DebugInstruction(ref stepper, 2); // LDX #$FF
        DebugInstruction(ref stepper, 2); // TXS leaves the released byte behind S.
        DebugInstruction(ref stepper, 6); // JSR reuses the released location, not the live far slot.
        stepper.Calls.Ending(far).Should().BeNull();
        stepper.Calls.Depth().Should().Be(2);
    }

    /// <summary>
    ///  A pull that resumes a wrapped frame can put a previously released byte back in the return's pull order.
    /// </summary>
    [TestMethod]
    public void DebuggerRestoresOwnershipWhenAPullReactivatesTheFrame()
    {
        TestBus bus = new(
        [
            (0x01FF, 0), (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90), (0x9000, 0x68), (0x9001, 0x9A),
            (0x9002, 0x68), (0x9003, 0xA2), (0x9004, 0x01), (0x9005, 0x9A),
            (0x9006, 0xA9), (0x9007, 0x42), (0x9008, 0x8D), (0x9009, 0x00), (0x900A, 0x01)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0xFE, 0, 0x0101, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 4); // PLA releases the byte at $0100.
        DebugInstruction(ref stepper, 2); // TXS loads S=$01FE.
        DebugInstruction(ref stepper, 4); // PLA returns S to $01FF, putting $0100 back in reach.
        stepper.Calls.IsSuspended(1).Should().BeFalse();
        DebugInstruction(ref stepper, 2); // LDX #$01
        DebugInstruction(ref stepper, 2); // TXS parks the frame.
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 4); // STA overwrites the restored byte.
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Lost);
    }

    /// <summary>
    ///  Normalizing S again preserves a deeper wrapped stack position if the saved return was not reused.
    /// </summary>
    [TestMethod]
    public void DebuggerResumesTheDeeperWrappedPositionAfterASecondLinearPush()
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0xF4), (0x9001, 0xCD), (0x9002, 0xAB), (0x9003, 0x48), (0x9004, 0x9A),
            (0x9005, 0xF4), (0x9006, 0x12), (0x9007, 0x34), (0x9008, 0xA2), (0x9009, 0xFE), (0x900A, 0x9A),
            (0x900B, 0xEE), (0x900C, 0x02), (0x900D, 0x01), (0x900E, 0xA2), (0x900F, 0x01),
            (0x9010, 0x9A), (0x9011, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 1, 0, 0x0103, 0, 0, 0, 0x8000, 0x34, Emulation: true)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 5); // PEA leaves S=$01FF.
        DebugInstruction(ref stepper, 3); // PHA leaves S=$01FE.
        DebugInstruction(ref stepper, 2); // TXS restores S=$0101.
        DebugInstruction(ref stepper, 5); // PEA normalizes to $01FF again.
        DebugInstruction(ref stepper, 2); // LDX #$FE
        DebugInstruction(ref stepper, 2); // TXS resumes the earlier, deeper position.
        DebugInstruction(ref stepper, 6); // INC rewrites a live return address.
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, 2); // LDX #$01
        DebugInstruction(ref stepper, 2); // TXS
        DebugInstruction(ref stepper, 6); // RTS
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
    }

    /// <summary>
    ///  Entering emulation keeps a native return address live when its physical pull addresses do not change.
    /// </summary>
    /// <param name="pushLocal">Whether a local puts native S one byte deeper on the page below the return.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerCarriesALiveNearFrameIntoEmulationAtThePageSeam(bool pushLocal)
    {
        TestBus bus = new(
        [
            (0x01FF, 0x42),
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, pushLocal ? (byte)0x48 : (byte)0xEA),
            (0x9001, 0x38), (0x9002, 0xFB), (0x9003, 0xEE), (0x9004, 0x00), (0x9005, 0x01),
            (0x9006, pushLocal ? (byte)0x68 : (byte)0xEA), (0x9007, 0x60)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0101, 0, 0, 0, 0x8000, 0x24, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);
        cpu.Registers.StackPointer.Should().Be(0x00FF);

        DebugInstruction(ref stepper, pushLocal ? 3 : 2);
        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE preserves the pull distances to $0100 and $0101.
        cpu.Registers.StackPointer.Should().Be(pushLocal ? (ushort)0x01FE : (ushort)0x01FF);
        DebugInstruction(ref stepper, 6); // INC rewrites a live return address.
        stepper.Calls.Ending(identity).Should().BeNull();
        DebugInstruction(ref stepper, pushLocal ? 4 : 2);
        DebugInstruction(ref stepper, 6); // RTS
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Returned);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
    }

    /// <summary>
    ///  A pull spanning two saved addresses returns both frames before abandoning unpopped younger frames.
    /// </summary>
    /// <param name="watchInner">Whether to watch the ending of the younger frame rather than the older one.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DebuggerReturnsBothFramesPoppedByOneInstruction(bool watchInner)
    {
        TestBus bus = new(
        [
            (0x8000, 0x20), (0x8001, 0x00), (0x8002, 0x90),
            (0x9000, 0x1B), (0x9001, 0x20), (0x9002, 0x00), (0x9003, 0xA0),
            (0xA000, 0x9A), (0xA001, 0x40)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x0202, 0x01FE, 0, 0x0200, 0, 0, 0, 0x8000, 0x04, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong outer = stepper.Calls.Innermost ?? throw new AssertFailedException("No outer call was tracked.");
        DebugInstruction(ref stepper, 2); // TCS moves above the outer slot.
        DebugInstruction(ref stepper, 6); // Inner JSR saves a return address above the outer slot.
        ulong inner = stepper.Calls.Innermost ?? throw new AssertFailedException("No inner call was tracked.");
        stepper.Calls.Depth().Should().Be(2);
        ulong watched = watchInner ? inner : outer;
        stepper.Calls.Watch(watched);

        DebugInstruction(ref stepper, 2); // TXS places S below both slots.
        DebugInstruction(ref stepper, 7); // RTI pulls $01FF through $0202.
        cpu.Registers.StackPointer.Should().Be(0x0202);
        cpu.Registers.ProgramCounter.Should().Be(0x0380);
        cpu.Registers.ProgramBank.Should().Be(0x90);
        stepper.Calls.Ending(watched).Should().Be(FrameEnding.Returned);
        stepper.Calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A push into a freed slot cannot make it part of a return address whose remaining bytes are inaccessible.
    /// </summary>
    [TestMethod]
    public void DebuggerDoesNotRestoreAPulledByteOfAnInaccessibleFrame()
    {
        TestBus bus = new(
        [
            (0x128000, 0xEA), (0xFFEA, 0x00), (0xFFEB, 0x90), (0x9000, 0x68), (0x9001, 0x68),
            (0x9002, 0x38), (0x9003, 0xFB), (0x9004, 0xA9), (0x9005, 0x42), (0x9006, 0x48)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0200, 0, 0, 0x12, 0x8000, 0x34, Emulation: false),
            NmiAsserted = true
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        for (int i = 0; i < 8; i++) { stepper.Step().Should().BeFalse(); }
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No native interrupt was tracked.");
        stepper.Calls.Watch(identity);

        DebugInstruction(ref stepper, 4); // PLA pulls P.
        DebugInstruction(ref stepper, 4); // PLA pulls PCL.
        DebugInstruction(ref stepper, 2); // SEC
        DebugInstruction(ref stepper, 2); // XCE
        stepper.Calls.IsSuspended(1).Should().BeTrue();
        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 3); // PHA writes the consumed PCL slot.

        bus.ValueAt(0x01FE).Should().Be(0x42);
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeTrue();
    }

    /// <summary>
    ///  A stack-pointer load can make a previously pulled return byte live again without rewriting it.
    /// </summary>
    [TestMethod]
    public void DebuggerChecksRestoredReturnBytesWhenTheirFrameIsSuspended()
    {
        TestBus bus = new(
        [
            (0x128000, 0x20), (0x128001, 0x00), (0x128002, 0x90), (0x129000, 0x68), (0x129001, 0x9A),
            (0x129002, 0xA2), (0x129003, 0x00), (0x129004, 0x03), (0x129005, 0x9A),
            (0x129006, 0xA9), (0x129007, 0x42), (0x129008, 0x8D), (0x129009, 0xFF), (0x12900A, 0x01)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0x01FE, 0, 0x0200, 0, 0, 0x12, 0x8000, 0x20, Emulation: false)
        };

        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        DebugInstruction(ref stepper, 6);
        ulong identity = stepper.Calls.Innermost ?? throw new AssertFailedException("No near call was tracked.");
        stepper.Calls.Watch(identity);
        DebugInstruction(ref stepper, 4); // PLA
        DebugInstruction(ref stepper, 2); // Restore the original S.
        DebugInstruction(ref stepper, 3); // Load the other stack pointer.
        DebugInstruction(ref stepper, 2); // Switch stacks.
        stepper.Calls.Ending(identity).Should().BeNull();
        stepper.Calls.IsSuspended(1).Should().BeTrue();

        DebugInstruction(ref stepper, 2); // LDA #$42
        DebugInstruction(ref stepper, 4); // Overwrite the restored PCL on the parked stack.
        stepper.Calls.Ending(identity).Should().Be(FrameEnding.Lost);
    }

    /// <summary>
    ///  A wait on the first fetch at an interrupt handler is not another interrupt sequence.
    /// </summary>
    [TestMethod]
    public void DebuggerDoesNotRepeatInterruptEntryForAHeldHandlerFetch()
    {
        TestBus bus = new([(0, 0xEA), (0xFFFA, 0x34), (0xFFFB, 0x12), (0x1234, 0xEA)]);
        W65C816Processor<TestBus> cpu = new(bus) { NmiAsserted = true };
        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);
        for (int i = 0; i < 7; i++) { stepper.Step().Should().BeFalse(); }
        cpu.NmiAsserted = false;
        stepper.IsInstructionBoundary.Should().BeTrue();
        stepper.Calls.Depth().Should().Be(1);

        bus.NextWait = 2;
        stepper.Step().Should().BeFalse();
        stepper.IsInstructionBoundary.Should().BeFalse();
        stepper.IsTakingInterrupt.Should().BeFalse();
        stepper.InInstruction.Should().BeFalse();
        stepper.Step().Should().BeFalse();
        DebugInstruction(ref stepper, 2);
        stepper.Calls.Depth().Should().Be(1);
    }

    /// <summary>
    ///  The debugger treats WAI as idle, not as a stoppable instruction boundary while the CPU waits.
    /// </summary>
    [TestMethod]
    public void DebuggerDoesNotExposeAWaitingWaiAsABreakpointBoundary()
    {
        TestBus bus = new([(0, 0xCB), (1, 0xEA)]);
        W65C816Processor<TestBus> cpu = new(bus);
        W65C816Stepper<DebuggerCore> stepper = new(new(cpu), bus.ValueAt);

        stepper.Step().Should().BeTrue();
        stepper.Step().Should().BeFalse();
        stepper.IsWaiting.Should().BeTrue();
        stepper.IsInstructionBoundary.Should().BeFalse();
        stepper.InInstruction.Should().BeFalse();
        stepper.Step().Should().BeFalse();

        cpu.IrqAsserted = true;
        stepper.Step().Should().BeFalse();
        stepper.Step().Should().BeFalse();
        cpu.Ready = false;
        stepper.Step().Should().BeFalse();
        stepper.InInstruction.Should().BeFalse("the held clock finishes waking rather than executing an opcode");
        stepper.IsInstructionBoundary.Should().BeFalse();
        cpu.Ready = true;
        stepper.Step().Should().BeFalse();
        stepper.IsInstructionBoundary.Should().BeTrue();
        stepper.IsWaiting.Should().BeFalse();
        DebugInstruction(ref stepper, 2);
    }

    private static void DebugInstruction(ref W65C816Stepper<DebuggerCore> stepper, int clocks)
    {
        stepper.Step().Should().BeTrue();
        for (int i = 1; i < clocks; i++) { stepper.Step().Should().BeFalse(); }
        stepper.IsInstructionBoundary.Should().BeTrue();
    }
}
