// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Z80 PIO's bit control mode (mode 3), as Zilog's Z80-PIO Technical Manual (1977) describes it: "A Mode 3
///  interrupt will be generated only if the result of a Mode 3 logical operation changes from false to true"
///  (section 5.4).
/// </summary>
[TestClass]
public sealed class Z80PioTests
{
    /// <summary>
    ///  Port A set up as TRSDOS on the Model II sets it, watching bit 0 (the FD1791's INTRQ), active high, with the
    ///  mask following, while INTRQ is already high: the port does not interrupt until INTRQ falls and rises again.
    /// </summary>
    [TestMethod]
    public void ConditionAlreadyTrueDoesNotInterrupt()
    {
        byte input = 0x01;
        Z80Pio pio = new(() => input, () => 0xFF);
        SetUpPortA(pio);
        Tick(pio);
        pio.PendingVector.Should().BeNull("the condition held when the mask was written and has not changed");

        input = 0x00;
        Tick(pio);
        pio.PendingVector.Should().BeNull();
        input = 0x01;
        Tick(pio);
        pio.PendingVector.Should().Be(0xB2, "INTRQ rose");
    }

    /// <summary>
    ///  With the condition false when the mask is written, the port interrupts when it becomes true, and not again
    ///  while it stays true.
    /// </summary>
    [TestMethod]
    public void ConditionBecomingTrueInterruptsOnce()
    {
        byte input = 0x00;
        Z80Pio pio = new(() => input, () => 0xFF);
        SetUpPortA(pio);
        Tick(pio);
        pio.PendingVector.Should().BeNull();

        input = 0x01;
        Tick(pio);
        pio.PendingVector.Should().Be(0xB2);
        IZ80DaisyDevice device = pio;
        device.Acknowledge();
        device.ReturnFromInterrupt();
        Tick(pio);
        pio.PendingVector.Should().BeNull("the condition has not changed");

        input = 0x03;
        Tick(pio);
        pio.PendingVector.Should().BeNull("an unwatched bit changing leaves the condition true");
    }

    /// <summary>
    ///  Re-enabling the interrupt with an interrupt control word, without a mask, while the condition holds does not
    ///  interrupt either.
    /// </summary>
    [TestMethod]
    public void ReenablingWhileTrueDoesNotInterrupt()
    {
        byte input = 0x01;
        Z80Pio pio = new(() => input, () => 0xFF);
        SetUpPortA(pio);
        pio.Write(2, 0x27);
        Tick(pio);
        pio.Write(2, 0xA7);
        Tick(pio);
        pio.PendingVector.Should().BeNull();
    }

    /// <summary>
    ///  The condition becoming true while the port's interrupt is disabled leaves an interrupt pending, which reaches
    ///  the CPU once the port is enabled ("If an interrupt is pending when the enable flag is set, it will then be
    ///  enabled onto the CPU interrupt request line", section 4.4); an interrupt control word with the mask following
    ///  resets it.
    /// </summary>
    [TestMethod]
    public void PendingInterruptWaitsWhileDisabled()
    {
        byte input = 0x00;
        Z80Pio pio = new(() => input, () => 0xFF);
        SetUpPortA(pio);
        pio.Write(2, 0x03);
        input = 0x01;
        Tick(pio);
        pio.PendingVector.Should().BeNull("the interrupt is disabled");
        pio.Write(2, 0x83);
        pio.PendingVector.Should().Be(0xB2, "INTRQ rose while it was disabled");

        pio.Write(2, 0xB7);
        pio.PendingVector.Should().BeNull("the mask follows, which resets the pending interrupt");
        pio.Write(2, 0xFE);
        Tick(pio);
        pio.PendingVector.Should().BeNull();
    }

    /// <summary>
    ///  Between an interrupt control word whose mask follows and the mask, the port latches no interrupt, though its
    ///  old mask's condition becomes true: "interrupts are enabled by the rising edge of the first M1 following the
    ///  setting of the mask" (section 7.2).
    /// </summary>
    [TestMethod]
    public void NothingLatchesUntilTheMask()
    {
        byte input = 0x00;
        Z80Pio pio = new(() => input, () => 0xFF);
        SetUpPortA(pio);
        pio.Write(2, 0xB7);
        input = 0x01;
        Tick(pio);
        pio.PendingVector.Should().BeNull("the mask has not been written");
        pio.Write(2, 0xFE);
        Tick(pio);
        pio.PendingVector.Should().BeNull("the condition held when the mask was written");
        input = 0x00;
        Tick(pio);
        input = 0x01;
        Tick(pio);
        pio.PendingVector.Should().Be(0xB2);
    }

    /// <summary>
    ///  The end of a strobe pulse on port B in output mode interrupts with its vector, and in input mode doesn't.
    /// </summary>
    [TestMethod]
    public void StrobeInterruptsForAnOutputPort()
    {
        Z80Pio pio = new(() => 0xFF, () => 0xFF);
        pio.Write(3, 0xB4);
        pio.Write(3, 0x0F);
        pio.StrobeB();
        pio.PendingVector.Should().BeNull("the interrupt is disabled");
        pio.Write(3, 0x83);
        pio.PendingVector.Should().Be(0xB4);
        pio.Write(3, 0x4F);
        pio.Write(3, 0x97);
        pio.Write(3, 0xFF);
        pio.StrobeB();
        pio.PendingVector.Should().BeNull("the port is an input");
    }

    // Port A: vector $B2, bit control mode with bit 3 an output, interrupt enabled, OR, active high, the mask
    // following, watching bit 0.
    private static void SetUpPortA(Z80Pio pio)
    {
        pio.Write(2, 0xB2);
        pio.Write(2, 0xCF);
        pio.Write(2, 0xF7);
        pio.Write(2, 0xB7);
        pio.Write(2, 0xFE);
    }

    private static void Tick(Z80Pio pio)
    {
        for (int i = 0; i < 4; i++) { pio.Tick(); }
    }
}
