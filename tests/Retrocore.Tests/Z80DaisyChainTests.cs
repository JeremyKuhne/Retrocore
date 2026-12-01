// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Z80 daisy chain's protocol: priority, the acknowledge, and <c>RETI</c> seen in the opcode fetches.
/// </summary>
[TestClass]
public class Z80DaisyChainTests
{
    /// <summary>
    ///  The first requesting device wins, and a device being serviced holds off those after it, but not those before.
    /// </summary>
    [TestMethod]
    public void PriorityFollowsTheChain()
    {
        FakeDaisyDevice first = new(0x10);
        FakeDaisyDevice second = new(0x20);
        Z80DaisyChain chain = new(first, second);
        chain.Request().Should().BeNull();

        second.Requesting = true;
        chain.Request().Should().Be(0x20);
        first.Requesting = true;
        chain.Request().Should().Be(0x10);

        chain.Observe(new ProcessorCycle { Operation = BusOperation.InterruptAcknowledge });
        first.Acknowledged.Should().Be(1);
        second.Acknowledged.Should().Be(0);
        chain.Request().Should().BeNull("the first device's service holds off the second");
    }

    /// <summary>
    ///  A device before one being serviced interrupts it; <c>RETI</c> then ends the higher service, and the lower one
    ///  goes on.
    /// </summary>
    [TestMethod]
    public void HigherDeviceInterruptsALowerService()
    {
        FakeDaisyDevice first = new(0x10);
        FakeDaisyDevice second = new(0x20);
        Z80DaisyChain chain = new(first, second);
        second.Requesting = true;
        chain.Request().Should().Be(0x20);
        Acknowledge(chain);

        first.Requesting = true;
        chain.Request().Should().Be(0x10, "a service holds off only the devices after it");
        Acknowledge(chain);
        first.InService.Should().BeTrue();
        second.InService.Should().BeTrue();

        Fetch(chain, 0xED);
        Fetch(chain, 0x4D);
        first.InService.Should().BeFalse("RETI ends the highest-priority service");
        second.InService.Should().BeTrue();
    }

    /// <summary>
    ///  Reading <see cref="Z80DaisyChain.PendingVector"/> gives what <see cref="Z80DaisyChain.Request"/> would, but
    ///  leaves the acknowledge with the device the last request found.
    /// </summary>
    [TestMethod]
    public void PendingVectorChangesNoAcknowledge()
    {
        FakeDaisyDevice first = new(0x10);
        FakeDaisyDevice second = new(0x20);
        Z80DaisyChain chain = new(first, second);
        second.Requesting = true;
        chain.PendingVector.Should().Be(0x20);
        chain.Request().Should().Be(0x20);

        first.Requesting = true;
        chain.PendingVector.Should().Be(0x10);
        Acknowledge(chain);
        second.Acknowledged.Should().Be(1);
        first.Acknowledged.Should().Be(0);
    }

    /// <summary>
    ///  An acknowledge goes to the device the last request found, even if another asks after it.
    /// </summary>
    [TestMethod]
    public void AcknowledgeGoesToTheRequestFound()
    {
        FakeDaisyDevice first = new(0x10);
        FakeDaisyDevice second = new(0x20);
        Z80DaisyChain chain = new(first, second);
        second.Requesting = true;
        chain.Request().Should().Be(0x20);

        first.Requesting = true;
        chain.Observe(new ProcessorCycle { Operation = BusOperation.InterruptAcknowledge });
        second.Acknowledged.Should().Be(1);
        first.Acknowledged.Should().Be(0);
    }

    /// <summary>
    ///  Opcode fetches of ED then 4D end the first service under way; an ED and 4D apart, or a 4D read as data, don't.
    /// </summary>
    [TestMethod]
    public void RetiEndsTheFirstService()
    {
        FakeDaisyDevice first = new(0x10);
        FakeDaisyDevice second = new(0x20);
        Z80DaisyChain chain = new(first, second);
        second.Requesting = true;
        chain.Request();
        chain.Observe(new ProcessorCycle { Operation = BusOperation.InterruptAcknowledge });
        second.InService.Should().BeTrue();

        Fetch(chain, 0xED);
        Fetch(chain, 0x00);
        Fetch(chain, 0x4D);
        second.InService.Should().BeTrue("the ED and 4D weren't one RETI");

        Fetch(chain, 0xED);
        chain.Observe(new ProcessorCycle { Operation = BusOperation.Read, Value = 0x4D });
        second.InService.Should().BeTrue("a data read isn't an opcode fetch, so the ED still waits");
        Fetch(chain, 0x4D);
        second.InService.Should().BeFalse();
    }

    /// <summary>
    ///  A second ED fetched after the first still waits for the 4D, as an ED ED pair is one instruction; and a
    ///  <c>RETI</c> with nothing being serviced ends nothing.
    /// </summary>
    [TestMethod]
    public void EdEdThen4DIsOneReti()
    {
        FakeDaisyDevice device = new(0x10);
        Z80DaisyChain chain = new(device);
        Fetch(chain, 0xED);
        Fetch(chain, 0x4D);
        device.Returned.Should().Be(0, "nothing was being serviced");

        device.Requesting = true;
        chain.Request();
        Acknowledge(chain);
        Fetch(chain, 0xED);
        Fetch(chain, 0xED);
        device.InService.Should().BeTrue("the second ED still waits for the 4D");
        Fetch(chain, 0x4D);
        device.InService.Should().BeFalse();
        device.Returned.Should().Be(1);
    }

    /// <summary>
    ///  A reset forgets a fetched ED.
    /// </summary>
    [TestMethod]
    public void ResetForgetsAnEd()
    {
        FakeDaisyDevice device = new(0x10);
        Z80DaisyChain chain = new(device);
        device.Requesting = true;
        chain.Request();
        chain.Observe(new ProcessorCycle { Operation = BusOperation.InterruptAcknowledge });

        Fetch(chain, 0xED);
        chain.Reset();
        Fetch(chain, 0x4D);
        device.InService.Should().BeTrue();
    }

    private static void Acknowledge(Z80DaisyChain chain) =>
        chain.Observe(new ProcessorCycle { Operation = BusOperation.InterruptAcknowledge });

    private static void Fetch(Z80DaisyChain chain, byte opcode) =>
        chain.Observe(new ProcessorCycle { Operation = BusOperation.Read, IsOpcodeFetch = true, Value = opcode });
}
