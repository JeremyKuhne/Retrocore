// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  When a CIA's interrupt reaches the 64's processor, on a kernal of the test's own, so it runs without ROM dumps.
/// </summary>
[TestClass]
public class C64InterruptTimingTests
{
    /// <summary>
    ///  From CIA 1's timer A flag to the processor seeing IRQ, then taking it: the processor sees IRQ a cycle after
    ///  the CIA drives it, and a 6526 drives it a cycle after the flag where an 8521 drives it with the flag, as
    ///  Lorenz's IMR and CIA programs measure.
    /// </summary>
    /// <param name="cia">The CIAs' revision.</param>
    /// <param name="cycles">The cycles from the flag to the processor's IRQ line.</param>
    [TestMethod]
    [DataRow(Cia6526Revision.Mos6526, Mos6526Cycles)]
    [DataRow(Cia6526Revision.Mos8521, Mos8521Cycles)]
    public void TimerInterruptReachesTheProcessor(Cia6526Revision cia, int cycles)
    {
        byte[] program =
        [
            0x78,                   // E000 SEI
            0xA9, 0x7F,             // E001 LDA #$7F
            0x8D, 0x0D, 0xDC,       // E003 STA $DC0D       no interrupts
            0xA9, 0x81,             // E006 LDA #$81
            0x8D, 0x0D, 0xDC,       // E008 STA $DC0D       timer A's
            0xA9, 0x40,             // E00B LDA #$40
            0x8D, 0x04, 0xDC,       // E00D STA $DC04
            0xA9, 0x00,             // E010 LDA #$00
            0x8D, 0x05, 0xDC,       // E012 STA $DC05       latch $0040
            0x58,                   // E015 CLI
            0xA9, 0x19,             // E016 LDA #$19
            0x8D, 0x0E, 0xDC,       // E018 STA $DC0E       start, load, one-shot
            0xEA,                   // E01B NOP
            0x4C, 0x1B, 0xE0        // E01C JMP $E01B
        ];

        C64Machine machine = C64MachineTests.LoopingMachine(cia, program);
        long flag = -1;
        long line = -1;
        for (long cycle = 0; cycle < 2000; cycle++)
        {
            machine.StepCycle();
            if (flag < 0 && (machine.Cia1.Peek(13) & 1) != 0)
            {
                flag = cycle;
            }

            if (line < 0 && (machine.Processor.Signals & ProcessorSignals.InterruptRequest) != 0)
            {
                line = cycle;
            }

            if (machine.LastCycle.Address == 0xFFFE)
            {
                flag.Should().BeGreaterThan(0);
                (line - flag).Should().Be(cycles);
                return;
            }
        }

        Assert.Fail("No interrupt came.");
    }

    // As measured, the cycle a look at the CIA after a step finds the flag counting as the first: the 6526 drives IRQ
    // a cycle later than the 8521, and the processor sees either a cycle after it is driven.
    private const int Mos6526Cycles = 3;
    private const int Mos8521Cycles = 2;
}
