// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9902 as the TMS 9902A data manual (1984) describes it: the CRU bits of Tables 1, 2, 4 and 5, the data
///  rates of §2.1.2.3-2.1.2.4, the transmitter (§2.2), the receiver (§2.3), the interval timer (§2.4) and the
///  interrupts (§2.5).
/// </summary>
[TestClass]
public class Tms9902Tests
{
    /// <summary>
    ///  RESET leaves interrupts disabled, the transmitter idle with both registers empty, RTS inactive and every load
    ///  flag set, so FLAG reads 1 (§2.1.1, bit 30).
    /// </summary>
    [TestMethod]
    public void ResetLeavesTheLoadFlagsSet()
    {
        Tms9902 chip = new();
        chip.WriteBit(31, value: false);
        chip.ReadBit(30).Should().BeTrue("FLAG = LDCTRL + LDIR + LRDR + LXDR + BRKON");
        chip.ReadBit(23).Should().BeTrue("XSRE");
        chip.ReadBit(22).Should().BeTrue("XBRE");
        chip.ReadBit(21).Should().BeFalse("RBRL");
        chip.ReadBit(26).Should().BeFalse("RTS is inactive");
        chip.ReadBit(31).Should().BeFalse("no interrupt is enabled");
        chip.ReadBit(15).Should().BeTrue("RIN is the idle line");
    }

    /// <summary>
    ///  The load flags pick the register in Table 2's order, and writing a register's last bit clears its flag: an
    ///  LDCR of the control register, then the interval register, then both data rate registers at once (bit 10
    ///  clears LRDR, and a zero written to bit 11 LXDR), leaves FLAG clear and the next character to the transmit
    ///  buffer.
    /// </summary>
    [TestMethod]
    public void TheLoadFlagsPickTheRegisterInTurn()
    {
        Tms9902 chip = Configured(control: 0x83, interval: 0x80, rate: 0x638);
        chip.Control.Should().Be((byte)0x83);
        chip.Interval.Should().Be((byte)0x80);
        chip.ReceiveRate.Should().Be(0x638);
        chip.TransmitRate.Should().Be(0x638);
        chip.ReadBit(30).Should().BeFalse();
        chip.CharacterLength.Should().Be(8);

        Ldcr(chip, 0, 0x41, 8);
        chip.ReadBit(22).Should().BeFalse("loading XBR7 resets XBRE");
    }

    /// <summary>
    ///  §2.1.2.3's example: a receive data rate register of 11000111000 (RDV8 and 568) at a 1 MHz internal clock (3
    ///  MHz φ divided by 3) is 110.04 bits a second, so a 10-bit character (8 data bits, no parity, the one stop bit
    ///  the receiver tests) takes 10 x 2 x 8 x 568 internal clocks.
    /// </summary>
    [TestMethod]
    public void TheReceiveRateFollowsTheManualsExample()
    {
        Tms9902 chip = Configured(control: 0x83, interval: 0x80, rate: 0b110_0011_1000);
        chip.ClocksPerCharacter.Should().Be(10L * 2 * 8 * 568 * 3);
    }

    /// <summary>
    ///  With RTSON set and CTS active, a character in the buffer moves to the shift register, setting XBRE and clearing
    ///  XSRE, and is sent once its start, data and stop bits have taken their time at the transmit rate; then XSRE
    ///  sets. Clearing RTSON lets RTS go once nothing is left to send (§2.2).
    /// </summary>
    [TestMethod]
    public void TheTransmitterSendsACharacterAtItsRate()
    {
        // §2.1.2.4's example: XDR 00110100001 (417) at 1 MHz is 1199 bits a second. One stop bit, 8 data bits.
        Tms9902 chip = Configured(control: 0x83, interval: 0x80, rate: 0x1A1);
        List<byte> sent = [];
        chip.Transmitted = sent.Add;
        chip.ClearToSend = true;
        chip.WriteBit(16, value: true);
        chip.ReadBit(26).Should().BeTrue("RTSON makes RTS active");

        Ldcr(chip, 0, 0x5A, 8);
        chip.ReadBit(22).Should().BeTrue("the character moved to the shift register");
        chip.ReadBit(23).Should().BeFalse("it is being sent");

        long characterClocks = 10L * 2 * 417 * 3;
        chip.WriteBit(16, value: false);
        chip.ReadBit(26).Should().BeTrue("RTS waits for the character");
        chip.Advance(characterClocks - 3);
        sent.Should().BeEmpty();
        chip.Advance(3);
        sent.Should().Equal((byte)0x5A);
        chip.ReadBit(23).Should().BeTrue();
        chip.ReadBit(26).Should().BeFalse("nothing is left to send");
    }

    /// <summary>
    ///  The transmitter waits for CTS: a character loaded while CTS is inactive stays in the buffer until it goes
    ///  active, and the change sets DSCH, which interrupts once DSCENB is set; writing DSCENB clears it (§2.2, §2.5).
    /// </summary>
    [TestMethod]
    public void TheTransmitterWaitsForClearToSend()
    {
        Tms9902 chip = Configured(control: 0x83, interval: 0x80, rate: 1);
        chip.WriteBit(16, value: true);
        Ldcr(chip, 0, 0x33, 8);
        chip.Advance(100_000);
        chip.ReadBit(22).Should().BeFalse("CTS is inactive");

        chip.WriteBit(21, value: true);
        chip.ClearToSend = true;
        chip.ReadBit(29).Should().BeTrue("DSCH");
        chip.Interrupt.Should().BeTrue();
        chip.ReadBit(28).Should().BeTrue("CTS reads active");
        chip.ReadBit(22).Should().BeTrue("the character started");

        chip.WriteBit(21, value: true);
        chip.ReadBit(29).Should().BeFalse("writing DSCENB clears DSCH");
    }

