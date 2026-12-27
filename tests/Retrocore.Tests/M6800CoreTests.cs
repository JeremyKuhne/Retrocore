// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Isa;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  MC6800 execution and architectural boundary tests.
/// </summary>
[TestClass]
public class M6800CoreTests
{
    /// <summary>
    ///  Every documented encoding runs for its documented nominal duration.
    /// </summary>
    [TestMethod]
    public void EveryDocumentedOpcodeRetiresAtItsNominalCycleCount()
    {
        foreach (IsaEncoding encoding in M6800Isa.InstructionSet.Encodings)
        {
            M6800Processor<RamBus> cpu = Create(encoding.OpcodeByte(0), 0x20, 0x00);
            cpu.Registers = new() { S = 0x4000, X = 0x5000, A = 0x42, B = 0x81 };
            ProcessorExecutionResult result = cpu.StepInstruction();

            result.Cycles.Should().Be(encoding.Cycles, $"opcode ${encoding.OpcodeByte(0):X2}");
            result.Stop.Should().Be(encoding.OpcodeByte(0) == 0x3E ? StepStop.Waiting : StepStop.InstructionRetired);
            cpu.IsInstructionBoundary.Should().BeTrue();
        }
    }

    /// <summary>
    ///  The processor rejects an undefined encoding rather than inventing its behavior.
    /// </summary>
    [TestMethod]
    public void UndefinedOpcodeIsRejected()
    {
        M6800Processor<RamBus> cpu = Create(0x00);
        Action fetch = cpu.StepCycle;
        fetch.Should().Throw<InvalidOperationException>().WithMessage("*$00*$0000*");
    }

    /// <summary>
    ///  Addition, subtraction and decimal adjust distinguish half carry, borrow and signed overflow.
    /// </summary>
    [TestMethod]
    public void ArithmeticAndDecimalAdjustSetFlags()
    {
        M6800Processor<RamBus> cpu = Create(0x86, 0x7F, 0x8B, 0x01, 0x80, 0x01, 0x86, 0x09, 0x8B, 0x09, 0x19);
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.Registers.A.Should().Be(0x80);
        (cpu.Registers.CC & 0x2F).Should().Be(0x2A);

        cpu.StepInstruction();
        cpu.Registers.A.Should().Be(0x7F);
        (cpu.Registers.CC & 0x0F).Should().Be(0x02);

        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.StepInstruction();
        cpu.Registers.A.Should().Be(0x18);
        (cpu.Registers.CC & 0x0D).Should().Be(0);
    }

    /// <summary>
    ///  All byte operands and carry inputs produce the mathematical result and the documented arithmetic flags.
    /// </summary>
    [TestMethod]
    public void ArithmeticExhaustsOperandsAndCarry()
    {
        M6800Processor<RamBus> cpu = Create(0, 0);
        M6800Snapshot baseline = cpu.CaptureState();
        foreach (byte opcode in (byte[])[0x8B, 0x89, 0x80, 0x82])
        {
            bool addition = opcode is 0x8B or 0x89;
            bool usesCarry = opcode is 0x89 or 0x82;
            for (int left = 0; left < 256; left++)
            {
                for (int right = 0; right < 256; right++)
                {
                    for (int inputCarry = 0; inputCarry <= 1; inputCarry++)
                    {
                        int carry = usesCarry ? inputCarry : 0;
                        int arithmetic = addition ? left + right + carry : left - right - carry;
                        int signedLeft = left < 128 ? left : left - 256;
                        int signedRight = right < 128 ? right : right - 256;
                        int signed = addition ? signedLeft + signedRight + carry : signedLeft - signedRight - carry;
                        int result = arithmetic & 255;
                        bool carryOut = addition ? arithmetic > 255 : arithmetic < 0;
                        int flags = (result == 0 ? 4 : 0)
                            | (result >= 128 ? 8 : 0)
                            | (signed is < -128 or > 127 ? 2 : 0)
                            | (carryOut ? 1 : 0);

                        bool half = addition ? (left & 15) + (right & 15) + carry > 15 : true;
                        flags |= half ? 0x20 : 0;
                        cpu.RestoreState(baseline);
                        cpu.Bus.Memory[0] = opcode;
                        cpu.Bus.Memory[1] = (byte)right;
                        cpu.Registers = new() { A = (byte)left, CC = (byte)(0x20 | inputCarry) };
                        cpu.StepInstruction();
                        if (cpu.Registers.A != result || (cpu.Registers.CC & 0x2F) != flags)
                        {
                            Assert.Fail($"${opcode:X2}: ${left:X2}, ${right:X2}, C={inputCarry}: "
                                + $"A=${cpu.Registers.A:X2}, CC=${cpu.Registers.CC:X2}; expected ${result:X2}, ${flags:X2}.");
                        }
                    }
                }
            }
        }
    }

