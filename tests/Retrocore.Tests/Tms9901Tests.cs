// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9901 as its data manual (July 1978) describes it: the CRU bits of Table 1, the priorities of Table 2,
///  the I/O ports of §2.3-2.4 and the clock of §2.5 and §3.3.
/// </summary>
[TestClass]
public class Tms9901Tests
{
    /// <summary>
    ///  A new chip is as RST1 leaves it: nothing interrupts, every port is an input that reads its pin and the clock
    ///  is disabled (§2.6); it is also in interrupt mode, which the manual leaves unstated.
    /// </summary>
    [TestMethod]
    public void ResetLeavesAKnownState()
    {
        Tms9901 chip = new();
        chip.SetInterruptPin(1, high: false);
        chip.InterruptLevel.Should().BeNull("every mask is clear");
        chip.IsClockMode.Should().BeFalse();
        chip.ClockRegister.Should().Be(0);
        chip.OutputPorts.Should().Be((ushort)0);
        chip.ReadBit(16).Should().BeTrue("an input port reads its pin, high");
        chip.SetPortPin(0, high: false);
        chip.ReadBit(16).Should().BeFalse();
    }

    /// <summary>
    ///  An active (low) input with its mask set requests its level, and the lowest such level wins; reading bits
    ///  1-15 gives the pins whatever the masks (Table 1 note 2, Table 2).
    /// </summary>
    [TestMethod]
    public void TheLowestEnabledInterruptWins()
    {
        Tms9901 chip = new();
        chip.WriteBit(2, value: true);
        chip.WriteBit(6, value: true);
        chip.SetInterruptPin(6, high: false);
        chip.InterruptLevel.Should().Be((byte)6);

        chip.SetInterruptPin(4, high: false);
        chip.InterruptLevel.Should().Be((byte)6, "INT4's mask is clear");
        chip.ReadBit(4).Should().BeFalse("the pin reads whatever its mask");

        chip.SetInterruptPin(2, high: false);
        chip.InterruptLevel.Should().Be((byte)2);

        chip.WriteBit(2, value: false);
        chip.InterruptLevel.Should().Be((byte)6);
        chip.SetInterruptPin(6, high: true);
        chip.InterruptLevel.Should().BeNull();
    }

    /// <summary>
    ///  Writing a port makes it an output that drives the written level and reads it back, until RST2, a 0 written
    ///  to bit 15 in clock mode, makes every port an input again (§2.3, Table 1 notes 4-6).
    /// </summary>
    [TestMethod]
    public void WritingAPortMakesItAnOutputUntilRst2()
    {
        Tms9901 chip = new();
        chip.SetPortPin(3, high: true);
        chip.WriteBit(19, value: false);
        chip.OutputPorts.Should().Be((ushort)0b1000);
        chip.PortOutputs.Should().Be((ushort)0);
        chip.ReadBit(19).Should().BeFalse("an output reads what it drives");

        chip.WriteBit(0, value: true);
        chip.WriteBit(15, value: true);
        chip.OutputPorts.Should().Be((ushort)0b1000, "a 1 to bit 15 is not RST2");

        chip.WriteBit(15, value: false);
        chip.OutputPorts.Should().Be((ushort)0);
        chip.ReadBit(19).Should().BeTrue("the port reads its pin again");
    }

    /// <summary>
    ///  INT7-INT15 share the pins of P15-P7: a port pin read as an interrupt input, and a port written as an output
    ///  drives the interrupt input too (§2.4, Table 4).
    /// </summary>
    [TestMethod]
    public void ProgrammablePinsAreSharedWithThePorts()
    {
        Tms9901 chip = new();
        chip.SetPortPin(15, high: false);
        chip.ReadBit(7).Should().BeFalse("INT7 is P15's pin");
        chip.SetInterruptPin(15, high: false);
        chip.ReadBit(16 + 7).Should().BeFalse("P7 is INT15's pin");

        chip.SetPortPin(15, high: true);
        chip.WriteBit(8, value: true);
        chip.WriteBit(16 + 14, value: false);
        chip.InterruptLevel.Should().Be((byte)8, "P14 driven low is INT8 active");
    }

