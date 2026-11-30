// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The 64, which keeps its CIAs' interrupts from one look to the next, looking again only at the CIAs' next events or
///  once something reads or changes them, against the CIAs polled every cycle.
/// </summary>
/// <remarks>
///  <para>
///   A kept interrupt that differs from the CIA's own on any cycle would reach the processor on another cycle than
///   polling every cycle delivered it. Two machines run in step: one left to its kept interrupts, and one whose CIAs
///   the test asks for their interrupts every cycle, as the 64 did before it kept them. Asking a CIA with an event
///   due catches it up and wakes the clock, which would hide a missed look on the machine asked. Whether the CIA's own
///   events come on the right cycles is <see cref="Cia6526LazyTimerTests"/>'s to show.
///  </para>
/// </remarks>
[TestClass]
public class CiaEventPollingTests
{
    /// <summary>
    ///  The 64's IRQ (CIA 1 and the VIC-II) and NMI (CIA 2) under a program that runs CIA 1's timer A continuously
    ///  with PB6 toggling and CIA 2's timer B as one-shots for NMIs, while the test pulls CIA 1's FLAG pin now and then
    ///  for an interrupt from a pin.
    /// </summary>
    [TestMethod]
    public void C64InterruptsLandWhenPollingEveryCycleWould()
    {
        byte[] kernal = new byte[0x2000];
        byte[] program =
        [
            0x78,                   // E000 SEI
            0xA2, 0xFF,             // E001 LDX #$FF
            0x9A,                   // E003 TXS
            0xA9, 0x91,             // E004 LDA #$91
            0x8D, 0x0D, 0xDC,       // E006 STA $DC0D       CIA 1's mask: timer A and FLAG
            0xA9, 0x37,             // E009 LDA #$37
            0x8D, 0x04, 0xDC,       // E00B STA $DC04       timer A's latch, low
            0xA9, 0x01,             // E00E LDA #$01
            0x8D, 0x05, 0xDC,       // E010 STA $DC05       timer A's latch, high: $0137
            0xA9, 0x17,             // E013 LDA #$17
            0x8D, 0x0E, 0xDC,       // E015 STA $DC0E       start, load, continuous, PB6 toggling
            0xA9, 0x82,             // E018 LDA #$82
            0x8D, 0x0D, 0xDD,       // E01A STA $DD0D       CIA 2's mask: timer B
            0xA9, 0x90,             // E01D LDA #$90
            0x8D, 0x06, 0xDD,       // E01F STA $DD06       timer B's latch, low
            0xA9, 0x02,             // E022 LDA #$02
            0x8D, 0x07, 0xDD,       // E024 STA $DD07       timer B's latch, high: $0290
            0xA9, 0x19,             // E027 LDA #$19
            0x8D, 0x0F, 0xDD,       // E029 STA $DD0F       start, load, one-shot
            0x58,                   // E02C CLI
            0xE8,                   // E02D INX
            0x8E, 0x0C, 0xDC,       // E02E STX $DC0C       CIA 1's serial data register
            0xA0, 0x20,             // E031 LDY #$20
            0x88,                   // E033 DEY
            0xD0, 0xFD,             // E034 BNE $E033
            0x4C, 0x2D, 0xE0,       // E036 JMP $E02D
            0x48,                   // E039 PHA             IRQ
            0xAD, 0x0D, 0xDC,       // E03A LDA $DC0D       clears CIA 1's flags
            0x68,                   // E03D PLA
            0x40,                   // E03E RTI
            0x48,                   // E03F PHA             NMI
            0xAD, 0x0D, 0xDD,       // E040 LDA $DD0D       clears CIA 2's flags
            0xA9, 0x19,             // E043 LDA #$19
            0x8D, 0x0F, 0xDD,       // E045 STA $DD0F       timer B loaded and started again
            0x68,                   // E048 PLA
            0x40                    // E049 RTI
        ];

        program.CopyTo(kernal, 0);
        kernal[0x1FFA] = 0x3F;
        kernal[0x1FFB] = 0xE0;
        kernal[0x1FFC] = 0x00;
        kernal[0x1FFD] = 0xE0;
        kernal[0x1FFE] = 0x39;
        kernal[0x1FFF] = 0xE0;

        C64Roms roms = new(new byte[0x2000], kernal, new byte[0x1000]);
        C64Machine machine = new(roms);
        C64Machine polled = new(roms);
        machine.Reset();
        polled.Reset();
        C64Bus bus = machine.Bus;
        int irqs = 0;
        int nmis = 0;
        int pinInterrupts = 0;
        bool lastIrq = false;
        bool lastNmi = false;
        for (int cycle = 0; cycle < 300_000; cycle++)
        {
            bool irq = bus.InterruptRequested;
            bool nmi = bus.NonMaskableInterruptRequested;
            bool polledIrq = polled.Cia1.InterruptRequested || polled.Vic.InterruptRequested;
            irq.Should().Be(polledIrq, $"the IRQ on cycle {cycle}");
            nmi.Should().Be(polled.Cia2.InterruptRequested, $"the NMI on cycle {cycle}");
            if (irq && !lastIrq) { irqs++; }
            if (nmi && !lastNmi) { nmis++; }
            lastIrq = irq;
            lastNmi = nmi;

            machine.StepCycle();
            polled.StepCycle();

            // FLAG's falling edge sets its flag, an interrupt from a pin rather than a register.
            if (cycle % 997 == 0)
            {
                bool falling = machine.Cia1.Flag;
                machine.Cia1.Flag = !falling;
                polled.Cia1.Flag = !falling;
                if (falling && (polled.Cia1.Peek(13) & 16) != 0) { pinInterrupts++; }
            }
        }

        irqs.Should().BeGreaterThan(500, "timer A runs out every 312 cycles");
        nmis.Should().BeGreaterThan(200, "timer B runs out about every 700 cycles");
        pinInterrupts.Should().BeGreaterThan(100, "every other pull of FLAG falls");
    }
}
