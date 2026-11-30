// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Tests;

/// <summary>
///  The machines that keep their VIAs' interrupts and outputs from one look to the next, looking again only at the
///  VIAs' next events or once something reads or changes them, against the VIAs polled every cycle.
/// </summary>
/// <remarks>
///  <para>
///   A kept interrupt that differs from the VIA's own on any cycle would reach the processor on another cycle than
///   polling every cycle delivered it. Each machine's kept value is taken before the VIA's own, so a missed look
///   shows before the VIA's catching up could hide it.
///  </para>
/// </remarks>
[TestClass]
public class ViaEventPollingTests
{
    /// <summary>
    ///  The VIC-20's IRQ (VIA 2) and NMI (VIA 1), and the serial lines VIA 2's CA2 and CB2 pull, under a program that
    ///  runs VIA 2's timer 1 free with PB7 toggling, VIA 1's timer 2 as one-shots for NMIs, VIA 2 shifting out on
    ///  CB2 and its CA2 moved by hand, while the test moves VIA 2's CA1 pin now and then for an interrupt from a pin.
    /// </summary>
    [TestMethod]
    public void Vic20InterruptsLandWhenPollingEveryCycleWould()
    {
        byte[] kernal = new byte[0x2000];
        byte[] program =
        [
            0x78,                   // E000 SEI
            0xA2, 0xFF,             // E001 LDX #$FF
            0x9A,                   // E003 TXS
            0xA9, 0xD8,             // E004 LDA #$D8        timer 1 free running on PB7, shifting out at the clock
            0x8D, 0x2B, 0x91,       // E006 STA $912B       VIA 2's ACR
            0xA9, 0xC2,             // E009 LDA #$C2
            0x8D, 0x2E, 0x91,       // E00B STA $912E       VIA 2's IER: timer 1 and CA1
            0xA9, 0x37,             // E00E LDA #$37
            0x8D, 0x24, 0x91,       // E010 STA $9124       timer 1's latch, low
            0xA9, 0x01,             // E013 LDA #$01
            0x8D, 0x25, 0x91,       // E015 STA $9125       timer 1's high byte: runs from $0137
            0xA9, 0xA0,             // E018 LDA #$A0
            0x8D, 0x1E, 0x91,       // E01A STA $911E       VIA 1's IER: timer 2
            0xA9, 0x90,             // E01D LDA #$90
            0x8D, 0x18, 0x91,       // E01F STA $9118       VIA 1's timer 2, low
            0xA9, 0x02,             // E022 LDA #$02
            0x8D, 0x19, 0x91,       // E024 STA $9119       VIA 1's timer 2, high: runs from $0290
            0x58,                   // E027 CLI
            0xE8,                   // E028 INX
            0x8E, 0x2A, 0x91,       // E029 STX $912A       VIA 2 shifts X out on CB2
            0x8A,                   // E02C TXA
            0x29, 0x02,             // E02D AND #$02
            0x09, 0x0C,             // E02F ORA #$0C
            0x8D, 0x2C, 0x91,       // E031 STA $912C       VIA 2's CA2 low or high by hand
            0xA0, 0x20,             // E034 LDY #$20
            0x88,                   // E036 DEY
            0xD0, 0xFD,             // E037 BNE $E036
            0x4C, 0x28, 0xE0,       // E039 JMP $E028
            0x48,                   // E03C PHA             IRQ
            0xAD, 0x24, 0x91,       // E03D LDA $9124       clears timer 1's flag
            0x68,                   // E040 PLA
            0x40,                   // E041 RTI
            0x48,                   // E042 PHA             NMI
            0xA9, 0x02,             // E043 LDA #$02
            0x8D, 0x19, 0x91,       // E045 STA $9119       restarts timer 2, clearing its flag
            0x68,                   // E048 PLA
            0x40                    // E049 RTI
        ];

        program.CopyTo(kernal, 0);
        kernal[0x1FFA] = 0x42;
        kernal[0x1FFB] = 0xE0;
        kernal[0x1FFC] = 0x00;
        kernal[0x1FFD] = 0xE0;
        kernal[0x1FFE] = 0x3C;
        kernal[0x1FFF] = 0xE0;

        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], kernal, new byte[0x1000]));
        machine.Reset();
        Vic20Bus bus = machine.Bus;
        int irqs = 0;
        int nmis = 0;
        int pinInterrupts = 0;
        bool lastIrq = false;
        bool lastNmi = false;
        for (int cycle = 0; cycle < 300_000; cycle++)
        {
            bool irq = bus.InterruptRequested;
            bool nmi = bus.NonMaskableInterruptRequested;
            irq.Should().Be(bus.Via2.InterruptRequested, $"VIA 2's interrupt on cycle {cycle}");
            nmi.Should().Be(bus.Via1.InterruptRequested, $"VIA 1's interrupt on cycle {cycle}");
            if (irq && !lastIrq) { irqs++; }
            if (nmi && !lastNmi) { nmis++; }
            lastIrq = irq;
            lastNmi = nmi;

            machine.StepCycle();

            // CA1 pulled away from the cassette's level, which the next cycle puts back: one of the two edges sets
            // CA1's flag, an interrupt from a pin rather than a register, which the IRQ handler leaves set, so the
            // processor takes it again and again until reading port A clears it a while later.
            if (cycle % 997 == 0) { bus.Via2.CA1 = !bus.Via2.CA1; }
            if (cycle % 997 == 60)
            {
                if ((bus.Via2.Peek(13) & 2) != 0) { pinInterrupts++; }
                bus.Via2.Read(1);
            }

            bus.Clock.Should().Be(!bus.Via2.CA2Output, $"CLK after cycle {cycle}");
            bus.Data.Should().Be(!bus.Via2.CB2Output, $"DATA after cycle {cycle}");
        }

        irqs.Should().BeGreaterThan(500, "timer 1 runs out every 313 cycles");
        pinInterrupts.Should().BeGreaterThan(250, "each pull of CA1 sets its flag");
        nmis.Should().BeGreaterThan(200, "timer 2 runs out about every 700 cycles");
    }

    /// <summary>
    ///  The Mockingboard's interrupt against two VIAs ticked every cycle, under random register accesses with timers
    ///  short enough to run out often and long silences between some of them.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void MockingboardInterruptLandsWhenPollingEveryCycleWould(int seed)
    {
        Random random = new(seed);
        Mockingboard card = new();
        // The card's pins float high, as they were when it reset.
        ReferenceVia6522 left = new() { PortAInput = 255, PortBInput = 255 };
        ReferenceVia6522 right = new() { PortAInput = 255, PortBInput = 255 };
        left.Reset();
        right.Reset();
        int interrupts = 0;
        bool last = false;
        for (int cycle = 0; cycle < 400_000; cycle++)
        {
            if (random.Next(40) == 0)
            {
                bool toRight = random.Next(2) == 0;
                byte register = (byte)random.Next(16);
                byte offset = (byte)(register | (toRight ? 128 : 0));
                ReferenceVia6522 reference = toRight ? right : left;
                if (random.Next(3) == 0)
                {
                    card.Read(offset).Should().Be(reference.Read(register), $"register {offset:X2} on cycle {cycle}");
                }
                else
                {
                    byte value = register switch
                    {
                        // Port B's low bits are the sound chip's controls, whose reads would drive port A; kept
                        // inactive, as the references have no sound chip.
                        0 => (byte)(random.Next(256) | 4),
                        2 => (byte)(random.Next(256) & 0xF8),
                        4 or 6 or 8 => (byte)random.Next(random.Next(4) == 0 ? 256 : 40),
                        5 or 7 or 9 => random.Next(16) == 0 ? (byte)random.Next(256) : (byte)0,
                        _ => (byte)random.Next(256)
                    };

                    card.Write(offset, value);
                    reference.Write(register, value);
                }
            }

            bool interrupt = card.InterruptRequested;
            interrupt.Should().Be(left.InterruptRequested || right.InterruptRequested, $"the interrupt on cycle {cycle}");
            if (interrupt && !last) { interrupts++; }
            last = interrupt;

            card.Tick();
            left.Tick();
            right.Tick();
        }

        interrupts.Should().BeGreaterThan(100, "the timers run out often with interrupts enabled at random");
    }
}
