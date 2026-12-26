// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The 8259A interrupt controller, against Intel's data sheet.
/// </summary>
[TestClass]
public sealed class Pic8259Tests
{
    private static Pic8259 Create(byte first = 0x13, byte modes = 0x01)
    {
        Pic8259 chip = new();
        chip.Write(0, first);
        chip.Write(1, 0x08);
        if ((first & 2) == 0) { chip.Write(1, 0x00); }
        if ((first & 1) != 0) { chip.Write(1, modes); }
        return chip;
    }

    private static void Pulse(Pic8259 chip, int line)
    {
        chip.SetRequest(line, level: false);
        chip.SetRequest(line, level: true);
    }

    private static byte Take(Pic8259 chip)
    {
        chip.Acknowledge().Should().Be(0xFF);
        return chip.Acknowledge();
    }

    /// <summary>
    ///  An edge gives one interrupt: its vector, its bit in service, and no second one while the line stays high.
    /// </summary>
    [TestMethod]
    public void AnEdgeInterruptsOnce()
    {
        Pic8259 chip = Create();
        chip.Interrupt.Should().BeFalse();
        Pulse(chip, 3);
        chip.Interrupt.Should().BeTrue();
        chip.Read(0).Should().Be(0x08);
        Take(chip).Should().Be(0x0B);
        chip.InService.Should().Be(0x08);
        chip.Requests.Should().Be(0);

        chip.Write(0, 0x20);
        chip.InService.Should().Be(0);
        chip.Interrupt.Should().BeFalse();

        Pulse(chip, 3);
        chip.Interrupt.Should().BeTrue();
    }

