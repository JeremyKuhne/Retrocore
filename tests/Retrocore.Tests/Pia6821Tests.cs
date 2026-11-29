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
}