    /// <summary>
    ///  A received character sets RBRL, and RIENB lets it interrupt; one arriving before RBRL is cleared sets ROVER and
    ///  RCVERR, and writing RIENB clears RBRL (§2.1.3, §2.3). Shorter characters are right-justified.
    /// </summary>
    [TestMethod]
    public void TheReceiverLoadsItsBuffer()
    {
        Tms9902 chip = Configured(control: 0x82, interval: 0x80, rate: 1);
        chip.WriteBit(18, value: true);
        chip.Receive(0xC1);
        chip.ReadBit(21).Should().BeTrue("RBRL");
        chip.Interrupt.Should().BeTrue("RBINT");
        Read(chip, 0, 8).Should().Be(0x41, "a 7-bit character drops its eighth bit");
        chip.ReadBit(11).Should().BeFalse();

        chip.Receive(0x42);
        chip.ReadBit(11).Should().BeTrue("ROVER");
        chip.ReadBit(9).Should().BeTrue("RCVERR");

        chip.WriteBit(18, value: true);
        chip.ReadBit(21).Should().BeFalse();
        chip.CanReceive.Should().BeTrue();
        chip.Receive(0x43);
        chip.ReadBit(11).Should().BeFalse("this one arrived in time");
    }

    /// <summary>
    ///  §2.1.2.2's example: an interval register of 128 at a 1 MHz internal clock elapses every 64 x 128 µs (8.192
    ///  ms), setting TIMELP; elapsing again before it is cleared sets TIMERR, and writing TIMENB clears both (§2.4).
    /// </summary>
    [TestMethod]
    public void TheTimerElapsesAtItsInterval()
    {
        Tms9902 chip = Configured(control: 0x83, interval: 0x80, rate: 1);
        chip.WriteBit(20, value: true);
        const long Interval = 64L * 128 * 3;
        chip.Advance(Interval - 3);
        chip.ReadBit(25).Should().BeFalse();
        chip.Advance(3);
        chip.ReadBit(25).Should().BeTrue("TIMELP");
        chip.ReadBit(19).Should().BeTrue("TIMINT");
        chip.Interrupt.Should().BeTrue();
        chip.ReadBit(24).Should().BeFalse();

        chip.Advance(Interval);
        chip.ReadBit(24).Should().BeTrue("TIMERR: TIMELP was not cleared in time");

        chip.WriteBit(20, value: false);
        chip.ReadBit(25).Should().BeFalse();
        chip.ReadBit(24).Should().BeFalse();
    }

    /// <summary>
    ///  The timer keeps counting while LDIR is set, and clearing LDIR reloads it from the interval register and starts
    ///  the interval again (§2.4, Figure 6).
    /// </summary>
    [TestMethod]
    public void ClearingLoadIntervalRestartsTheTimer()
    {
        Tms9902 chip = Configured(control: 0x83, interval: 0x10, rate: 1);
        const long Interval = 64L * 0x10 * 3;
        chip.Advance(Interval / 2);
        chip.WriteBit(13, value: true);
        chip.Advance(Interval / 2);
        chip.ReadBit(25).Should().BeTrue("the timer ran on with LDIR set");

        chip.WriteBit(20, value: false);
        chip.Advance(Interval / 2);
        chip.WriteBit(13, value: false);
        chip.Advance(Interval - 3);
        chip.ReadBit(25).Should().BeFalse("clearing LDIR started a whole interval");
        chip.Advance(3);
        chip.ReadBit(25).Should().BeTrue();
    }

    /// <summary>
    ///  In test mode RTS drives CTS and DSR reads active, and the transmitter's characters come back to the receiver
    ///  (§2.1.1, bit 15).
    /// </summary>
    [TestMethod]
    public void TestModeLoopsTheTransmitterBack()
    {
        Tms9902 chip = Configured(control: 0x83, interval: 0x80, rate: 1);
        chip.WriteBit(15, value: true);
        chip.WriteBit(16, value: true);
        chip.ReadBit(28).Should().BeTrue("CTS follows RTS");
        chip.ReadBit(27).Should().BeTrue("DSR is held active");
        Ldcr(chip, 0, 0x7E, 8);
        chip.Advance(10L * 2 * 1 * 3);
        chip.ReadBit(21).Should().BeTrue();
        Read(chip, 0, 8).Should().Be(0x7E);
    }

    // A chip with its control, interval and both data rate registers loaded, as a DSR's LDCRs do.
    private static Tms9902 Configured(byte control, byte interval, int rate)
    {
        Tms9902 chip = new();
        chip.WriteBit(31, value: true);
        Ldcr(chip, 0, control, 8);
        Ldcr(chip, 0, interval, 8);
        Ldcr(chip, 0, rate, 12);
        return chip;
    }

    // LDCR: writes count bits of value, least significant first, from the first select.
    private static void Ldcr(Tms9902 chip, int first, int value, int count)
    {
        for (int bit = 0; bit < count; bit++)
        {
            chip.WriteBit(first + bit, ((value >> bit) & 1) != 0);
        }
    }

    // STCR: reads count bits from the first select into a value, least significant first.
    private static int Read(Tms9902 chip, int first, int count)
    {
        int value = 0;
        for (int bit = 0; bit < count; bit++)
        {
            value |= chip.ReadBit(first + bit) ? 1 << bit : 0;
        }

        return value;
    }
}
