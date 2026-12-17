// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Restoring a held word RMW preserves its remaining write and latched interrupt without replaying the bus.
    /// </summary>
    [TestMethod]
    public void SnapshotResumesAnIssuedWriteAndRetainsASampledNmi()
    {
        const uint Low = 0x34FFFF;
        const uint High = 0x350000;
        TestBus bus = new([(0, 0xEE), (1, 0xFF), (2, 0xFF), (Low, 0xFF), (High, 0xFF)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0x34, 0, 0, 0x04, Emulation: false)
        };

        for (int i = 0; i < 6; i++) { cpu.StepCycle(); }
        bus.NextWait = 2;
        cpu.StepCycle();
        cpu.Ready = false;
        cpu.NmiAsserted = true;
        cpu.StepCycle();
        cpu.NmiAsserted = false;
        W65C816Processor<TestBus>.Snapshot snapshot = cpu.CaptureState();
        bus.ValueAt(High).Should().Be(0);
        bus.ValueAt(Low).Should().Be(0xFF);

        TestBus resumedBus = new([(High, 0), (Low, 0xFF), (3, 0xEA), (0xFFEA, 0x34), (0xFFEB, 0x12)]);
        W65C816Processor<TestBus> resumed = new(resumedBus);
        resumed.RestoreState(snapshot);
        resumedBus.Transfers.Should().Be(0);
        resumed.Registers.Should().Be(cpu.Registers);
        resumed.LastCycle.Should().Be(cpu.LastCycle);
        resumed.IsInstructionBoundary.Should().BeFalse();
        resumed.Ready.Should().BeFalse();
        resumed.NmiAsserted.Should().BeFalse();

        resumed.StepCycle();
        resumed.LastCycle.IsStalled.Should().BeTrue();
        resumed.Ready = true;
        resumed.StepCycle();
        resumed.LastCycle.Address.Should().Be(High);
        resumed.LastCycle.Operation.Should().Be(BusOperation.Write);
        resumedBus.Transfers.Should().Be(0);
        Clock(resumed, 1);
        resumed.LastCycle.Address.Should().Be(Low);
        resumedBus.Transfers.Should().Be(1);
        resumedBus.ValueAt(Low).Should().Be(0);
        resumed.Registers.Status.Should().Be(0x06);
        Clock(resumed, 8);
        resumed.Registers.ProgramCounter.Should().Be(0x1234);

        Action restoreDefault = () => resumed.RestoreState(snapshot: default);
        restoreDefault.Should().Throw<ArgumentException>().WithParameterName("snapshot");
    }

    /// <summary>
    ///  Restoring WAI mid-wake preserves the remaining delay and the NMI edge that began it.
    /// </summary>
    /// <param name="onEntry">Whether the NMI edge is sampled on the clock that enters WAI.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SnapshotRetainsTheWaiWakeDelay(bool onEntry)
    {
        W65C816Processor<TestBus> cpu = new(new([(0, 0xCB)]));
        cpu.StepCycle();
        cpu.NmiAsserted = onEntry;
        cpu.StepCycle();
        if (!onEntry)
        {
            cpu.NmiAsserted = true;
            CheckWaitClock(cpu);
        }

        cpu.NmiAsserted = false;

        TestBus bus = new([(1, 0xEA), (0xFFFA, 0x34), (0xFFFB, 0x12)]);
        W65C816Processor<TestBus> resumed = new(bus);
        resumed.RestoreState(cpu.CaptureState());
        CheckWaitClock(resumed);
        Clock(resumed, 1);
        resumed.PullsReadyLow.Should().BeFalse();
        bus.Transfers.Should().Be(0);
        Clock(resumed, 7);
        resumed.Registers.ProgramCounter.Should().Be(0x1234);
    }

    /// <summary>
    ///  The live debug address includes PBR while the PC register is a word, and AL/B modify only their byte.
    /// </summary>
    [TestMethod]
    public void DebugViewSeparatesTheBankedAddressFromTheRegisterAndPreservesAliases()
    {
        TestBus bus = new([(0x128002, 0xEA)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0xABCD, 0x1234, 0x5678, 0x9ABC, 0, 0x34, 0x56, 1, 0x24, Emulation: false)
        };

        ICpuDebugView view = cpu;
        view.InstructionSet.Should().BeSameAs(W65C816Isa.Set);
        view.ProgramCounter.Should().Be(0x560001u);
        view.StackAddress.Should().Be(0x9ABCu);
        view.TryGetRegister("pc", out uint offset).Should().BeTrue();
        offset.Should().Be(1);
        view.TrySetRegister("PBR", 0x12).Should().BeTrue();
        view.TrySetRegister("PC", 0x8002).Should().BeTrue();
        view.TrySetRegister("al", 0x78).Should().BeTrue();
        view.TryGetRegister("c", out uint accumulator).Should().BeTrue();
        accumulator.Should().Be(0xAB78);
        view.TrySetRegister("B", 0x9A).Should().BeTrue();
        cpu.Registers.Accumulator.Should().Be(0x9A78);

        view.TrySetRegister("E", 1).Should().BeTrue();
        view.StackAddress.Should().Be(0x01BCu);
        cpu.Registers.X.Should().Be(0x34);
        cpu.Registers.Y.Should().Be(0x78);
        cpu.Registers.Status.Should().Be(0x34);
        Action writeWideIndex = () => view.TrySetRegister("x", 0x1234);
        writeWideIndex.Should().Throw<ArgumentOutOfRangeException>();
        view.TrySetRegister("bogus", uint.MaxValue).Should().BeFalse();
        bus.Transfers.Should().Be(0);

        cpu.StepCycle();
        view.IsInstructionBoundary.Should().BeFalse();
        view.CycleCount.Should().Be(1);
        Action editDuringInstruction = () => view.TrySetRegister("PC", 3);
        editDuringInstruction.Should().Throw<InvalidOperationException>();
        Clock(cpu, 1);
        view.ProgramCounter.Should().Be(0x128003u);
    }
}