    /// <summary>
    ///  DAA corrects every pair of valid two-digit packed decimal additions.
    /// </summary>
    [TestMethod]
    public void DecimalAdjustExhaustsValidPackedDecimalAdditions()
    {
        M6800Processor<RamBus> cpu = Create(0x8B, 0, 0x19);
        M6800Snapshot baseline = cpu.CaptureState();
        for (int left = 0; left < 100; left++)
        {
            for (int right = 0; right < 100; right++)
            {
                cpu.RestoreState(baseline);
                cpu.Registers = new() { A = Packed(left) };
                cpu.Bus.Memory[1] = Packed(right);
                cpu.StepInstruction();
                cpu.StepInstruction();
                int sum = left + right;
                if (cpu.Registers.A != Packed(sum % 100) || ((cpu.Registers.CC & 1) != 0) != (sum >= 100))
                {
                    Assert.Fail($"BCD {left} + {right}: A=${cpu.Registers.A:X2}, CC=${cpu.Registers.CC:X2}.");
                }
            }
        }

        static byte Packed(int value) => (byte)(((value / 10) << 4) | (value % 10));
    }

    /// <summary>
    ///  The original 6800's CPX derives N and V from the high-byte comparison without the low byte's borrow.
    /// </summary>
    [TestMethod]
    public void CompareIndexUsesOriginal6800Flags()
    {
        M6800Processor<RamBus> cpu = Create(0x8C, 0x00, 0x01);
        cpu.Registers = new() { X = 0, CC = 1 };
        cpu.StepInstruction();
        (cpu.Registers.CC & 0x0F).Should().Be(0x01);
        cpu.Registers.X.Should().Be(0);
    }

    /// <summary>
    ///  Indexed displacements are unsigned, and word transfers wrap across the end of the address space.
    /// </summary>
    [TestMethod]
    public void IndexedAddressAndBigEndianWordTransfersWrap()
    {
        M6800Processor<RamBus> cpu = Create(0xA6, 0xFF, 0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF);
        cpu.Registers = new() { X = 0xFF80 };
        cpu.Bus.Memory[0x007F] = 0xA5;
        cpu.Bus.Memory[0xFFFF] = 0x12;
        cpu.Bus.Memory[0x0000] = 0x34;
        // The wrapped word uses address zero, so start past the opcode stored there.
        cpu.Bus.Memory[0x0100] = 0xA6;
        cpu.Bus.Memory[0x0101] = 0xFF;
        cpu.Bus.Memory[0x0102] = 0xFE;
        cpu.Bus.Memory[0x0103] = 0xFF;
        cpu.Bus.Memory[0x0104] = 0xFF;
        cpu.Bus.Memory[0x0105] = 0xFF;
        cpu.Bus.Memory[0x0106] = 0xFF;
        cpu.Bus.Memory[0x0107] = 0xFF;
        cpu.Registers = new() { X = 0xFF80, PC = 0x0100 };

        cpu.StepInstruction();
        cpu.Registers.A.Should().Be(0xA5);
        cpu.StepInstruction();
        cpu.Registers.X.Should().Be(0x1234);
        cpu.StepInstruction();
        cpu.Bus.Memory[0xFFFF].Should().Be(0x12);
        cpu.Bus.Memory[0x0000].Should().Be(0x34);
    }

    /// <summary>
    ///  BSR saves the address after its operand; RTS pulls the high byte before the low byte.
    /// </summary>
    [TestMethod]
    public void SubroutineStackOrderAndReturn()
    {
        M6800Processor<RamBus> cpu = Create(0x8D, 0x02, 0x01, 0x01, 0x39);
        cpu.Registers = new() { S = 0x2000 };
        cpu.StepInstruction().Cycles.Should().Be(8);
        cpu.Registers.PC.Should().Be(4);
        cpu.Registers.S.Should().Be(0x1FFE);
        cpu.Bus.Memory[0x2000].Should().Be(2);
        cpu.Bus.Memory[0x1FFF].Should().Be(0);
        cpu.StepInstruction().Cycles.Should().Be(5);
        cpu.Registers.PC.Should().Be(2);
        cpu.Registers.S.Should().Be(0x2000);
    }