    /// <summary>
    ///  In clock mode bits 1-14 write the clock register, which restarts the decrementer; it decrements once each 64
    ///  clocks and interrupts at level 3 every register-value decrements (§2.5, §3.3).
    /// </summary>
    [TestMethod]
    public void TheClockInterruptsEachPeriod()
    {
        Tms9901 chip = new();
        WriteClock(chip, 3);
        chip.ClockRegister.Should().Be(3);
        chip.Decrementer.Should().Be(3);
        chip.WriteBit(0, value: false);
        chip.WriteBit(Tms9901.ClockLevel, value: true);

        chip.Advance((2 * Tms9901.ClocksPerDecrement) + 63);
        chip.Decrementer.Should().Be(1);
        chip.InterruptLevel.Should().BeNull();

        chip.Advance(1);
        chip.Decrementer.Should().Be(0);
        chip.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel);

        // Writing mask bit 3 clears the request; a 1 keeps the clock's interrupts.
        chip.WriteBit(Tms9901.ClockLevel, value: true);
        chip.InterruptLevel.Should().BeNull();

        // Zero is a state: from it, three more decrements reach zero again.
        chip.Advance(2 * Tms9901.ClocksPerDecrement);
        chip.Decrementer.Should().Be(1);
        chip.InterruptLevel.Should().BeNull();
        chip.Advance(Tms9901.ClocksPerDecrement);
        chip.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel);

        // A 0 to mask bit 3 clears it and stops the interrupts, but the clock runs on.
        chip.WriteBit(Tms9901.ClockLevel, value: false);
        chip.Advance(3 * Tms9901.ClocksPerDecrement);
        chip.Decrementer.Should().Be(0);
        chip.InterruptLevel.Should().BeNull();
    }

    /// <summary>
    ///  Clocks short of a decrement carry over to the next <see cref="Tms9901.Advance"/>, a register of 1 interrupts
    ///  at every decrement, and writing a clock bit restarts the count of clocks too.
    /// </summary>
    [TestMethod]
    public void ClocksCarryOverAndRestart()
    {
        Tms9901 chip = new();
        WriteClock(chip, 1);
        chip.WriteBit(0, value: false);
        chip.WriteBit(Tms9901.ClockLevel, value: true);
        chip.Advance(40);
        chip.Advance(23);
        chip.InterruptLevel.Should().BeNull();
        chip.Advance(1);
        chip.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel);
        chip.WriteBit(Tms9901.ClockLevel, value: true);
        chip.Advance(Tms9901.ClocksPerDecrement);
        chip.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel, "a register of 1 counts one state, zero");

        chip.Advance(40);
        WriteClock(chip, 2);
        chip.Advance(Tms9901.ClocksPerDecrement - 1);
        chip.Decrementer.Should().Be(2, "the write restarted the count of clocks");
    }

    /// <summary>
    ///  While the clock is enabled, level 3 is its own: the INT3 pin no longer interrupts, though bit 3 still reads
    ///  it; with the clock disabled, INT3 does (§2.5).
    /// </summary>
    [TestMethod]
    public void TheClockTakesLevelThree()
    {
        Tms9901 chip = new();
        chip.WriteBit(3, value: true);
        chip.SetInterruptPin(3, high: false);
        chip.InterruptLevel.Should().Be((byte)3);

        WriteClock(chip, 100);
        chip.WriteBit(0, value: false);
        chip.InterruptLevel.Should().BeNull();
        chip.ReadBit(3).Should().BeFalse();

        WriteClock(chip, 0);
        chip.WriteBit(0, value: false);
        chip.InterruptLevel.Should().Be((byte)3);
    }

    /// <summary>
    ///  The clock read register follows the decrementer outside clock mode and holds still in it; bit 15 reads
    ///  INTREQ in clock mode (§2.5, Table 1 note 7).
    /// </summary>
    [TestMethod]
    public void TheReadRegisterHoldsInClockMode()
    {
        Tms9901 chip = new();
        WriteClock(chip, 0x3FFF);
        chip.WriteBit(0, value: false);
        chip.Advance(5 * Tms9901.ClocksPerDecrement);

        chip.WriteBit(0, value: true);
        ReadClock(chip).Should().Be(0x3FFA);
        chip.Advance(10 * Tms9901.ClocksPerDecrement);
        ReadClock(chip).Should().Be(0x3FFA, "the read register holds in clock mode");
        chip.Decrementer.Should().Be(0x3FF0);
        chip.ReadBit(15).Should().BeFalse("nothing is requested");

        chip.WriteBit(0, value: false);
        chip.Advance(Tms9901.ClocksPerDecrement);
        chip.WriteBit(0, value: true);
        ReadClock(chip).Should().Be(0x3FEF);
    }

    /// <summary>
    ///  Clock mode ends when a bit above 15 is accessed, as a port is. A memory cycle with such a value on the select
    ///  lines only lets a decrement update the clock read register (§2.5).
    /// </summary>
    [TestMethod]
    public void APortAccessEndsClockMode()
    {
        Tms9901 chip = new();
        chip.WriteBit(0, value: true);
        chip.IsClockMode.Should().BeTrue();
        chip.ReadBit(0).Should().BeTrue();
        chip.ReadBit(20);
        chip.IsClockMode.Should().BeFalse();

        chip.WriteBit(0, value: true);
        WriteClock(chip, 0x3FFF);
        chip.Advance(5 * Tms9901.ClocksPerDecrement);
        chip.Select(15);
        ReadClock(chip).Should().Be(0);
        chip.Select(31);
        chip.IsClockMode.Should().BeTrue();
        ReadClock(chip).Should().Be(0, "nothing has decremented since");
        chip.Advance(Tms9901.ClocksPerDecrement);
        ReadClock(chip).Should().Be(0x3FF9);
        chip.Advance(Tms9901.ClocksPerDecrement);
        ReadClock(chip).Should().Be(0x3FF9);
    }

    /// <summary>
    ///  RST1 disables the clock, clears the masks and makes the ports inputs; RST2 leaves the clock and the masks
    ///  (§2.5, §2.6).
    /// </summary>
    [TestMethod]
    public void ResetsClearWhatTheyShould()
    {
        Tms9901 chip = new();
        chip.WriteBit(1, value: true);
        chip.WriteBit(16, value: true);
        WriteClock(chip, 10);
        chip.WriteBit(15, value: false);
        chip.ClockRegister.Should().Be(10);
        chip.OutputPorts.Should().Be((ushort)0);
        chip.WriteBit(0, value: false);
        chip.SetInterruptPin(1, high: false);
        chip.InterruptLevel.Should().Be((byte)1, "RST2 keeps the masks");

        chip.WriteBit(17, value: true);
        chip.WriteBit(0, value: true);
        chip.Reset();
        chip.ClockRegister.Should().Be(0);
        chip.InterruptLevel.Should().BeNull();
        chip.OutputPorts.Should().Be((ushort)0);
        chip.IsClockMode.Should().BeFalse();
    }

    /// <summary>
    ///  Select values outside 0-31 and pins outside their ranges are refused.
    /// </summary>
    [TestMethod]
    public void OutOfRangeArgumentsAreRefused()
    {
        Tms9901 chip = new();
        Action read = () => chip.ReadBit(32);
        read.Should().Throw<ArgumentOutOfRangeException>();
        Action write = () => chip.WriteBit(-1, value: true);
        write.Should().Throw<ArgumentOutOfRangeException>();
        Action interrupt = () => chip.SetInterruptPin(0, high: true);
        interrupt.Should().Throw<ArgumentOutOfRangeException>();
        Action port = () => chip.SetPortPin(16, high: true);
        port.Should().Throw<ArgumentOutOfRangeException>();
        Action highInterrupt = () => chip.SetInterruptPin(16, high: true);
        highInterrupt.Should().Throw<ArgumentOutOfRangeException>();
        Action negativePort = () => chip.SetPortPin(-1, high: true);
        negativePort.Should().Throw<ArgumentOutOfRangeException>();
        Action select = () => chip.Select(32);
        select.Should().Throw<ArgumentOutOfRangeException>();
        Action advance = () => chip.Advance(-1);
        advance.Should().Throw<ArgumentOutOfRangeException>();
    }

    // Enters clock mode and writes the clock register's 14 bits, low first, as LDCR does.
    private static void WriteClock(Tms9901 chip, int value)
    {
        chip.WriteBit(0, value: true);
        for (int bit = 0; bit < 14; bit++)
        {
            chip.WriteBit(bit + 1, ((value >> bit) & 1) != 0);
        }
    }

    // Reads the clock read register's 14 bits in clock mode, as STCR does.
    private static int ReadClock(Tms9901 chip)
    {
        int value = 0;
        for (int bit = 0; bit < 14; bit++)
        {
            value |= chip.ReadBit(bit + 1) ? 1 << bit : 0;
        }

        return value;
    }
}
