// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Intel 8255 in mode 0.
/// </summary>
[TestClass]
public class Ppi8255Tests
{
    /// <summary>
    ///  Every port is an input after a reset, and a control word turns each one, and each half of port C, to an output.
    /// </summary>
    /// <param name="control">The control word.</param>
    /// <param name="a">What port A reads.</param>
    /// <param name="b">What port B reads.</param>
    /// <param name="c">What port C reads.</param>
    [TestMethod]
    [DataRow(0x9B, 0xA1, 0xB2, 0xC3)]
    [DataRow(0x80, 0x11, 0x22, 0x44)]
    [DataRow(0x90, 0xA1, 0x22, 0x44)]
    [DataRow(0x82, 0x11, 0xB2, 0x44)]
    [DataRow(0x88, 0x11, 0x22, 0xC4)]
    [DataRow(0x81, 0x11, 0x22, 0x43)]
    public void ControlWordSetsDirections(int control, int a, int b, int c)
    {
        Ppi8255 ppi = new() { PortAInput = 0xA1, PortBInput = 0xB2, PortCInput = 0xC3 };
        ppi.Read(0).Should().Be(0xA1, "an input before any control word");
        ppi.Write(3, (byte)control);
        ppi.Write(0, 0x11);
        ppi.Write(1, 0x22);
        ppi.Write(2, 0x44);
        ppi.Read(0).Should().Be((byte)a);
        ppi.Read(1).Should().Be((byte)b);
        ppi.Read(2).Should().Be((byte)c);
        ppi.Read(3).Should().Be(0xFF);
    }

    /// <summary>
    ///  A control word without bit 7 sets or clears one bit of port C, and one with it clears the latches.
    /// </summary>
    [TestMethod]
    public void ControlWordSetsBitsOfPortC()
    {
        Ppi8255 ppi = new();
        ppi.Write(3, 0x80);
        ppi.Write(3, 0x0F);
        ppi.Write(3, 0x05);
        ppi.PortC.Should().Be(0x84);
        ppi.Write(3, 0x0E);
        ppi.PortC.Should().Be(0x04);
        ppi.Write(0, 0x55);
        ppi.Write(3, 0x80);
        ppi.PortA.Should().Be(0);
        ppi.PortC.Should().Be(0);
        ppi.Reset();
        ppi.PortA.Should().Be(0xFF, "an input again");
    }
}
