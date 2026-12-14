// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  The COPs' wiring to the keyboard VIA, the power, the mouse and the keys, driven through their pins.
/// </summary>
[TestClass]
public class LisaCopsTests
{
    /// <summary>
    ///  A COP cycle is 2,653/128 68000 clocks, and the COPs run in step with the VIAs.
    /// </summary>
    [TestMethod]
    public void CopsRunInStepWithTheVias()
    {
        LisaBus bus = Bus();
        bus.RunTo(2653);
        bus.Cops.Cycles.Should().Be(128);
        bus.Cops.KeyboardCop.Cycles.Should().Be(128);
        bus.ViaClock.Cycles.Should().Be(265);
        bus.Cops.NextCycleClock.Should().Be(2674, "cycle 129 ends at 2,673.7 clocks, rounded up");
        bus.RunTo(2673);
        bus.Cops.Cycles.Should().Be(128);
        bus.RunTo(2674);
        bus.Cops.Cycles.Should().Be(129);
    }

    /// <summary>
    ///  D0 switches the power, D3 drives PB6, and G3 reads the power button: held for the first 100 ms, and low for
    ///  5 ms after the power comes on.
    /// </summary>
    [TestMethod]
    public void DSwitchesThePowerAndG3ReadsTheButton()
    {
        LisaBus bus = Bus();
        LisaIoCopPins pins = bus.Cops.IoCop.Pins;
        bus.Cops.PowerButtonPressed.Should().BeTrue();
        (pins.ReadG() & 8).Should().Be(0);
        (bus.KeyboardVia.PortBInput & 0x40).Should().Be(0, "reset drives D3, and so PB6, low");

        bus.RunTo(LisaCops.PowerButtonClocks + 21);
        bus.Cops.PowerButtonPressed.Should().BeFalse();
        (pins.ReadG() & 8).Should().Be(8);

        pins.WriteD(9);
        bus.Cops.PowerOn.Should().BeTrue();
        bus.Cops.CopReady.Should().BeTrue();
        (bus.KeyboardVia.PortBInput & 0x40).Should().Be(0x40);
        (pins.ReadG() & 8).Should().Be(0, "G3 is held low after power-on");
        bus.RunTo(bus.Cops.NextCycleClock + LisaCops.PowerOnClocks);
        (pins.ReadG() & 8).Should().Be(8);

        bus.Cops.PowerButtonPressed = true;
        (pins.ReadG() & 8).Should().Be(0);
        pins.WriteD(0);
        bus.Cops.PowerOn.Should().BeFalse();
        (bus.KeyboardVia.PortBInput & 0x40).Should().Be(0);
    }

    /// <summary>
    ///  D1-2 select what G0-1 read: the mouse's horizontal lines, its vertical lines, its button, or the keyboard
    ///  line; G2 reads 1.
    /// </summary>
    [TestMethod]
    public void DSelectsWhatGReads()
    {
        LisaBus bus = Bus();
        LisaIoCopPins pins = bus.Cops.IoCop.Pins;
        bus.Cops.MouseHorizontal = 2;
        bus.Cops.MouseVertical = 1;
        pins.WriteD(0 << 1);
        (pins.ReadG() & 7).Should().Be(6);
        pins.WriteD(1 << 1);
        (pins.ReadG() & 7).Should().Be(5);
        pins.WriteD(2 << 1);
        (pins.ReadG() & 7).Should().Be(7, "the button, active low, isn't pressed");
        bus.Cops.MouseButtonPressed = true;
        (pins.ReadG() & 7).Should().Be(6);
        pins.WriteD(3 << 1);
        (pins.ReadG() & 7).Should().Be(7, "the keyboard line is high");
        pins.WriteSK(level: true);
        bus.Cops.KeyboardLine.Should().BeFalse();
        (pins.ReadG() & 7).Should().Be(6);
    }

    /// <summary>
    ///  The I/O board's COP's L port reads what port A drives and drives port A's inputs, SO drives CA1 and SI reads
    ///  CA2.
    /// </summary>
    [TestMethod]
    public void LAndTheSerialPinsTalkToTheVia()
    {
        LisaBus bus = Bus();
        Via6522 via = bus.KeyboardVia;
        LisaIoCopPins pins = bus.Cops.IoCop.Pins;
        via.Write(3, 0xF0);                  // DDRA: high nibble out
        via.Write(1, 0x5A);
        pins.ReadL().Should().Be(0x5F, "input pins read high");

        pins.WriteL(0x3C, driven: true);
        via.PortAInput.Should().Be(0x3C);
        pins.WriteL(0, driven: false);
        via.PortAInput.Should().Be(0, "a floating L port reads 0, as in MAME");

        via.Write(12, 0x01);                 // PCR: CA1 on the rising edge
        pins.WriteSO(level: false);
        via.CA1.Should().BeFalse();
        pins.WriteSO(level: true);
        via.CA1.Should().BeTrue();
        (via.Read(13) & 2).Should().Be(2, "CA1's edge sets its flag");

        pins.ReadSI().Should().Be(via.CA2Output);
        via.Write(12, 0x0E);                 // PCR: CA2 high
        pins.ReadSI().Should().BeTrue();
        via.Write(12, 0x0C);                 // PCR: CA2 low
        pins.ReadSI().Should().BeFalse();
    }

    /// <summary>
    ///  The keyboard's COP reads a key line on G, chosen by D and SK; with SO high it reads the keyboard line, which
    ///  its SK then pulls low. L reads the layout's ID.
    /// </summary>
    [TestMethod]
    public void KeyboardCopReadsTheKeys()
    {
        LisaBus bus = Bus();
        LisaKeyboardCopPins pins = bus.Cops.KeyboardCop.Pins;
        bus.Cops.Keys[0x13] = 0xD;
        bus.Cops.Keys[0x03] = 0x7;
        pins.WriteD(3);
        pins.ReadG().Should().Be(0xD, "SK low reads lines $10-$1F");
        pins.WriteSK(level: true);
        pins.ReadG().Should().Be(0x7);
        bus.Cops.KeyboardLine.Should().BeTrue("with SO low, the keyboard's SK only selects keys");

        pins.WriteSO(level: true);
        bus.Cops.KeyboardLine.Should().BeFalse("with SO high, the keyboard's SK pulls the line low");
        pins.ReadG().Should().Be(0xF, "bit 0 is the keyboard line, inverted");
        pins.WriteSK(level: false);
        pins.ReadG().Should().Be(0xE);
        pins.ReadSI().Should().BeFalse();

        pins.ReadL().Should().Be(LisaCops.UsLayout);
        bus.Cops.KeyboardLayout = 0xAF;
        pins.ReadL().Should().Be(0xAF);
    }

    /// <summary>
    ///  The COPs' firmware must be 1K.
    /// </summary>
    [TestMethod]
    public void FirmwareMustBe1K()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        Action wrongSize = () => _ = new LisaBus(rom, LisaVideoProms.Synthetic, new byte[512], LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        wrongSize.Should().Throw<ArgumentException>().WithParameterName("copRom");
    }

    private static LisaBus Bus() =>
        new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
}
