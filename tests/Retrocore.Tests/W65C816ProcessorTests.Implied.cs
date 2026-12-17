// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Register transfers are sized by their destination. TCD and TDC always use the full accumulator.
    /// </summary>
    [TestMethod]
    public void RegisterTransfersUseTheDestinationWidth()
    {
        TestBus bus = new([(0, 0xAA), (1, 0x98), (2, 0x5B), (3, 0x8A), (4, 0x7B)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x8000, 0, 0x127F, 0x01FF, 0, 0, 0, 0, 0x61, Emulation: false)
        };

        Clock(cpu, 2); // TAX
        cpu.Registers.X.Should().Be(0x8000);
        cpu.Registers.Status.Should().Be(0xE1);
        Clock(cpu, 2); // TYA
        cpu.Registers.Accumulator.Should().Be(0x807F);
        cpu.Registers.Status.Should().Be(0x61);
        Clock(cpu, 2); // TCD
        cpu.Registers.DirectPage.Should().Be(0x807F);
        cpu.Registers.Status.Should().Be(0xE1);
        Clock(cpu, 2); // TXA
        cpu.Registers.Accumulator.Should().Be(0x8000);
        cpu.Registers.Status.Should().Be(0x63);
        Clock(cpu, 2); // TDC
        cpu.Registers.Accumulator.Should().Be(0x807F);
        cpu.Registers.Status.Should().Be(0xE1);
        bus.Transfers.Should().Be(5);
    }

    /// <summary>
    ///  Stack transfers preserve the stack page only in emulation and never change flags when setting S.
    /// </summary>
    /// <param name="emulation">The CPU's E bit.</param>
    /// <param name="afterTcs">S after the transfer from A.</param>
    /// <param name="afterTxs">S after the transfer from X.</param>
    [TestMethod]
    [DataRow(false, 0x80F0, 0x00F0)]
    [DataRow(true, 0x01F0, 0x01F0)]
    public void StackTransfersRespectEmulationButNotAccumulatorWidth(bool emulation, int afterTcs, int afterTxs)
    {
        TestBus bus = new([(0, 0x1B), (1, 0xBA), (2, 0x9A), (3, 0x3B)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x80F0, 0, 0, 0x01FF, 0, 0, 0, 0, 0x35, emulation)
        };

        Clock(cpu, 2); // TCS
        cpu.Registers.StackPointer.Should().Be((ushort)afterTcs);
        cpu.Registers.Status.Should().Be(0x35);
        Clock(cpu, 2); // TSX
        cpu.Registers.X.Should().Be(0xF0);
        cpu.Registers.Status.Should().Be(0xB5);
        Clock(cpu, 2); // TXS
        cpu.Registers.StackPointer.Should().Be((ushort)afterTxs);
        cpu.Registers.Status.Should().Be(0xB5);
        Clock(cpu, 2); // TSC
        cpu.Registers.Accumulator.Should().Be((ushort)afterTxs);
        cpu.Registers.Status.Should().Be(0x35);
    }

    /// <summary>
    ///  Index increments wrap at the selected width and set N and Z from the resulting index.
    /// </summary>
    /// <param name="indexIsByte">Whether X and Y are byte registers.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void IndexUpdatesUseTheSelectedWidth(bool indexIsByte)
    {
        TestBus bus = new([(0, 0xE8), (1, 0x9B), (2, 0x88), (3, 0xBB)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0xFFFF, 0, 0x01FF, 0, 0, 0, 0, indexIsByte ? (byte)0x11 : (byte)0x01, Emulation: false)
        };

        Clock(cpu, 2); // INX
        cpu.Registers.X.Should().Be(0);
        (cpu.Registers.Status & 0x83).Should().Be(0x03);
        Clock(cpu, 2); // TXY
        Clock(cpu, 2); // DEY
        Clock(cpu, 2); // TYX
        cpu.Registers.X.Should().Be(indexIsByte ? (ushort)0xFF : (ushort)0xFFFF);
        cpu.Registers.Y.Should().Be(cpu.Registers.X);
        (cpu.Registers.Status & 0x83).Should().Be(0x81);
    }

    /// <summary>
    ///  WDM skips its second byte without a qualified read, even across a program bank seam.
    /// </summary>
    [TestMethod]
    public void WdmSkipsAnUnqualifiedByteWithoutChangingRegisters()
    {
        TestBus bus = new([(0x12FFFF, 0x42), (0x120000, 0xDB), (0x120001, 0xEA)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x1234, 0x5678, 0x9ABC, 0xDEF0, 0x1357, 0x24, 0x12, 0xFFFF, 0xC9, Emulation: false)
        };

        W65C816Registers expected = cpu.Registers with { ProgramCounter = 1 };
        Clock(cpu, 2);
        cpu.Registers.Should().Be(expected);
        cpu.LastCycle.Address.Should().Be(0x120000u);
        cpu.LastCycle.W65C816Access.Should().Be(W65C816BusAccess.None);
        cpu.LastCycle.Operation.Should().Be(BusOperation.None);
        Clock(cpu, 2);
        cpu.Registers.ProgramCounter.Should().Be(2);
        bus.Transfers.Should().Be(2);
    }
}