    /// <summary>
    ///  WAI saves the complete state once. An IRQ wakes it without saving a second frame; RTI restores it.
    /// </summary>
    [TestMethod]
    public void WaitPrestacksAndInterruptReturns()
    {
        M6800Processor<RamBus> cpu = Create(0x3E, 0x01);
        cpu.Registers = new() { A = 0x12, B = 0x34, X = 0x5678, S = 0x2000, CC = 0x21 };
        cpu.Bus.Memory[0xFFF8] = 0x10;
        cpu.Bus.Memory[0xFFF9] = 0x00;
        cpu.Bus.Memory[0x1000] = 0x3B;

        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.Registers.S.Should().Be(0x1FF9);
        cpu.Bus.Memory.AsSpan(0x1FFA, 7).ToArray().Should().Equal(0xE1, 0x34, 0x12, 0x56, 0x78, 0x00, 0x01);
        cpu.StepInstruction().Cycles.Should().Be(0);
        cpu.Signals = M6800Signals.InterruptRequest;
        ProcessorExecutionResult interrupt = cpu.StepInstruction();
        interrupt.Stop.Should().Be(StepStop.InterruptEntered);
        interrupt.Cycles.Should().Be(4);
        cpu.Registers.S.Should().Be(0x1FF9);
        cpu.Signals = M6800Signals.None;
        cpu.StepInstruction().Cycles.Should().Be(10);
        cpu.Registers.Should().BeEquivalentTo(new M6800Registers
        {
            A = 0x12, B = 0x34, X = 0x5678, S = 0x2000, PC = 1, CC = 0xE1
        });
    }

