// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Direct-page indexing wraps at the page only in emulation with DL clear.
    /// </summary>
    /// <param name="emulation">The CPU's E bit.</param>
    /// <param name="directPage">The direct-page base.</param>
    /// <param name="address">The byte that the indexed operand must read.</param>
    /// <param name="clocks">The count from WDC Table 5-7 row 16a.</param>
    [TestMethod]
    [DataRow(true, 0x5600, 0x5600, 4)]
    [DataRow(true, 0x5601, 0x5701, 5)]
    [DataRow(false, 0x5600, 0x5700, 4)]
    public void DirectPageIndexWrapsOnlyInEmulationWithAlignedD(bool emulation, int directPage, int address, int clocks)
    {
        TestBus bus = new([(0x128000, 0xB5), (0x128001, 0xFF), ((uint)address, 0x81)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0xBE00, 1, 0, 0x01FF, (ushort)directPage, 0x34, 0x12, 0x8000, 0x34, emulation)
        };

        Clock(cpu, clocks);
        cpu.LastCycle.Address.Should().Be((uint)address);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.Data);
        cpu.Registers.Accumulator.Should().Be(0xBE81);
        cpu.Registers.Status.Should().Be(0xB4);
        bus.Transfers.Should().Be(3);
    }

    /// <summary>
    ///  An indexed data address can carry to the next bank, and stores always incur the indexed penalty.
    /// </summary>
    [TestMethod]
    public void IndexedReadsAndWritesKeepDataBankCarries()
    {
        TestBus bus = new(
        [
            (0x128000, 0xBD), (0x128001, 0xFF), (0x128002, 0xFF),
            (0x128003, 0x9D), (0x128004, 0x10), (0x128005, 0x00),
            (0x350000, 0x42)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 1, 0, 0x01FF, 0, 0x34, 0x12, 0x8000, 0x34, Emulation: true)
        };

        Clock(cpu, 5);
        cpu.LastCycle.Address.Should().Be(0x350000u);
        cpu.Registers.Accumulator.Should().Be(0x42);
        Clock(cpu, 5);
        cpu.LastCycle.Address.Should().Be(0x340011u);
        cpu.LastCycle.Operation.Should().Be(BusOperation.Write);
        bus.ValueAt(0x340011).Should().Be(0x42);
        cpu.Registers.DataBank.Should().Be(0x34);
        bus.Transfers.Should().Be(8);
    }

    /// <summary>
    ///  A native word load and store at bank end reach the next bank in low-byte-first order.
    /// </summary>
    [TestMethod]
    public void WordOperandCrossesTheDataBankBoundary()
    {
        TestBus bus = new(
        [
            (0x128000, 0xAD), (0x128001, 0xFF), (0x128002, 0xFF),
            (0x128003, 0x8F), (0x128004, 0xFF), (0x128005, 0xFF), (0x128006, 0x56),
            (0x34FFFF, 0x78), (0x350000, 0x9A)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0x34, 0x12, 0x8000, 0x04, Emulation: false)
        };

        Clock(cpu, 5);
        cpu.LastCycle.Address.Should().Be(0x350000u);
        cpu.Registers.Accumulator.Should().Be(0x9A78);
        cpu.Registers.Status.Should().Be(0x84);
        Clock(cpu, 6);
        bus.ValueAt(0x56FFFF).Should().Be(0x78);
        bus.ValueAt(0x570000).Should().Be(0x9A);
        cpu.LastCycle.Address.Should().Be(0x570000u);
    }

    /// <summary>
    ///  A short direct pointer wraps to its page in emulation; a long pointer uses the next page and its own bank.
    /// </summary>
    /// <param name="longPointer">Whether LDA selects the direct-indirect-long form.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DirectPointersKeepTheirOwnAddressRules(bool longPointer)
    {
        TestBus bus = new(
        [
            (0x128000, longPointer ? (byte)0xA7 : (byte)0xB2), (0x128001, 0xFF),
            (0x12FF, 0x34), (0x1200, 0x12), (0x1300, 0x56), (0x1301, 0x78),
            (0x341234, 0x11), (0x785634, 0x22)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0x1200, 0x34, 0x12, 0x8000, 0x34, Emulation: true)
        };

        Clock(cpu, longPointer ? 6 : 5);
        cpu.LastCycle.Address.Should().Be(longPointer ? 0x785634u : 0x341234u);
        cpu.Registers.Accumulator.Should().Be(longPointer ? (ushort)0x22 : (ushort)0x11);
        cpu.Registers.DataBank.Should().Be(0x34);
    }

    /// <summary>
    ///  Stack-relative indirect reads its pointer in bank zero and adds Y to the DBR-qualified base.
    /// </summary>
    [TestMethod]
    public void StackRelativeIndirectUsesDifferentPointerAndDataBanks()
    {
        TestBus bus = new(
        [
            (0x128000, 0xB3), (0x128001, 2), (0x2002, 0xFF), (0x2003, 0xFF), (0x350000, 0x62)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 1, 0x2000, 0, 0x34, 0x12, 0x8000, 0x34, Emulation: false)
        };

        Clock(cpu, 7);
        cpu.LastCycle.Address.Should().Be(0x350000u);
        cpu.Registers.Accumulator.Should().Be(0x62);
        cpu.Registers.StackPointer.Should().Be(0x2000);
        bus.Transfers.Should().Be(5);
    }
}
