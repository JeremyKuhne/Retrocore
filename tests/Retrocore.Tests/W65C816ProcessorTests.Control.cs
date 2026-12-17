// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Only a taken emulation-mode short branch gets the page penalty, including across PC zero.
    /// </summary>
    /// <param name="emulation">The CPU's E bit.</param>
    /// <param name="taken">Whether Z lets BNE branch.</param>
    /// <param name="clocks">The clock count from WDC Table 5-7, row 20 and notes 5/6.</param>
    [TestMethod]
    [DataRow(true, true, 4)]
    [DataRow(false, true, 3)]
    [DataRow(true, false, 2)]
    [DataRow(false, false, 2)]
    public void BranchPagePenaltyDependsOnModeAndTakenPath(bool emulation, bool taken, int clocks)
    {
        TestBus bus = new([(0x12FFFC, 0xD0), (0x12FFFD, 0x02)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0x12, 0xFFFC, taken ? (byte)0x34 : (byte)0x36, emulation)
        };

        Clock(cpu, clocks);
        cpu.Registers.ProgramCounter.Should().Be(taken ? (ushort)0 : (ushort)0xFFFE);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        bus.Transfers.Should().Be(2);
        cpu.LastCycle.Operation.Should().Be(taken ? BusOperation.None : BusOperation.Read);
    }

    /// <summary>
    ///  BRL adds a signed displacement after its high byte and wraps only the PC, not PBR.
    /// </summary>
    [TestMethod]
    public void LongBranchKeepsTheProgramBank()
    {
        TestBus bus = new([(0x12FFFD, 0x82), (0x12FFFE, 0xFB), (0x12FFFF, 0xFF)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0x12, 0xFFFD, 0x34, Emulation: true)
        };

        Clock(cpu, 4);
        cpu.Registers.ProgramCounter.Should().Be(0xFFFB);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        bus.Transfers.Should().Be(3);
    }

    /// <summary>
    ///  A near return uses a two-byte offset even at the emulation stack seam and retains PBR.
    /// </summary>
    [TestMethod]
    public void NearCallAndReturnWrapTheEmulationStack()
    {
        TestBus bus = new([(0x128000, 0x20), (0x128001, 0x20), (0x128002, 0x80), (0x128020, 0x60)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0100, 0, 0x56, 0x12, 0x8000, 0x34, Emulation: true)
        };

        Clock(cpu, 6);
        bus.ValueAt(0x0100).Should().Be(0x80);
        bus.ValueAt(0x01FF).Should().Be(0x02);
        cpu.Registers.StackPointer.Should().Be(0x01FE);
        cpu.Registers.ProgramCounter.Should().Be(0x8020);

        Clock(cpu, 6);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastCycle.Address.Should().Be(0x0100u);
        cpu.Registers.StackPointer.Should().Be(0x0100);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        cpu.Registers.ProgramCounter.Should().Be(0x8003);
    }

    /// <summary>
    ///  JSL/RTL save a third return byte and use the explicit target bank.
    /// </summary>
    [TestMethod]
    public void LongCallAndReturnTransferBetweenBanks()
    {
        TestBus bus = new(
        [
            (0x128000, 0x22), (0x128001, 0x78), (0x128002, 0x56), (0x128003, 0x34),
            (0x345678, 0x6B)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x2345, 0, 0x67, 0x12, 0x8000, 0x04, Emulation: false)
        };

        Clock(cpu, 8);
        cpu.Registers.ProgramBank.Should().Be(0x34);
        cpu.Registers.ProgramCounter.Should().Be(0x5678);
        bus.ValueAt(0x2345).Should().Be(0x12);
        bus.ValueAt(0x2344).Should().Be(0x80);
        bus.ValueAt(0x2343).Should().Be(0x03);

        Clock(cpu, 6);
        cpu.Registers.StackPointer.Should().Be(0x2345);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        cpu.Registers.ProgramCounter.Should().Be(0x8004);
        cpu.Registers.DataBank.Should().Be(0x67);
    }

    /// <summary>
    ///  Indexed indirect jumps fetch both pointer bytes from the program bank, using VPA rather than VDA.
    /// </summary>
    /// <param name="call">Whether the instruction is JSR rather than JMP.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void IndexedIndirectTransferReadsFromProgramBank(bool call)
    {
        TestBus bus = new(
        [
            (0x128000, call ? (byte)0xFC : (byte)0x7C), (0x128001, 0xFE), (0x128002, 0xFF), (0x12FFFF, 0x78), (0x120000, 0x56)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 1, 0, 0x01FF, 0, 0x34, 0x12, 0x8000, 0x34, Emulation: true)
        };

        for (int i = 0; i < (call ? 7 : 5); i++)
        {
            cpu.StepCycle();
        }

        cpu.LastCycle.Address.Should().Be(0x12FFFFu);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Program);
        Clock(cpu, 1);
        cpu.LastCycle.Address.Should().Be(0x120000u);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Program);
        cpu.Registers.ProgramBank.Should().Be(0x12);
        cpu.Registers.ProgramCounter.Should().Be(0x5678);
        if (call)
        {
            bus.ValueAt(0x01FF).Should().Be(0x80);
            bus.ValueAt(0x01FE).Should().Be(0x02);
        }
    }
}
