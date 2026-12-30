// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Board-facing 6821 input, output-latch and released-pin contracts.
/// </summary>
[TestClass]
public class Pia6821Tests
{
    /// <summary>
    ///  Motorola's MC6821 data sheet (pages 7-8) makes PB inputs high impedance, not internally pulled high.
    /// </summary>
    [TestMethod]
    public void PortBInputsFollowExternalLevelsAndOutputsReadTheLatch()
    {
        Pia6821 pia = new();
        pia.Write(3, 4);
        pia.PortBInput = 0;
        pia.Read(2).Should().Be(0);
        pia.PortBInput = 0xA5;
        pia.Read(2).Should().Be(0xA5);
        pia.Write(3, 0);
        pia.Write(2, 0xF0);
        pia.Write(3, 4);
        pia.Write(2, 0xC3);
        pia.PortBInput = 0x5A;
        pia.Read(2).Should().Be(0xCA, "PB output bits read the latch, even when external levels differ");
        pia.Peek(2, 0, 0xA5).Should().Be(0xC5);
        pia.PortBInput.Should().Be(0x5A);

        Ieee488Bus bus = new();
        Ieee488Port port = bus.Attach();
        port.Data = pia.PortBOutput;
        Ieee488Port peripheral = bus.Attach();
        peripheral.Data = 0xFE;
        bus.Data.Should().Be(0xCE, "input bits are released to the external device, not driven high");
        pia.Reset();
        port.Data = pia.PortBOutput;
        bus.Data.Should().Be(0xFE, "reset releases every PB pin");
    }

    /// <summary>
    ///  In the pulse mode (control bits 5-3 = 101), a read of port A takes CA2 low and the next tick takes it back
    ///  high, changing <see cref="Pia6821.OutputVersion"/>; a tick with no pulse under way does nothing.
    /// </summary>
    [TestMethod]
    public void ReadStrobePulsesCA2ForOneTick()
    {
        Pia6821 pia = new();
        pia.Write(1, 0x2C);
        pia.CA2Output.Should().BeTrue();
        uint idle = pia.OutputVersion;
        pia.Tick().Should().BeFalse();
        pia.OutputVersion.Should().Be(idle, "a tick with no pulse under way does nothing");

        pia.Read(0);
        pia.CA2Output.Should().BeFalse("a read of port A starts the pulse");
        uint version = pia.OutputVersion;
        pia.Tick().Should().BeTrue();
        pia.CA2Output.Should().BeTrue("the pulse lasts one cycle");
        pia.OutputVersion.Should().NotBe(version);
        pia.Tick().Should().BeFalse();

        // A read of port B's data or of a control register is no strobe for CA2.
        pia.Write(3, 4);
        pia.Read(2);
        pia.Read(1);
        pia.CA2Output.Should().BeTrue();
    }

    /// <summary>
    ///  A 6502 held by RDY reads again every cycle, and each read starts the pulse again, so CA2 stays low until the
    ///  reads stop; reset ends a pulse under way.
    /// </summary>
    [TestMethod]
    public void RepeatedReadsHoldThePulseAndResetEndsIt()
    {
        Pia6821 pia = new();
        pia.Write(1, 0x2C);
        for (int cycle = 0; cycle < 3; cycle++)
        {
            pia.Read(0);
            pia.CA2Output.Should().BeFalse();
            pia.Tick().Should().BeTrue();
        }

        pia.CA2Output.Should().BeTrue("the pulse ends a cycle after the last read");

        pia.Read(0);
        pia.Reset();
        pia.CA2Output.Should().BeTrue();
        pia.Tick().Should().BeFalse("reset leaves no pulse to end");
    }

    /// <summary>
    ///  In the pulse mode, a write of port B takes CB2 low and the next tick takes it back high; a read of port B
    ///  doesn't.
    /// </summary>
    [TestMethod]
    public void WriteStrobePulsesCB2ForOneTick()
    {
        Pia6821 pia = new();
        pia.Write(3, 0x2C);
        pia.Read(2);
        pia.CB2Output.Should().BeTrue();

        pia.Write(2, 0x55);
        pia.CB2Output.Should().BeFalse();
        pia.Tick().Should().BeTrue();
        pia.CB2Output.Should().BeTrue();
    }

    /// <summary>
    ///  In the handshake mode (control bits 5-3 = 100), the strobe holds C2 low through ticks until C1's active
    ///  edge.
    /// </summary>
    [TestMethod]
    public void HandshakeHoldsCA2UntilCA1()
    {
        Pia6821 pia = new();
        pia.CA1 = true;
        pia.Write(1, 0x24);
        pia.Read(0);
        pia.CA2Output.Should().BeFalse();
        pia.Tick().Should().BeFalse("a handshake isn't a pulse");
        pia.CA2Output.Should().BeFalse();

        pia.CA1 = false;
        pia.CA2Output.Should().BeTrue("CA1's falling edge, the active one with bit 1 clear, ends the handshake");
    }

