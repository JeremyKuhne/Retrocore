// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  MVN refetches the operands on every byte. The first write here changes the next iteration's source bank.
    /// </summary>
    [TestMethod]
    public void BlockMoveRefetchesOperandsBeforeTheNextByte()
    {
        TestBus bus = new(
        [
            (0x12FFFF, 0x54), (0x120000, 0x12), (0x120001, 0x34),
            (0x34FFFF, 0x56), (0x560000, 0xA7)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(1, 0xFFFF, 1, 0x01FF, 0, 0x78, 0x12, 0xFFFF, 0x65, Emulation: false)
        };

        (uint Address, W65C816BusAccess? Access, BusOperation Operation)[] clocks =
        [
            (0x12FFFF, W65C816BusAccess.OpcodeFetch, BusOperation.Read),
            (0x120000, W65C816BusAccess.Program, BusOperation.Read),
            (0x120001, W65C816BusAccess.Program, BusOperation.Read),
            (0x34FFFF, W65C816BusAccess.Data, BusOperation.Read),
            (0x120001, W65C816BusAccess.Data, BusOperation.Write),
            (0x120001, W65C816BusAccess.None, BusOperation.None),
            (0x120001, W65C816BusAccess.None, BusOperation.None),
            (0x12FFFF, W65C816BusAccess.OpcodeFetch, BusOperation.Read),
            (0x120000, W65C816BusAccess.Program, BusOperation.Read),
            (0x120001, W65C816BusAccess.Program, BusOperation.Read),
            (0x560000, W65C816BusAccess.Data, BusOperation.Read),
            (0x120002, W65C816BusAccess.Data, BusOperation.Write),
            (0x120002, W65C816BusAccess.None, BusOperation.None),
            (0x120002, W65C816BusAccess.None, BusOperation.None)
        ];

        for (int i = 0; i < clocks.Length; i++)
        {
            cpu.StepCycle();
            ProcessorCycle actual = cpu.LastCycle;
            (actual.Address, actual.W65C816Access, actual.Operation).Should().Be(clocks[i], $"clock {i + 1}");
            cpu.IsInstructionBoundary.Should().Be(i == clocks.Length - 1);
        }

        cpu.Registers.Should().Be(new W65C816Registers(0xFFFF, 1, 3, 0x01FF, 0, 0x12, 0x12, 2, 0x65, Emulation: false));
        bus.Transfers.Should().Be(10);
        bus.ValueAt(0x120001).Should().Be(0x56);
        bus.ValueAt(0x120002).Should().Be(0xA7);
    }

    /// <summary>
    ///  MVP decrements both indices within their active width; it does not borrow from the bank byte.
    /// </summary>
    /// <param name="emulation">Whether E rather than the native X bit enforces the byte indices.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ReverseBlockMoveWrapsByteIndicesWithinTheBanks(bool emulation)
    {
        TestBus bus = new([(0, 0x44), (1, 0x12), (2, 0x34), (0x340000, 0x67), (0x3400FF, 0x89)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(1, 0, 0, 0x01FF, 0, 0, 0, 0, 0x34, emulation)
        };

        Clock(cpu, 14);
        bus.ValueAt(0x120000).Should().Be(0x67);
        bus.ValueAt(0x1200FF).Should().Be(0x89);
        cpu.Registers.Should().Be(new W65C816Registers(0xFFFF, 0xFE, 0xFE, 0x01FF, 0, 0x12, 0, 3, 0x34, emulation));
    }

    /// <summary>
    ///  Even with M set, a block move counts with all sixteen bits of C.
    /// </summary>
    [TestMethod]
    public void BlockMoveUsesTheHiddenAccumulatorByteInItsCount()
    {
        List<(uint Address, byte Value)> bytes = [(0, 0x54), (1, 0x12), (2, 0x34)];
        for (uint i = 0; i <= 0x100; i++)
        {
            bytes.Add((0x340000 + i, (byte)(i ^ (i >> 8))));
        }

        TestBus bus = new(bytes);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x0100, 0, 0, 0x01FF, 0, 0, 0, 0, 0x24, Emulation: false)
        };

        Clock(cpu, 257 * 7);
        cpu.Registers.Accumulator.Should().Be(0xFFFF);
        cpu.Registers.X.Should().Be(257);
        cpu.Registers.Y.Should().Be(257);
        bus.Transfers.Should().Be(257 * 5);
        bus.ValueAt(0x1200FF).Should().Be(0xFF);
        bus.ValueAt(0x120100).Should().Be(1);
    }
}
