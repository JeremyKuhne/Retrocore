// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Tests;

public sealed partial class W65C816ProcessorTests
{
    /// <summary>
    ///  Every encoding retires in every M/X mode; for byte widths also check its independent clock count.
    /// </summary>
    /// <param name="emulation">The CPU's E bit.</param>
    /// <param name="status">Initial flags, with no taken-branch page crossings and IRQ masked.</param>
    [TestMethod]
    [DataRow(true, 0x34)]
    [DataRow(false, 0x34)]
    [DataRow(false, 0x24)]
    [DataRow(false, 0x14)]
    [DataRow(false, 0x04)]
    public void EveryOpcodeRetiresInEachMode(bool emulation, int status)
    {
        // WDC Table 5-7, with D=0, X=Y=0, zero operands, and C/Z/V/N clear.
        // Both move opcodes copy one byte; IRQ is asserted on WAI's second clock to begin the wake delay.
        ReadOnlySpan<string> emulationClocks =
        [
            "7674535632246465",
            "3557546624226475",
            "6684335642254465",
            "2557446624224475",
            "6624735632233465",
            "3557746624324475",
            "6664335642265465",
            "2557446624426475",
            "3644333622234445",
            "3657444625224555",
            "2624333622244445",
            "2557444624224445",
            "2634335622244465",
            "3557646624336475",
            "2634335622234465",
            "2557546624428475"
        ];

        for (int opcode = 0; opcode < 256; opcode++)
        {
            TestBus bus = new(
            [
                (0x128020, (byte)opcode), (0x128021, 0), (0x128022, 0), (0x128023, 0),
                (0, 0), (1, 0), (2, 0), (0x120000, 0), (0x120001, 0),
                (0x01FB, 0), (0x01FC, 0), (0x01FD, 0), (0x01FE, 0), (0x01FF, 0),
                (0xFFE4, 0), (0xFFE5, 0), (0xFFE6, 0), (0xFFE7, 0), (0xFFF4, 0), (0xFFF5, 0), (0xFFFE, 0), (0xFFFF, 0)
            ]);

            W65C816Processor<TestBus> cpu = new(bus)
            {
                Registers = new(0, 0, 0, 0x01FB, 0, 0, 0x12, 0x8020, (byte)status, emulation)
            };

            cpu.StepCycle();
            if (opcode == 0xCB) { cpu.IrqAsserted = true; }
            int clocks = 1;
            while ((!cpu.IsInstructionBoundary || cpu.PullsReadyLow) && clocks < 10)
            {
                cpu.StepCycle();
                clocks++;
            }

            cpu.IsInstructionBoundary.Should().BeTrue($"opcode ${opcode:X2} must retire (E={emulation}, P=${status:X2})");
            cpu.PullsReadyLow.Should().BeFalse($"opcode ${opcode:X2} must not stay held with the wake request asserted");
            if (status == 0x34)
            {
                int expected = emulationClocks[opcode >> 4][opcode & 0xF] - '0';
                if (!emulation && opcode is 0x00 or 0x02 or 0x40) { expected++; }
                clocks.Should().Be(expected, $"opcode ${opcode:X2} with E={emulation}");
            }
        }
    }
}