    /// <summary>
    ///  NMI wins over IRQ and a continuously asserted NMI does not retrigger.
    /// </summary>
    [TestMethod]
    public void NmiHasPriorityAndIsEdgeTriggered()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Registers = new() { S = 0x2000 };
        cpu.Bus.Memory[0xFFFC] = 0x10;
        cpu.Bus.Memory[0xFFFD] = 0x00;
        cpu.Bus.Memory[0x1000] = 0x01;
        cpu.Signals = M6800Signals.NonMaskableInterrupt | M6800Signals.InterruptRequest;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x1000);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.PC.Should().Be(0x1001);
    }

    /// <summary>
    ///  An IRQ masked until CLI is taken after the following instruction, not before it.
    /// </summary>
    [TestMethod]
    public void CliDefersPendingIrqByOneInstruction()
    {
        M6800Processor<RamBus> cpu = Create(0x0E, 0x01, 0x01);
        cpu.Registers = new() { S = 0x2000, CC = 0x10 };
        cpu.Bus.Memory[0xFFF8] = 0x20;
        cpu.Bus.Memory[0xFFF9] = 0x00;
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.PC.Should().Be(2);
        ProcessorExecutionResult irq = cpu.StepInstruction();
        irq.Stop.Should().Be(StepStop.InterruptEntered);
        irq.Cycles.Should().Be(12);
        cpu.Registers.PC.Should().Be(0x2000);
        cpu.Bus.Memory[0x2000].Should().Be(2);
    }

    /// <summary>
    ///  TAP defers a pending IRQ only when it clears a previously set interrupt mask.
    /// </summary>
    [TestMethod]
    public void TapDefersPendingIrqOnlyWhenItClearsMask()
    {
        M6800Processor<RamBus> cpu = Create(0x06, 0x01, 0x01);
        cpu.Registers = new() { A = 0, S = 0x2000, CC = 0xD0 };
        cpu.Bus.Memory[0xFFF8] = 0x20;
        cpu.Bus.Memory[0xFFF9] = 0x00;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepCycle();

        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  TAP accepts a pending IRQ at the next boundary when the interrupt mask was already clear.
    /// </summary>
    [TestMethod]
    public void TapDoesNotDeferPendingIrqWhenMaskWasAlreadyClear()
    {
        M6800Processor<RamBus> cpu = Create(0x06, 0x01, 0x01);
        cpu.Registers = new() { A = 0, S = 0x2000, CC = 0xC0 };
        cpu.Bus.Memory[0xFFF8] = 0x20;
        cpu.Bus.Memory[0xFFF9] = 0x00;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepCycle();

        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  An unmasked IRQ sampled while HALT is asserted remains pending after the line is released.
    /// </summary>
    [TestMethod]
    public void HaltLatchesIrqUntilRelease()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Registers = new() { S = 0x2000 };
        cpu.Bus.Memory[0xFFF8] = 0x30;
        cpu.Signals = M6800Signals.Halt | M6800Signals.InterruptRequest;
        cpu.Run(2);
        cpu.Signals = M6800Signals.Halt;
        cpu.StepCycle();
        M6800Snapshot halted = cpu.CaptureState();

        cpu.Signals = M6800Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x3000);
        cpu.RestoreState(halted);
        cpu.Signals = M6800Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x3000);
    }

    /// <summary>
    ///  HALT finishes an in-flight instruction, and releasing it for one clock allows one more instruction.
    /// </summary>
    [TestMethod]
    public void HaltStopsAtAnInstructionBoundary()
    {
        M6800Processor<RamBus> cpu = Create(0xB6, 0x12, 0x34, 0x01, 0x01);
        cpu.Bus.Memory[0x1234] = 0xA5;
        cpu.IsHeld.Should().BeFalse();
        cpu.StepCycle();
        cpu.Signals = M6800Signals.Halt;
        cpu.IsHeld.Should().BeFalse();
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.A.Should().Be(0xA5);
        cpu.Registers.PC.Should().Be(3);
        cpu.IsHeld.Should().BeTrue();
        M6800Snapshot held = cpu.CaptureState();
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.IsHeld.Should().BeTrue();

        cpu.Signals = M6800Signals.None;
        cpu.IsHeld.Should().BeFalse();
        cpu.RestoreState(held);
        cpu.IsHeld.Should().BeTrue();
        cpu.Signals = M6800Signals.None;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.Halt;
        cpu.IsHeld.Should().BeFalse();
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.PC.Should().Be(4);
        cpu.IsHeld.Should().BeTrue();
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
    }

    /// <summary>
    ///  A signal asserted by the final write arrives too late for that instruction's recognition point.
    /// </summary>
    /// <param name="signal">The input line to assert.</param>
    [TestMethod]
    [DataRow(M6800Signals.Halt)]
    [DataRow(M6800Signals.InterruptRequest)]
    [DataRow(M6800Signals.NonMaskableInterrupt)]
    public void SignalsAssertedByTheFinalBusAccessWaitForTheNextInstruction(M6800Signals signal)
    {
        RecordingBus<ushort, byte> bus = new();
        bus.Memory[0] = 0x97;
        bus.Memory[1] = 0x20;
        bus.Memory[2] = 0x08;
        bus.Memory[0xFFF8] = 0x10;
        bus.Memory[0xFFFC] = 0x10;
        M6800Processor<RecordingBus<ushort, byte>> cpu = new(bus) { Registers = new() { S = 0x2000, CC = 0 } };
        bus.WriteCallback = (_, _) => cpu.Signals = signal;

        cpu.StepInstruction().Cycles.Should().Be(4);
        if (signal == M6800Signals.Halt) { cpu.IsHeld.Should().BeFalse(); }
        cpu.StepInstruction().Cycles.Should().Be(4);
        cpu.Registers.X.Should().Be(1);
        if (signal == M6800Signals.Halt)
        {
            cpu.IsHeld.Should().BeTrue();
            cpu.StepCycle();
            cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        }
        else
        {
            cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
            cpu.Registers.PC.Should().Be(0x1000);
        }
    }

    /// <summary>
    ///  A snapshot at an instruction boundary preserves the already-sampled input lines.
    /// </summary>
    [TestMethod]
    public void SnapshotPreservesTheRecognitionPoint()
    {
        RecordingBus<ushort, byte> bus = new();
        bus.Memory[0] = 0x97;
        bus.Memory[1] = 0x20;
        bus.Memory[2] = 0x08;
        M6800Processor<RecordingBus<ushort, byte>> cpu = new(bus) { Registers = new() { S = 0x2000, CC = 0 } };
        bus.WriteCallback = (_, _) => cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepInstruction();
        M6800Snapshot snapshot = cpu.CaptureState();

        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.X.Should().Be(1);
        cpu.RestoreState(snapshot);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.X.Should().Be(1);
    }

    /// <summary>
    ///  IRQ sampled before the final cycle remains accepted if the line drops before interrupt entry.
    /// </summary>
    [TestMethod]
    public void IrqSampledBeforeTheFinalCycleIsAccepted()
    {
        M6800Processor<RamBus> cpu = Create(0x97, 0x20, 0x08);
        cpu.Registers = new() { S = 0x2000, CC = 0 };
        cpu.Bus.Memory[0xFFF8] = 0x10;
        cpu.Run(3);
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x1000);
        cpu.Registers.X.Should().Be(0);
    }

    /// <summary>
    ///  Interrupt entry performs the documented discarded fetch at the interrupted program counter.
    /// </summary>
    [TestMethod]
    public void InterruptEntryReadsTheNextInstruction()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Registers = new() { PC = 0x1234, S = 0x2000, CC = 0 };
        cpu.Bus.Memory[0x1234] = 0x01;
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.Read);
        cpu.LastCycle.Address.Should().Be(0x1234);
        cpu.Registers.PC.Should().Be(0x1234);
    }

    /// <summary>
    ///  A halted WAI wakes for a latched IRQ without stacking a second interrupt frame.
    /// </summary>
    [TestMethod]
    public void HaltedWaitWakesForLatchedIrq()
    {
        M6800Processor<RamBus> cpu = Create(0x3E, 0x01);
        cpu.Registers = new() { S = 0x2000 };
        cpu.Bus.Memory[0xFFF8] = 0x30;
        cpu.StepInstruction().Stop.Should().Be(StepStop.Waiting);
        cpu.Signals = M6800Signals.Halt | M6800Signals.InterruptRequest;
        cpu.IsHeld.Should().BeTrue();
        cpu.StepCycle();
        cpu.Signals = M6800Signals.None;
        cpu.IsHeld.Should().BeFalse();

        ProcessorExecutionResult irq = cpu.StepInstruction();
        irq.Stop.Should().Be(StepStop.InterruptEntered);
        irq.Cycles.Should().Be(4);
        cpu.Registers.PC.Should().Be(0x3000);
        cpu.Registers.S.Should().Be(0x1FF9);
    }

    /// <summary>
    ///  An IRQ recognized on WAI's final cycle wakes it even if the request drops before the next clock.
    /// </summary>
    [TestMethod]
    public void WaitAcceptsIrqSampledBeforeItsFinalCycle()
    {
        M6800Processor<RamBus> cpu = Create(0x3E, 0x01);
        cpu.Registers = new() { S = 0x2000, CC = 0 };
        cpu.Bus.Memory[0xFFF8] = 0x30;
        cpu.Run(8);
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.None;

        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x3000);
        cpu.Registers.S.Should().Be(0x1FF9);
    }

    /// <summary>
    ///  A masked IRQ pulse during HALT is not delivered later when software clears the mask.
    /// </summary>
    [TestMethod]
    public void HaltDoesNotLatchMaskedIrq()
    {
        M6800Processor<RamBus> cpu = Create(0x0E, 0x01, 0x01);
        cpu.Registers = new() { S = 0x2000, CC = 0x10 };
        cpu.Signals = M6800Signals.Halt | M6800Signals.InterruptRequest;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.None;

        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.PC.Should().Be(3);
    }

    /// <summary>
    ///  RESET clears an IRQ retained from a prior HALT.
    /// </summary>
    [TestMethod]
    public void ResetClearsHaltedIrq()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Registers = new() { S = 0x2000 };
        cpu.Bus.Memory[0xFFFE] = 0x30;
        cpu.Bus.Memory[0x3000] = 0x01;
        cpu.Signals = M6800Signals.Halt | M6800Signals.InterruptRequest;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.Reset;
        cpu.Run(3);
        cpu.Signals = M6800Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        M6800Registers registers = cpu.Registers;
        registers.CC = 0;
        cpu.Registers = registers;

        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.PC.Should().Be(0x3001);
    }

    /// <summary>
    ///  NMI takes priority over an IRQ latched while halted; RTI leaves the IRQ pending.
    /// </summary>
    [TestMethod]
    public void HaltedIrqRemainsPendingAfterNmi()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Registers = new() { S = 0x2000 };
        cpu.Bus.Memory[0xFFF8] = 0x30;
        cpu.Bus.Memory[0xFFFC] = 0x10;
        cpu.Bus.Memory[0x1000] = 0x3B;
        cpu.Signals = M6800Signals.Halt | M6800Signals.InterruptRequest | M6800Signals.NonMaskableInterrupt;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.None;

        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x1000);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x3000);
    }

    /// <summary>
    ///  An IRQ that disappears during an ordinary instruction is not retained like a halted IRQ.
    /// </summary>
    [TestMethod]
    public void RunningIrqRemainsLevelSensitive()
    {
        M6800Processor<RamBus> cpu = Create(0xB6, 0x10, 0x00, 0x01);
        cpu.Registers = new() { S = 0x2000 };
        cpu.StepCycle();
        cpu.Signals = M6800Signals.InterruptRequest;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.None;
        cpu.Run(2);
        cpu.StepInstruction().Stop.Should().Be(StepStop.InstructionRetired);
        cpu.Registers.PC.Should().Be(4);
    }

    /// <summary>
    ///  RESET abandons an instruction, holds the vector until release, and reads the vector high byte first.
    /// </summary>
    [TestMethod]
    public void ResetHoldsBeforeReadingVector()
    {
        M6800Processor<RamBus> cpu = Create(0xB6, 0x12, 0x34);
        cpu.Bus.Memory[0xFFFE] = 0x56;
        cpu.Bus.Memory[0xFFFF] = 0x78;
        cpu.StepCycle();
        cpu.Signals = M6800Signals.Reset;
        cpu.Run(10);
        cpu.IsResetting.Should().BeTrue();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.Signals = M6800Signals.None;
        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(0xFFFE);
        cpu.LastCycle.Operation.Should().Be(BusOperation.Read);
        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(0xFFFF);
        cpu.Registers.PC.Should().Be(0x5678);
        cpu.IsInstructionBoundary.Should().BeTrue();
        (cpu.Registers.CC & 0x10).Should().Be(0x10);
    }

    /// <summary>
    ///  A three-clock warm RESET can fetch the vector as soon as the line is released.
    /// </summary>
    [TestMethod]
    public void WarmResetAcceptsThreeClockPulse()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Bus.Memory[0xFFFE] = 0x12;
        cpu.Bus.Memory[0xFFFF] = 0x34;
        cpu.StepInstruction();
        cpu.Signals = M6800Signals.Reset;
        cpu.Run(3);
        cpu.Signals = M6800Signals.None;
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.Read);
        cpu.LastCycle.Address.Should().Be(0xFFFE);
        cpu.StepCycle();
        cpu.Registers.PC.Should().Be(0x1234);
    }

    /// <summary>
    ///  RESET does not fetch its vector until HALT is released, even after RESET itself is released.
    /// </summary>
    [TestMethod]
    public void ResetWaitsForHaltBeforeFetchingVector()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        cpu.Signals = M6800Signals.Reset | M6800Signals.Halt;
        cpu.IsHeld.Should().BeFalse();
        cpu.Run(10);
        cpu.Signals = M6800Signals.Halt;
        cpu.IsHeld.Should().BeFalse();
        cpu.Run(3);
        cpu.IsResetting.Should().BeTrue();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.Bus.Memory[0xFFFE] = 0x56;
        cpu.Bus.Memory[0xFFFF] = 0x78;
        cpu.Signals = M6800Signals.None;
        cpu.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        cpu.Registers.PC.Should().Be(0x5678);
    }

    /// <summary>
    ///  SWI stacks the pre-interrupt condition codes and RTI restores the original machine state.
    /// </summary>
    [TestMethod]
    public void SoftwareInterruptStacksBeforeMaskingIrq()
    {
        M6800Processor<RamBus> cpu = Create(0x3F);
        cpu.Registers = new() { A = 0x12, B = 0x34, X = 0x5678, S = 0x2000, CC = 0x01 };
        cpu.Bus.Memory[0xFFFA] = 0x10;
        cpu.Bus.Memory[0xFFFB] = 0x00;
        cpu.Bus.Memory[0x1000] = 0x3B;
        cpu.StepInstruction().Cycles.Should().Be(12);
        cpu.Registers.PC.Should().Be(0x1000);
        cpu.Bus.Memory.AsSpan(0x1FFA, 7).ToArray().Should().Equal(0xC1, 0x34, 0x12, 0x56, 0x78, 0x00, 0x01);
        (cpu.Registers.CC & 0x10).Should().Be(0x10);
        cpu.StepInstruction().Cycles.Should().Be(10);
        cpu.Registers.Should().BeEquivalentTo(new M6800Registers
        {
            A = 0x12, B = 0x34, X = 0x5678, S = 0x2000, PC = 1, CC = 0xC1
        });
    }

    /// <summary>
    ///  Each clock issues at most one bus access, and a word store transfers its high byte before its low byte.
    /// </summary>
    [TestMethod]
    public void BusAccessesAreSingleAndBigEndian()
    {
        RecordingBus<ushort, byte> bus = new();
        bus.Memory[0] = 0xFF;
        bus.Memory[1] = 0x12;
        bus.Memory[2] = 0x34;
        M6800Processor<RecordingBus<ushort, byte>> cpu = new(bus) { Registers = new() { X = 0xABCD } };
        for (int cycle = 0; cycle < 6; cycle++)
        {
            int before = bus.Accesses.Count;
            cpu.StepCycle();
            (bus.Accesses.Count - before).Should().BeLessThanOrEqualTo(1);
        }

        bus.Accesses.Select(access => (access.Address, access.Operation)).Should().Equal(
            (0, BusOperation.Read), (1, BusOperation.Read), (2, BusOperation.Read),
            (0x1234, BusOperation.Write), (0x1235, BusOperation.Write));

        bus.Memory[0x1234].Should().Be(0xAB);
        bus.Memory[0x1235].Should().Be(0xCD);
    }

    /// <summary>
    ///  Every cycle has the address Motorola's Table 8 gives (<i>MC6800 Microcomputer System Design Data</i>, 1976, pages 35
    ///  to 38), and uses the bus where VMA is high. The program is at 0, X is $12F0 and the stack pointer $2000.
    /// </summary>
    /// <param name="program">The instruction's bytes, in hexadecimal.</param>
    /// <param name="expected">Each cycle's address, after a minus sign where VMA is low.</param>
    [TestMethod]
    [DataRow("9740", "0000 0001 -0040 0040", DisplayName = "STAA direct")]
    [DataRow("DF40", "0000 0001 -0040 0040 0041", DisplayName = "STX direct")]
    [DataRow("6E20", "0000 0001 -12F0 -1210", DisplayName = "JMP indexed")]
    [DataRow("A620", "0000 0001 -12F0 -1210 1310", DisplayName = "LDAA indexed")]
    [DataRow("EE20", "0000 0001 -12F0 -1210 1310 1311", DisplayName = "LDX indexed")]
    [DataRow("A720", "0000 0001 -12F0 -1210 -1310 1310", DisplayName = "STAA indexed")]
    [DataRow("6C20", "0000 0001 -12F0 -1210 1310 -1310 1310", DisplayName = "INC indexed")]
    [DataRow("6D20", "0000 0001 -12F0 -1210 1310 -1310 -1310", DisplayName = "TST indexed")]
    [DataRow("EF20", "0000 0001 -12F0 -1210 -1310 1310 1311", DisplayName = "STX indexed")]
    [DataRow("AD20", "0000 0001 -12F0 2000 1FFF -1FFE -12F0 -1210", DisplayName = "JSR indexed")]
    [DataRow("B73456", "0000 0001 0002 -3456 3456", DisplayName = "STAA extended")]
    [DataRow("7C3456", "0000 0001 0002 3456 -3456 3456", DisplayName = "INC extended")]
    [DataRow("FF3456", "0000 0001 0002 -3456 3456 3457", DisplayName = "STX extended")]
    [DataRow("BD3456", "0000 0001 0002 3456 2000 1FFF -1FFE -0002 0002", DisplayName = "JSR extended")]
    [DataRow("08", "0000 0001 -12F0 -12F1", DisplayName = "INX")]
    [DataRow("34", "0000 0001 -2000 -1FFF", DisplayName = "DES")]
    [DataRow("36", "0000 0001 2000 -1FFF", DisplayName = "PSHA")]
    [DataRow("32", "0000 0001 -2000 2001", DisplayName = "PULA")]
    [DataRow("30", "0000 0001 -2000 -2001", DisplayName = "TSX")]
    [DataRow("35", "0000 0001 -12F0 -12EF", DisplayName = "TXS")]
    [DataRow("39", "0000 0001 -2000 2001 2002", DisplayName = "RTS")]
    [DataRow("3B", "0000 0001 -2000 2001 2002 2003 2004 2005 2006 2007", DisplayName = "RTI")]
    [DataRow("3F", "0000 0001 2000 1FFF 1FFE 1FFD 1FFC 1FFB 1FFA -1FF9 FFFA FFFB", DisplayName = "SWI")]
    [DataRow("2020", "0000 0001 -0002 -0022", DisplayName = "BRA")]
    [DataRow("2720", "0000 0001 -0002 -0022", DisplayName = "BEQ, not taken")]
    [DataRow("8D20", "0000 0001 -0002 2000 1FFF -1FFE -0002 -0022", DisplayName = "BSR")]
    public void EachCycleHasTheAddressInMotorolasTable(string program, string expected)
    {
        RecordingBus<ushort, byte> bus = new();
        Convert.FromHexString(program).CopyTo(bus.Memory, 0);
        M6800Processor<RecordingBus<ushort, byte>> cpu = new(bus) { Registers = new() { X = 0x12F0, S = 0x2000 } };
        List<string> found = [];
        do
        {
            int before = bus.Accesses.Count;
            cpu.StepCycle();
            found.Add($"{(bus.Accesses.Count == before ? "-" : "")}{cpu.BusAddress:X4}");
        }
        while (!cpu.IsInstructionBoundary);

        string.Join(' ', found).Should().Be(expected);

        ushort last = cpu.BusAddress;
        cpu.Registers = new() { X = 0x4444, S = 0x5555, PC = 0x6666 };
        cpu.BusAddress.Should().Be(last, "setting the registers doesn't change the cycle that ran");
    }

    /// <summary>
    ///  VMA-valid dummy reads and stack writes occur on the cycles documented for each instruction family.
    /// </summary>
    [TestMethod]
    public void DocumentedInstructionBusCyclesIncludeDummyReads()
    {
        Trace(2, 0x01).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001));

        Trace(4, 0x36).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001),
            (BusOperation.Write, 0x2000), (BusOperation.None, 0x0000));

        Trace(5, 0x39).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001),
            (BusOperation.None, 0x0000), (BusOperation.Read, 0x2001), (BusOperation.Read, 0x2002));

        Trace(8, 0x8D, 0x04).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001), (BusOperation.None, 0x0000),
            (BusOperation.Write, 0x2000), (BusOperation.Write, 0x1FFF),
            (BusOperation.None, 0x0000), (BusOperation.None, 0x0000), (BusOperation.None, 0x0000));

        Trace(8, 0xAD, 0x04).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001), (BusOperation.None, 0x0000),
            (BusOperation.Write, 0x2000), (BusOperation.Write, 0x1FFF),
            (BusOperation.None, 0x0000), (BusOperation.None, 0x0000), (BusOperation.None, 0x0000));

        Trace(9, 0xBD, 0x30, 0x04).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001), (BusOperation.Read, 0x0002),
            (BusOperation.Read, 0x3004), (BusOperation.Write, 0x2000), (BusOperation.Write, 0x1FFF),
            (BusOperation.None, 0x0000), (BusOperation.None, 0x0000), (BusOperation.Read, 0x0002));

        Trace(12, 0x3F).Should().Equal(
            (BusOperation.Read, 0x0000), (BusOperation.Read, 0x0001),
            (BusOperation.Write, 0x2000), (BusOperation.Write, 0x1FFF), (BusOperation.Write, 0x1FFE),
            (BusOperation.Write, 0x1FFD), (BusOperation.Write, 0x1FFC), (BusOperation.Write, 0x1FFB),
            (BusOperation.Write, 0x1FFA), (BusOperation.None, 0x0000),
            (BusOperation.Read, 0xFFFA), (BusOperation.Read, 0xFFFB));
    }

    /// <summary>
    ///  An extended JSR uses the low address byte fetched after stacking, even when a stack write changed it.
    /// </summary>
    [TestMethod]
    public void ExtendedJsrRefetchesItsLowAddressByte()
    {
        M6800Processor<RamBus> cpu = Create(0xBD, 0x30, 0x04);
        cpu.Registers = new() { S = 0x0002 };
        cpu.StepInstruction().Cycles.Should().Be(9);
        cpu.Bus.Memory[2].Should().Be(3);
        cpu.Registers.PC.Should().Be(0x3003);
    }

    /// <summary>
    ///  A mid-instruction snapshot replays the remaining accesses and architectural state.
    /// </summary>
    [TestMethod]
    public void SnapshotRestoresInFlightExecution()
    {
        M6800Processor<RamBus> cpu = Create(0xB6, 0x12, 0x34);
        cpu.Bus.Memory[0x1234] = 0xA5;
        cpu.StepCycle();
        cpu.StepCycle();
        M6800Snapshot snapshot = cpu.CaptureState();
        cpu.StepInstruction().Cycles.Should().Be(2);
        M6800Registers expected = cpu.Registers;
        cpu.RestoreState(snapshot);
        cpu.StepInstruction().Cycles.Should().Be(2);
        cpu.Registers.Should().BeEquivalentTo(expected);
    }

    /// <summary>
    ///  The shared debugger view exposes MC6800 registers and rejects mid-instruction edits.
    /// </summary>
    [TestMethod]
    public void DebugViewReadsAndWritesRegistersAtBoundaries()
    {
        M6800Processor<RamBus> cpu = Create(0x01);
        ICpuDebugView view = cpu;
        view.InstructionSet.Should().BeSameAs(M6800Isa.InstructionSet);
        view.TrySetRegister("x", 0x1234).Should().BeTrue();
        view.TrySetRegister("cc", 0).Should().BeTrue();
        view.TryGetRegister("X", out uint x).Should().BeTrue();
        x.Should().Be(0x1234);
        cpu.Registers.CC.Should().Be(0xC0);
        view.TrySetRegister("Y", 1).Should().BeFalse();
        cpu.StepCycle();
        Action edit = () => view.TrySetRegister("A", 1);
        edit.Should().Throw<InvalidOperationException>();
    }

    private static M6800Processor<RamBus> Create(params byte[] program)
    {
        RamBus bus = new(new byte[65536]);
        program.CopyTo(bus.Memory, 0);
        return new(bus);
    }

    private static (BusOperation Operation, ushort Address)[] Trace(int cycles, params byte[] program)
    {
        M6800Processor<RamBus> cpu = Create(program);
        cpu.Registers = new() { S = 0x2000, X = 0x3000 };
        (BusOperation, ushort)[] result = new (BusOperation, ushort)[cycles];
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            cpu.StepCycle();
            ProcessorCycle activity = cpu.LastCycle;
            result[cycle] = (activity.Operation, activity.Operation == BusOperation.None ? (ushort)0 : (ushort)activity.Address);
        }

        return result;
    }

}
