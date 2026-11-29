// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The CTC's place in the Z80 daisy chain: which channel an acknowledge serves, which a RETI ends, and what a channel
///  in service holds off.
/// </summary>
[TestClass]
public class Z80CtcTests
{
    /// <summary>
    ///  A higher-priority channel nests over a lower one in service, and blocks lower ones while it is served; each RETI
    ///  ends the highest-priority channel in service, and the device is out of service after the last.
    /// </summary>
    [TestMethod]
    public void InterruptsNestByPriorityAndRetiEndsTheHighest()
    {
        Z80Ctc ctc = new();
        IZ80DaisyDevice daisy = ctc;
        ctc.Write(0, 0x40);

        daisy.InService.Should().BeFalse();
        daisy.PendingVector.Should().BeNull();

        Interrupt(ctc, 2);
        daisy.PendingVector.Should().Be(0x44);
        daisy.Acknowledge();
        daisy.InService.Should().BeTrue();
        daisy.PendingVector.Should().BeNull();

        // Channel 3 is below channel 2 in service, so it waits; channel 0 is above it, so it nests.
        Interrupt(ctc, 3);
        daisy.PendingVector.Should().BeNull();
        Interrupt(ctc, 0);
        daisy.PendingVector.Should().Be(0x40);
        daisy.Acknowledge();
        daisy.PendingVector.Should().BeNull();

        // The first RETI ends channel 0; channel 2 still holds channel 3 off.
        daisy.ReturnFromInterrupt();
        daisy.InService.Should().BeTrue();
        daisy.PendingVector.Should().BeNull();

        // The second ends channel 2, and channel 3 can interrupt.
        daisy.ReturnFromInterrupt();
        daisy.InService.Should().BeFalse();
        daisy.PendingVector.Should().Be(0x46);
        daisy.Acknowledge();
        daisy.InService.Should().BeTrue();
        daisy.ReturnFromInterrupt();
        daisy.InService.Should().BeFalse();

        // A RETI with nothing in service changes nothing.
        daisy.ReturnFromInterrupt();
        daisy.InService.Should().BeFalse();
        daisy.PendingVector.Should().BeNull();
    }

    // Runs a channel as a timer with interrupts on and a time constant of 1, until its count reaches zero.
    private static void Interrupt(Z80Ctc ctc, int channel)
    {
        ctc.Write(channel, 0x87);
        ctc.Write(channel, 1);
        for (int clock = 0; clock < 16; clock++) { ctc.Tick(); }

        // Stop it so later ticks don't interrupt again.
        ctc.Write(channel, 0x83);
    }
}