    /// <summary>
    ///  A level triggered line asks again after its interrupt ends for as long as it is high.
    /// </summary>
    [TestMethod]
    public void ALevelInterruptsUntilItDrops()
    {
        Pic8259 chip = Create(first: 0x1B);
        chip.SetRequest(2, level: true);
        Take(chip).Should().Be(0x0A);
        chip.Interrupt.Should().BeFalse();
        chip.Write(0, 0x20);
        chip.Interrupt.Should().BeTrue();
        chip.SetRequest(2, level: false);
        chip.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  A line that was high when the chip was initialized is no edge, and nothing interrupts before the last word.
    /// </summary>
    [TestMethod]
    public void InitializationNeedsANewEdge()
    {
        Pic8259 chip = new();
        chip.SetRequest(0, level: true);
        chip.Write(0, 0x13);
        chip.Write(1, 0x08);
        chip.SetRequest(1, level: true);
        chip.Interrupt.Should().BeFalse();
        chip.Write(1, 0x01);
        chip.Interrupt.Should().BeTrue();
        chip.Requests.Should().Be(0x02);
    }

    /// <summary>
    ///  A request that drops before it is acknowledged gives line 7's vector with nothing in service.
    /// </summary>
    [TestMethod]
    public void ALostRequestIsLineSeven()
    {
        Pic8259 chip = Create();
        Pulse(chip, 1);
        chip.SetRequest(1, level: false);
        chip.Interrupt.Should().BeFalse();
        Take(chip).Should().Be(0x0F);
        chip.InService.Should().Be(0);
    }

    /// <summary>
    ///  Higher lines interrupt a service, lower ones wait for its end, and the mask holds a line back without losing it.
    /// </summary>
    [TestMethod]
    public void PrioritiesNest()
    {
        Pic8259 chip = Create();
        Pulse(chip, 4);
        Take(chip).Should().Be(0x0C);
        Pulse(chip, 6);
        chip.Interrupt.Should().BeFalse();
        Pulse(chip, 1);
        Take(chip).Should().Be(0x09);
        chip.Write(0, 0x0B);
        chip.Read(0).Should().Be(0x12);
        chip.Write(0, 0x0A);
        chip.Read(0).Should().Be(0x40);

        chip.Write(0, 0x20);
        chip.InService.Should().Be(0x10);
        chip.Write(1, 0x40);
        chip.Read(1).Should().Be(0x40);
        chip.Write(0, 0x64);
        chip.InService.Should().Be(0);
        chip.Interrupt.Should().BeFalse();
        chip.Write(1, 0x00);
        chip.Interrupt.Should().BeTrue();
    }

    /// <summary>
    ///  The rotations: at an end, at a named end, by command, and at each automatic end.
    /// </summary>
    [TestMethod]
    public void PrioritiesRotate()
    {
        Pic8259 chip = Create();
        Pulse(chip, 4);
        Pulse(chip, 6);
        Take(chip).Should().Be(0x0C);
        chip.Write(0, 0xA0);
        Pulse(chip, 4);
        Take(chip).Should().Be(0x0E);
        chip.Write(0, 0xE6);
        Take(chip).Should().Be(0x0C);
        chip.Write(0, 0x20);

        chip.Write(0, 0xC2);
        Pulse(chip, 0);
        Pulse(chip, 3);
        Take(chip).Should().Be(0x0B);

        chip = Create(modes: 0x03);
        chip.Write(0, 0x80);
        Pulse(chip, 0);
        Take(chip).Should().Be(0x08);
        chip.InService.Should().Be(0);
        Pulse(chip, 0);
        Pulse(chip, 1);
        Take(chip).Should().Be(0x09);
    }

    /// <summary>
    ///  In the special mask mode a masked line's service holds nothing back, and a plain end passes over it.
    /// </summary>
    [TestMethod]
    public void TheSpecialMaskLetsLowerLinesIn()
    {
        Pic8259 chip = Create();
        Pulse(chip, 2);
        Take(chip).Should().Be(0x0A);
        Pulse(chip, 5);
        chip.Write(1, 0x04);
        chip.Interrupt.Should().BeFalse();
        chip.Write(0, 0x68);
        chip.Interrupt.Should().BeTrue();
        Take(chip).Should().Be(0x0D);
        chip.Write(0, 0x20);
        chip.InService.Should().Be(0x04);
        chip.Write(0, 0x48);
        chip.Write(0, 0x20);
        chip.InService.Should().Be(0);
    }

    /// <summary>
    ///  A poll takes the highest request that stood when it was asked for, on a read of either register.
    /// </summary>
    [TestMethod]
    public void APollTakesARequest()
    {
        Pic8259 chip = Create();
        Pulse(chip, 5);
        chip.Write(0, 0x0C);
        Pulse(chip, 1);
        chip.Peek(1).Should().Be(0x85);
        chip.Read(1).Should().Be(0x85);
        chip.InService.Should().Be(0x20);
        chip.Read(1).Should().Be(0x00);
        chip.Write(0, 0x20);
        chip.SetRequest(1, level: false);
        chip.Write(0, 0x0C);
        chip.Read(0).Should().Be(0x07);
        chip.InService.Should().Be(0);
    }

    /// <summary>
    ///  A polled request that drops before the read is still given, and its line's next edge is a new one; a third
    ///  operation command word without a poll calls an earlier one off.
    /// </summary>
    [TestMethod]
    public void APollKeepsTheNextEdge()
    {
        Pic8259 chip = Create();
        Pulse(chip, 5);
        chip.Write(0, 0x0C);
        chip.SetRequest(5, level: false);
        chip.Read(0).Should().Be(0x85);
        chip.Write(0, 0x20);
        chip.SetRequest(5, level: true);
        chip.Interrupt.Should().BeTrue();

        chip.Write(0, 0x0C);
        chip.Write(0, 0x0B);
        chip.Read(0).Should().Be(0x00);
        chip.Interrupt.Should().BeTrue();
    }

    /// <summary>
    ///  An 8080 gets a <c>CALL</c>, to addresses 8 or 4 bytes apart.
    /// </summary>
    /// <param name="first">The first initialization word.</param>
    /// <param name="low">The address's low byte.</param>
    [TestMethod]
    [DataRow((byte)0xF2, (byte)0xE8)]
    [DataRow((byte)0xF6, (byte)0xF4)]
    public void An8080GetsACall(byte first, byte low)
    {
        Pic8259 chip = Create(first);
        Pulse(chip, 5);
        chip.Acknowledge().Should().Be(0xCD);
        chip.Acknowledge().Should().Be(low);
        chip.Acknowledge().Should().Be(0x08);
        chip.InService.Should().Be(0x20);
        chip.Interrupt.Should().BeFalse();
    }

    private static (Pic8259 Master, Pic8259 Slave) CreatePair(byte masterModes = 0x01)
    {
        Pic8259 master = new();
        Pic8259 slave = new(isMaster: false);
        master.Attach(2, slave);
        master.Write(0, 0x11);
        master.Write(1, 0x08);
        master.Write(1, 0x04);
        master.Write(1, masterModes);
        slave.Write(0, 0x11);
        slave.Write(1, 0x70);
        slave.Write(1, 0x02);
        slave.Write(1, 0x01);
        return (master, slave);
    }

    /// <summary>
    ///  A slave gives the vector for its own lines, and each controller needs its own end. A second request of the
    ///  slave's, waiting while the first is taken, is a new edge to the master.
    /// </summary>
    [TestMethod]
    public void ASlaveGivesItsVector()
    {
        (Pic8259 master, Pic8259 slave) = CreatePair();
        Pulse(slave, 6);
        Pulse(slave, 0);
        master.Interrupt.Should().BeTrue();
        Take(master).Should().Be(0x70);
        master.InService.Should().Be(0x04);
        slave.InService.Should().Be(0x01);
        slave.Write(0, 0x20);
        master.Interrupt.Should().BeFalse();
        master.Write(0, 0x20);
        Take(master).Should().Be(0x76);
        slave.Write(0, 0x20);
        master.Write(0, 0x20);

        Pulse(master, 1);
        Take(master).Should().Be(0x09);
        slave.InService.Should().Be(0);
    }

    /// <summary>
    ///  Both chips keep INT high between INTA pulses even after their request was taken or masked.
    /// </summary>
    [TestMethod]
    public void ASlaveKeepsIntHighDuringAcknowledge()
    {
        (Pic8259 master, Pic8259 slave) = CreatePair();
        Pulse(slave, 6);
        master.Acknowledge().Should().Be(0xFF);
        master.Interrupt.Should().BeTrue();
        slave.Interrupt.Should().BeTrue();
        slave.Write(1, 0xFF);
        slave.Interrupt.Should().BeTrue();
        master.Acknowledge().Should().Be(0x76);
        master.Interrupt.Should().BeFalse();
        slave.Interrupt.Should().BeFalse();

        (master, slave) = CreatePair(masterModes: 0x11);
        Random random = new(8259);
        ulong hash = 14695981039346656037UL;
        for (int step = 0; step < 10_000; step++)
        {
            Pic8259 chip = random.Next(2) == 0 ? master : slave;
            switch (random.Next(8))
            {
                case 0 or 1:
                    chip.SetRequest(random.Next(8), random.Next(2) != 0);
                    break;
                case 2:
                    chip.Write(1, (byte)random.Next(256));
                    break;
                case 3:
                    chip.Write(0, 0x20);
                    break;
                case 4:
                    chip.Write(0, 0x0C);
                    break;
                case 5:
                    Mix(chip.Read(random.Next(2)));
                    break;
                default:
                    Mix(master.Acknowledge());
                    break;
            }

            Mix((master.Interrupt ? 2 : 0) | (slave.Interrupt ? 1 : 0));
            Mix(master.Requests);
            Mix(slave.Requests);
        }

        hash.Should().Be(10274167770706974537UL);
        void Mix(int value) => hash = (hash ^ (uint)value) * 1099511628211UL;
    }

    /// <summary>
    ///  In the special fully nested mode a slave's higher line interrupts its lower one.
    /// </summary>
    /// <param name="modes">The master's fourth word.</param>
    /// <param name="interrupts">Whether the higher line interrupts.</param>
    [TestMethod]
    [DataRow((byte)0x01, false)]
    [DataRow((byte)0x11, true)]
    public void SpecialNestingLetsASlaveInterruptItself(byte modes, bool interrupts)
    {
        (Pic8259 master, Pic8259 slave) = CreatePair(modes);
        Pulse(slave, 5);
        Take(master).Should().Be(0x75);
        Pulse(slave, 3);
        slave.Interrupt.Should().BeTrue();
        master.Interrupt.Should().Be(interrupts);
        if (interrupts) { Take(master).Should().Be(0x73); }
    }
}
