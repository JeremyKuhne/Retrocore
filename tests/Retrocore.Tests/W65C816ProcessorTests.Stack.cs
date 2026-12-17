// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  M and X independently select the stack width, and word pushes write high before low.
    /// </summary>
    [TestMethod]
    public void StackTransfersRespectIndependentWidthsAndByteOrder()
    {
        TestBus bus = new([(0x128000, 0x48), (0x128001, 0xDA), (0x128002, 0xFA), (0x128003, 0x68)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0x9ABC, 0x80, 0, 0x2000, 0, 0x34, 0x12, 0x8000, 0x10, Emulation: false)
        };

        Clock(cpu, 4);
        cpu.LastCycle.Address.Should().Be(0x1FFFu);
        bus.ValueAt(0x2000).Should().Be(0x9A);
        bus.ValueAt(0x1FFF).Should().Be(0xBC);
        Clock(cpu, 3);
        bus.ValueAt(0x1FFE).Should().Be(0x80);
        Clock(cpu, 4);
        cpu.Registers.X.Should().Be(0x80);
        Clock(cpu, 5);
        cpu.Registers.Accumulator.Should().Be(0x9ABC);
        cpu.Registers.Status.Should().Be(0x90);
        cpu.Registers.StackPointer.Should().Be(0x2000);
    }

    /// <summary>
    ///  PEI fetches the second pointer byte in bank zero after a page seam, and charges D's low-byte penalty.
    /// </summary>
    /// <param name="directPage">The direct-page register.</param>
    /// <param name="offset">The encoded offset selecting $12FF.</param>
    /// <param name="cycles">The clock count from WDC Table 5-7, row 22e and note 2.</param>
    [TestMethod]
    [DataRow(0x1200, 0xFF, 6)]
    [DataRow(0x1201, 0xFE, 7)]
    public void PushEffectiveIndirectReadsAcrossDirectPageEnd(int directPage, int offset, int cycles)
    {
        TestBus bus = new([(0x128000, 0xD4), (0x128001, (byte)offset), (0x12FF, 0x78), (0x1300, 0x56)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, (ushort)directPage, 0x34, 0x12, 0x8000, 0x34, Emulation: true)
        };

        Clock(cpu, cycles);
        cpu.Registers.StackPointer.Should().Be(0x01FD);
        bus.ValueAt(0x01FF).Should().Be(0x56);
        bus.ValueAt(0x01FE).Should().Be(0x78);
        bus.Transfers.Should().Be(6);
    }

    /// <summary>
    ///  PEA pushes the literal word and PER pushes a PC-relative word; neither changes PBR or jumps.
    /// </summary>
    [TestMethod]
    public void EffectiveAddressPushesDoNotTransferControl()
    {
        TestBus bus = new(
        [
            (0x12FFFA, 0xF4), (0x12FFFB, 0x34), (0x12FFFC, 0xFF),
            (0x12FFFD, 0x62), (0x12FFFE, 0xFC), (0x12FFFF, 0xFF)
        ]);

        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x01FF, 0, 0, 0x12, 0xFFFA, 0x34, Emulation: true)
        };

        Clock(cpu, 5);
        bus.ValueAt(0x01FF).Should().Be(0xFF);
        bus.ValueAt(0x01FE).Should().Be(0x34);
        Clock(cpu, 6);
        bus.ValueAt(0x01FD).Should().Be(0xFF);
        bus.ValueAt(0x01FC).Should().Be(0xFC);
        cpu.Registers.ProgramCounter.Should().Be(0);
        cpu.Registers.ProgramBank.Should().Be(0x12);
    }

    /// <summary>
    ///  PHD can write outside page one during its two-byte push, then restores the emulation stack page.
    /// </summary>
    [TestMethod]
    public void PushDirectPageUsesFullStackAddressingInEmulation()
    {
        TestBus bus = new([(0x128000, 0x0B)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0, 0, 0, 0x0100, 0x3456, 0, 0x12, 0x8000, 0x34, Emulation: true)
        };

        Clock(cpu, 4);
        bus.ValueAt(0x0100).Should().Be(0x34);
        bus.ValueAt(0x00FF).Should().Be(0x56);
        cpu.Registers.StackPointer.Should().Be(0x01FE);
    }

    /// <summary>
    ///  PLB carries out of page one for its read, unlike PLA, but both leave S normalized on retirement.
    /// </summary>
    /// <param name="pullBank">Whether the instruction is PLB rather than PLA.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void EmulationPullBankCarriesBeyondTheStackPage(bool pullBank)
    {
        TestBus bus = new([(0, pullBank ? (byte)0xAB : (byte)0x68), (0x0100, 0x33), (0x0200, 0x80)]);
        W65C816Processor<TestBus> cpu = new(bus)
        {
            Registers = new(0xA155, 0, 0, 0x01FF, 0, 0x12, 0, 0, 0x34, Emulation: true)
        };

        Clock(cpu, 4);
        cpu.LastCycle.Address.Should().Be(pullBank ? 0x0200u : 0x0100u);
        cpu.Registers.DataBank.Should().Be(pullBank ? (byte)0x80 : (byte)0x12);
        cpu.Registers.Accumulator.Should().Be(pullBank ? (ushort)0xA155 : (ushort)0xA133);
        cpu.Registers.Status.Should().Be(pullBank ? (byte)0xB4 : (byte)0x34);
        cpu.Registers.StackPointer.Should().Be(0x0100);
    }
}
