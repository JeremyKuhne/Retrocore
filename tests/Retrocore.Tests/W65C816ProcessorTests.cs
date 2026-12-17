// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

/// <summary>
///  Checks execution one clock at a time against WDC Table 5-7 and the pinned offline SingleStepTests corpus.
/// </summary>
[TestClass]
public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Selects cached fixtures for both modes; a supplied list lets an offline run cover bounded opcode groups.
    /// </summary>
    /// <returns>One execution test row for each selected opcode and fixture mode.</returns>
    public static IEnumerable<object[]> ExecutionFixtures()
    {
        string? selection = Environment.GetEnvironmentVariable("RETROCORE_W65C816_OPCODES");
        string[] opcodes = selection?.Split(',', StringSplitOptions.TrimEntries) ?? ["ea", "20", "00", "40", "ee"];

        foreach (string opcode in opcodes)
        {
            yield return [opcode, 'e'];
            yield return [opcode, 'n'];
        }
    }

    /// <summary>
    ///  Checks every case in a supplied opcode fixture, including the pin levels on internal cycles.
    /// </summary>
    /// <param name="opcode">The opcode's fixture name.</param>
    /// <param name="mode">The fixture's emulation or native mode.</param>
    [TestMethod]
    [DynamicData(nameof(ExecutionFixtures))]
    public void ExecutionMatchesSuppliedCycles(string opcode, char mode)
    {
        List<W65C816SingleStepTest> cases = W65C816SingleStepFile.Read(W65C816SingleStepFile.ReadFixture(opcode, mode));
        byte encoding = Convert.ToByte(opcode, 16);
        bool halt = encoding is 0xCB or 0xDB;
        W65C816Cycle haltObservation = new(Address: null, Value: null, W65C816BusPins.None, W65C816Rwb.NotDriven);
        cases.Should().HaveCount(encoding is 0x44 or 0x54 ? 100 : 10_000);
        foreach (W65C816SingleStepTest test in cases)
        {
            if (halt && (test.Cycles.Count != 4 || test.Cycles[^1] != haltObservation))
            {
                Assert.Fail($"{test.Name}: expected three WAI/STP samples and one quiescent observation.");
            }

            TestBus bus = new(test.Initial.Memory);
            W65C816Processor<TestBus> processor = new(bus) { Registers = Registers(test.Initial) };
            for (int index = 0; index < test.Cycles.Count; index++)
            {
                W65C816Registers before = processor.Registers;
                int transfers = bus.Transfers;
                W65C816Cycle expected = test.Cycles[index];
                processor.StepCycle();
                ProcessorCycle actual = processor.LastCycle;
                W65C816BusPins pins = (W65C816BusPins)((byte)(actual.W65C816Access ?? W65C816BusAccess.None) & 7);
                if (actual.W65C816Access?.HasFlag(W65C816BusAccess.MemoryLock) == true)
                {
                    pins |= W65C816BusPins.MemoryLock;
                }

                // The fourth sample on WAI/STP observes halt without driven mode pins.
                if (!halt || index < 3)
                {
                    if (before.Emulation) { pins |= W65C816BusPins.Emulation; }
                    if ((before.Status & 0x20) != 0) { pins |= W65C816BusPins.Accumulator8; }
                    if ((before.Status & 0x10) != 0) { pins |= W65C816BusPins.Index8; }
                }

                W65C816BusPins expectedPins = expected.Pins;
                if ((encoding == 0x7C && index is 4 or 5) || (encoding == 0xFC && index is 6 or 7))
                {
                    // The pinned model marks these reads VDA. WDC Table 5-7 rows 2a/b explicitly give VPA.
                    expectedPins = (expectedPins & ~W65C816BusPins.Vda) | W65C816BusPins.Vpa;
                }

                if (encoding == 0x40 && mode == 'n' && index >= 4)
                {
                    // The pinned model delays the width outputs until retirement; WDC loads P on clock 4.
                    expectedPins &= ~(W65C816BusPins.Accumulator8 | W65C816BusPins.Index8);
                    if ((test.Final.Status & 0x20) != 0) { expectedPins |= W65C816BusPins.Accumulator8; }
                    if ((test.Final.Status & 0x10) != 0) { expectedPins |= W65C816BusPins.Index8; }
                }

                ProcessorExecutionStatus status = encoding switch
                {
                    0xCB when index >= 1 => ProcessorExecutionStatus.Waiting,
                    0xDB when index >= 2 => ProcessorExecutionStatus.Stopped,
                    _ => ProcessorExecutionStatus.Running
                };

                bool boundary = status != ProcessorExecutionStatus.Running || index == test.Cycles.Count - 1;
                W65C816Rwb rwb = actual.IsW65C816RwbLow ? W65C816Rwb.Write : W65C816Rwb.Read;
                BusOperation operation = expected.IsMemoryRead ? BusOperation.Read : expected.IsMemoryWrite ? BusOperation.Write : BusOperation.None;
                if (pins != expectedPins
                    || (expected.Rwb != W65C816Rwb.NotDriven && rwb != expected.Rwb)
                    || actual.Operation != operation
                    || bus.Transfers - transfers != (expected.IsAddressValid ? 1 : 0)
                    || (expected.IsAddressValid && (actual.Address != expected.Address || actual.Value != expected.Value))
                    || actual.Number != (ulong)index + 1
                    || processor.Status != status
                    || actual.IsStalled != (encoding == 0xCB && index >= 2)
                    || processor.IsInstructionBoundary != boundary)
                {
                    Assert.Fail($"""
                        {test.Name}, clock {index + 1}: fixture {expected}; expected pins={expectedPins}, status={status}, boundary={boundary}.
                        Observed ${actual.Address:X6}/${actual.Value:X2} {pins} {rwb} {actual.Operation},
                        status={processor.Status}, boundary={processor.IsInstructionBoundary}, stalled={actual.IsStalled},
                        transfers={bus.Transfers - transfers}.
                        """);
                }
            }

            if (processor.Registers != Registers(test.Final))
            {
                Assert.Fail($"{test.Name}: expected {Registers(test.Final)}; observed {processor.Registers}.");
            }

            foreach ((uint address, byte value) in test.Final.Memory)
            {
                if (bus.ValueAt(address) != value)
                {
                    Assert.Fail($"{test.Name}: expected ${value:X2} at ${address:X6}.");
                }
            }
        }
    }

    /// <summary>
    ///  XCE and REP enable native widths; immediate bytes continue in PBR when the PC wraps.
    /// </summary>
    [TestMethod]
    public void ModeTransitionsSizeImmediatesAcrossTheBankSeam()
    {
        TestBus bus = new(
        [
            (0x12FFFC, 0xFB), // XCE
            (0x12FFFD, 0xC2), (0x12FFFE, 0x30), // REP #$30
            (0x12FFFF, 0xA9), (0x120000, 0x34), (0x120001, 0x80), // LDA #$8034
            (0x120002, 0xA2), (0x120003, 0x78), (0x120004, 0x56), // LDX #$5678
            (0x120005, 0xE2), (0x120006, 0x30) // SEP #$30
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0x34, 0x12, 0xFFFC, 0x34, Emulation: true)
        };

        Clock(cpu, 2);
        cpu.Registers.Emulation.Should().BeFalse();
        cpu.Registers.Status.Should().Be(0x35);
        Clock(cpu, 3);
        cpu.Registers.Status.Should().Be(0x05);
        cpu.LastCycle.Address.Should().Be(0x12FFFEu);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);

        cpu.StepCycle();
        cpu.FetchedOpcode.Should().BeTrue();
        cpu.LastCycle.Address.Should().Be(0x12FFFFu);
        cpu.StepCycle();
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Program);
        cpu.LastCycle.Address.Should().Be(0x120000u);
        cpu.IsInstructionBoundary.Should().BeFalse();
        Clock(cpu, 1);
        cpu.Registers.Accumulator.Should().Be(0x8034);
        cpu.Registers.Status.Should().Be(0x85);

        Clock(cpu, 3);
        cpu.Registers.X.Should().Be(0x5678);
        Clock(cpu, 3);
        cpu.Registers.X.Should().Be(0x78);
        cpu.Registers.Accumulator.Should().Be(0x8034);
    }

    /// <summary>
    ///  Entering emulation normalizes S and the indices without destroying the accumulator's high byte.
    /// </summary>
    [TestMethod]
    public void EnteringEmulationPreservesTheFullAccumulator()
    {
        W65C816Processor<TestBus> cpu = new(new([(0x128000, 0xFB)]))
        {
            Registers = new(0xABCD, 0x1234, 0x5678, 0xBEEF, 0, 0, 0x12, 0x8000, 0x09, Emulation: false)
        };

        Clock(cpu, 2);
        cpu.Registers.Should().Be(new W65C816Registers(
            0xABCD, 0x34, 0x78, 0x01EF, 0, 0, 0x12, 0x8001, 0x38, Emulation: true));
    }

    /// <summary>
    ///  A held instruction fetch does not read the bus again or advance PC before the transfer ends.
    /// </summary>
    [TestMethod]
    public void ReadWaitsAndReadyHoldDoNotRepeatTheAccess()
    {
        TestBus bus = new([(0, 0xEA)]) { NextWait = 2 };
        W65C816Processor<TestBus> cpu = new(bus) { Ready = false };
        cpu.StepCycle();
        bus.Transfers.Should().Be(0);
        cpu.LastCycle.IsStalled.Should().BeTrue();

        cpu.Ready = true;
        cpu.StepCycle();
        cpu.Ready = false;
        cpu.StepCycle();
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.FetchedOpcode.Should().BeFalse();
        cpu.Registers.ProgramCounter.Should().Be(0);
        bus.Transfers.Should().Be(1);

        cpu.Ready = true;
        cpu.StepCycle();
        cpu.FetchedOpcode.Should().BeTrue();
        cpu.LastCycle.Operation.Should().Be(BusOperation.Read);
        cpu.Registers.ProgramCounter.Should().Be(1);
        Clock(cpu, 1);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        bus.Transfers.Should().Be(1);
    }

    /// <summary>
    ///  RDY holds the write-level internal modify clock and the actual write without repeating memory effects.
    /// </summary>
    [TestMethod]
    public void ReadyHoldsBothTheModifyAndWriteClocks()
    {
        const uint Target = 0x341234;
        TestBus bus = new([(0, 0xEE), (1, 0x34), (2, 0x12), (Target, 0xFF)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0x34, 0, 0, 0x34, Emulation: true)
        };

        for (int i = 0; i < 4; i++)
        {
            cpu.StepCycle();
        }

        cpu.Ready = false;
        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(Target + 1);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.LastCycle.IsW65C816RwbLow.Should().BeTrue();
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.MemoryLock);
        bus.Transfers.Should().Be(4);
        bus.ValueAt(Target).Should().Be(0xFF);

        cpu.Ready = true;
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastCycle.IsStalled.Should().BeFalse();
        bus.Transfers.Should().Be(4);

        cpu.Ready = false;
        cpu.StepCycle();
        cpu.LastCycle.IsStalled.Should().BeTrue();
        bus.ValueAt(Target).Should().Be(0xFF);

        bus.NextWait = 2;
        cpu.Ready = true;
        cpu.StepCycle();
        cpu.IsInstructionBoundary.Should().BeFalse();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.StepCycle();
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        Clock(cpu, 1);
        cpu.LastCycle.Operation.Should().Be(BusOperation.Write);
        cpu.LastCycle.Address.Should().Be(Target);
        cpu.LastCycle.Value.Should().Be(0);
        bus.Transfers.Should().Be(5);
        bus.ValueAt(Target).Should().Be(0);
        cpu.Registers.Status.Should().Be(0x36);
    }

    /// <summary>
    ///  RTI installs P when that pull completes, before either return address byte, even if a later clock is held.
    /// </summary>
    [TestMethod]
    public void RtiRestoresStatusBeforeTheReturnAddressPulls()
    {
        TestBus bus = new([(0x128000, 0x40), (0x01FC, 0x30), (0x01FD, 0x67), (0x01FE, 0x45), (0x01FF, 0x34)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0xA123, 0xB234, 0x01FB, 0, 0, 0x12, 0x8000, 0, Emulation: false)
        };

        for (int i = 0; i < 3; i++) { cpu.StepCycle(); }
        bus.NextWait = 1;
        cpu.StepCycle();
        cpu.Registers.Status.Should().Be(0);
        cpu.Registers.X.Should().Be(0xA123);

        cpu.StepCycle();
        cpu.Ready = false;
        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(0x01FDu);
        cpu.LastCycle.IsStalled.Should().BeTrue();
        cpu.Registers.Status.Should().Be(0x30);
        cpu.Registers.X.Should().Be(0x23);
        cpu.Registers.Y.Should().Be(0x34);
        cpu.Registers.ProgramCounter.Should().Be(0x8001);
        bus.Transfers.Should().Be(2);

        cpu.Ready = true;
        Clock(cpu, 3);
        cpu.Registers.ProgramCounter.Should().Be(0x4567);
        cpu.Registers.ProgramBank.Should().Be(0x34);
    }

    private static void Clock(W65C816Processor<TestBus> cpu, int clocks)
    {
        for (int index = 0; index < clocks; index++)
        {
            cpu.StepCycle();
            cpu.IsInstructionBoundary.Should().Be(index == clocks - 1);
        }
    }

    private static W65C816Registers Registers(W65C816SingleStepState state) => new(
        state.Accumulator, state.X, state.Y,
        state.Emulation ? (ushort)(0x0100 | (state.StackPointer & byte.MaxValue)) : state.StackPointer,
        state.DirectPage, state.DataBank, state.ProgramBank, state.ProgramCounter, state.Status, state.Emulation);
}