    /// <summary>
    ///  On an Atari's 6520, CA2 going back to a rising-edge input sets its flag once its output has been low (Altirra 2.5),
    ///  unless it has pulsed or been an input since, as Acid800's PIA test has it, though not for a falling-edge input,
    ///  which is taken to do as the others.
    /// </summary>
    /// <param name="modes">Control register A's values, in order.</param>
    /// <param name="flagged">Whether the flag is set at the end.</param>
    /// <param name="interrupt">Whether IRQA is asserted.</param>
    [TestMethod]
    [DataRow(new[] { 0x3C, 0x14 }, false, false)]
    [DataRow(new[] { 0x34, 0x14 }, true, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x14 }, true, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x1C }, true, true)]
    [DataRow(new[] { 0x34, 0x24, 0x14 }, true, false)]
    [DataRow(new[] { 0x34, 0x2C, 0x14 }, false, false)]
    [DataRow(new[] { 0x34, 0x04 }, false, false)]
    [DataRow(new[] { 0x34, 0x04, 0x14 }, false, false)]
    [DataRow(new[] { 0x34, 0x14, 0x34 }, false, false)]
    public void PortAFlagsItsOwnC2Output(int[] modes, bool flagged, bool interrupt)
    {
        Pia6821 pia = new() { FlagsOwnC2Output = true };
        foreach (int mode in modes) { pia.Write(1, (byte)mode); }
        pia.ControlA.Should().Be((byte)(modes[^1] | (flagged ? 0x40 : 0)));
        pia.InterruptA.Should().Be(interrupt);
        pia.Read(0);
        pia.ControlA.Should().Be((byte)modes[^1], "reading the data register clears the flag");
        pia.InterruptA.Should().BeFalse();
    }

    /// <summary>
    ///  On an Atari's 6520, CB2 going back to any input sets its flag once its output has gone from low to high and not
    ///  low again (Altirra 2.5), with no pulse or input mode in between, as Acid800's PIA test has it.
    /// </summary>
    /// <param name="modes">Control register B's values, in order.</param>
    /// <param name="flagged">Whether the flag is set at the end.</param>
    /// <param name="interrupt">Whether IRQB is asserted.</param>
    [TestMethod]
    [DataRow(new[] { 0x34, 0x04 }, false, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x04 }, true, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x0C }, true, true)]
    [DataRow(new[] { 0x34, 0x3C, 0x14 }, true, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x04, 0x04 }, true, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x04, 0x24 }, false, false)]
    [DataRow(new[] { 0x34, 0x24, 0x3C, 0x04 }, true, false)]
    [DataRow(new[] { 0x34, 0x2C, 0x3C, 0x04 }, false, false)]
    [DataRow(new[] { 0x34, 0x04, 0x3C, 0x04 }, false, false)]
    [DataRow(new[] { 0x34, 0x3C, 0x34, 0x04 }, false, false)]
    public void PortBFlagsItsOwnC2Output(int[] modes, bool flagged, bool interrupt)
    {
        Pia6821 pia = new() { FlagsOwnC2Output = true };
        foreach (int mode in modes) { pia.Write(3, (byte)mode); }
        pia.ControlB.Should().Be((byte)(modes[^1] | (flagged ? 0x40 : 0)));
        pia.InterruptB.Should().Be(interrupt);
    }

    /// <summary>
    ///  A reset forgets what C2 did as an output, and a PIA not told to doesn't flag it at all.
    /// </summary>
    [TestMethod]
    public void OwnC2OutputIsForgottenOrIgnored()
    {
        Pia6821 pia = new() { FlagsOwnC2Output = true };
        pia.Write(1, 0x34);
        pia.Reset();
        pia.Write(1, 0x14);
        pia.ControlA.Should().Be(0x14);

        pia = new();
        pia.Write(1, 0x34);
        pia.Write(1, 0x14);
        pia.ControlA.Should().Be(0x14);
        pia.Write(3, 0x34);
        pia.Write(3, 0x3C);
        pia.Write(3, 0x04);
        pia.ControlB.Should().Be(0x04);
    }

    /// <summary>
    ///  A control register write sets C2 for its new mode, so a pulse under way has nothing left for a tick to end.
    /// </summary>
    [TestMethod]
    public void ControlWriteEndsAPulse()
    {
        Pia6821 pia = new();
        pia.Write(1, 0x2C);
        pia.Read(0);
        pia.Write(1, 0x34);
        pia.CA2Output.Should().BeFalse("the manual mode with bit 3 clear drives CA2 low");
        pia.Tick().Should().BeFalse();
        pia.CA2Output.Should().BeFalse();
    }
}
