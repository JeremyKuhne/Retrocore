// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  ADC and SBC use the selected width and BCD carry/borrow rules without a 65C02 decimal penalty.
    /// </summary>
    /// <param name="opcode">ADC or SBC immediate.</param>
    /// <param name="accumulator">The input accumulator, including B.</param>
    /// <param name="operand">The encoded immediate.</param>
    /// <param name="status">The initial width, carry and decimal state.</param>
    /// <param name="expected">The complete resulting accumulator.</param>
    /// <param name="flags">The expected status, including unchanged width bits.</param>
    [TestMethod]
    [DataRow(0x69, 0xF57F, 0x0001, 0x34, 0xF580, 0xF4)]
    [DataRow(0x69, 0xFFFF, 0x0001, 0x04, 0x0000, 0x07)]
    [DataRow(0x69, 0x9999, 0x0001, 0x0C, 0x0000, 0x0F)]
    [DataRow(0x69, 0xAB98, 0x0002, 0x3C, 0xAB00, 0x3F)]
    [DataRow(0xE9, 0x0000, 0x0001, 0x0D, 0x9999, 0x8C)]
    [DataRow(0xE9, 0x9000, 0x0001, 0x0D, 0x8999, 0x8D)]
    public void AddAndSubtractUseTheSelectedWidthAndRadix(
        int opcode, int accumulator, int operand, int status, int expected, int flags)
    {
        TestBus bus = new([(0, (byte)opcode), (1, (byte)operand), (2, (byte)(operand >> 8))]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new((ushort)accumulator, 0, 0, 0x01FF, 0, 0, 0, 0, (byte)status, Emulation: false)
        };

        int clocks = (status & 0x20) != 0 ? 2 : 3;
        Clock(cpu, clocks);
        cpu.Registers.Accumulator.Should().Be((ushort)expected);
        cpu.Registers.Status.Should().Be((byte)flags);
        bus.Transfers.Should().Be(clocks);
    }

    /// <summary>
    ///  Immediate BIT does not copy operand bits into N or V, unlike memory BIT.
    /// </summary>
    [TestMethod]
    public void BitImmediateOnlyUpdatesZero()
    {
        TestBus bus = new([(0, 0x89), (1, 0), (2, 0x24), (3, 0x40), (0x40, 0x80)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x90, 0, 0, 0x01FF, 0, 0, 0, 0, 0x75, Emulation: true)
        };

        Clock(cpu, 2);
        cpu.Registers.Status.Should().Be(0x77);
        Clock(cpu, 3);
        cpu.Registers.Status.Should().Be(0xB5);
        cpu.Registers.Accumulator.Should().Be(0x90);
    }

    /// <summary>
    ///  A read-modify-write instruction's internal clock repeats the address of the read before it: the high byte's of
    ///  a word, the byte's own otherwise. Emulation drives the write level with the byte read (WDC Table 5-7).
    /// </summary>
    /// <param name="emulation">Whether it runs in emulation mode.</param>
    /// <param name="status">The status register.</param>
    /// <param name="clocks">The clocks up to the internal one.</param>
    /// <param name="address">The address it drives.</param>
    [TestMethod]
    [DataRow(true, 0x34, 5, 0x1234u)]
    [DataRow(false, 0x34, 5, 0x1234u)]
    [DataRow(false, 0x04, 6, 0x1235u)]
    public void ModifyClockRepeatsTheLastReadsAddress(bool emulation, int status, int clocks, uint address)
    {
        TestBus bus = new([(0, 0xEE), (1, 0x34), (2, 0x12), (0x1234, 0x56), (0x1235, 0x78)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0, 0, (byte)status, emulation)
        };

        for (int clock = 0; clock < clocks; clock++) { cpu.StepCycle(); }

        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastAddress.Should().Be(address);
        cpu.LastRwbLow.Should().Be(emulation);
        if (emulation) { cpu.LastValue.Should().Be(0x56); }
    }

    /// <summary>
    ///  The absolute-X RMW performs the index clock, locks the data reads, and writes high before low across a bank.
    /// </summary>
    [TestMethod]
    public void IndexedWordModifyLocksAcrossTheDataBankEdge()
    {
        TestBus bus = new([(0, 0x1E), (1, 0xFE), (2, 0xFF), (0x34FFFF, 0x01), (0x350000, 0x80)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 1, 0, 0x01FF, 0, 0x34, 0, 0, 0x04, Emulation: false)
        };

        for (int i = 0; i < 7; i++)
        {
            cpu.StepCycle();
        }

        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        cpu.LastAccess.Should().Be(W65C816BusAccess.MemoryLock);
        bus.Transfers.Should().Be(5);

        cpu.StepCycle();
        cpu.LastCycle.Address.Should().Be(0x350000u);
        cpu.LastCycle.Value.Should().Be(0);
        cpu.LastAccess.Should().Be(W65C816BusAccess.Data | W65C816BusAccess.MemoryLock);
        bus.ValueAt(0x34FFFF).Should().Be(1);
        Clock(cpu, 1);
        cpu.LastCycle.Address.Should().Be(0x34FFFFu);
        bus.ValueAt(0x34FFFF).Should().Be(2);
        cpu.Registers.Status.Should().Be(0x05);
    }
}
