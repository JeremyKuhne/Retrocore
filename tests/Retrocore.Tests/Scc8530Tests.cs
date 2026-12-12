// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Z8530's register access, reset values and local loopback.
/// </summary>
[TestClass]
public class Scc8530Tests
{
    /// <summary>
    ///  After reset RR0 reads transmit buffer empty and underrun, RR1 all sent with residue code 3, WR9 the hardware
    ///  reset command, and WR14 local loopback; a read of the control port with the pointer at 0 reads RR0.
    /// </summary>
    [TestMethod]
    public void ResetValues()
    {
        Scc8530 scc = new();
        scc.ReadControl(channelB: false).Should().Be(0x44);
        scc.ReadControl(channelB: true).Should().Be(0x44);
        scc.WriteControl(channelB: true, 1);
        scc.ReadControl(channelB: true).Should().Be(0x07);
        scc.MasterInterruptControl.Should().Be(0xC0);
        scc.WriteRegister(channelB: false, 4).Should().Be(0x04);
        scc.WriteRegister(channelB: false, 11).Should().Be(0x08);
        scc.WriteRegister(channelB: false, 15).Should().Be(0xF8);
        scc.WriteRegister(channelB: true, 14).Should().Be(0x30);
    }

    /// <summary>
    ///  WR0 points at a register for the next access only; command 1 points high. Each channel has its own pointer
    ///  and registers, but WR2 and WR9 are shared, and RR12, RR13 and RR15 read back WR12, WR13 and WR15.
    /// </summary>
    [TestMethod]
    public void PointerSelectsOneAccess()
    {
        Scc8530 scc = new();
        scc.WriteControl(channelB: false, 0x08 | 0x04);
        scc.WriteControl(channelB: false, 0x12);
        scc.WriteRegister(channelB: false, 12).Should().Be(0x12);
        scc.WriteRegister(channelB: true, 12).Should().Be(0);

        scc.WriteControl(channelB: true, 0x08 | 0x05);
        scc.WriteControl(channelB: true, 0x34);
        scc.WriteControl(channelB: true, 0x08 | 0x05);
        scc.ReadControl(channelB: true).Should().Be(0x34);
        scc.ReadControl(channelB: true).Should().Be(0x44, "the pointer went back to 0");

        scc.WriteControl(channelB: true, 2);
        scc.WriteControl(channelB: true, 0xA5);
        scc.WriteControl(channelB: false, 2);
        scc.ReadControl(channelB: false).Should().Be(0xA5);

        scc.WriteControl(channelB: false, 0x08 | 0x07);
        scc.WriteControl(channelB: false, 0xFF);
        scc.WriteControl(channelB: false, 0x08 | 0x07);
        scc.ReadControl(channelB: false).Should().Be(0xFA, "RR15's bits 0 and 2 read 0");
    }

    /// <summary>
    ///  With local loopback, a character the enabled transmitter sends arrives in the enabled receiver; reading it
    ///  clears receive character available. Without loopback, or with the transmitter off, nothing arrives.
    /// </summary>
    [TestMethod]
    public void LocalLoopback()
    {
        Scc8530 scc = new();
        List<(bool, byte)> sent = [];
        scc.Transmitted = (channelB, value) => sent.Add((channelB, value));

        scc.WriteData(channelB: true, 0x11);
        sent.Should().BeEmpty("the transmitter is off");

        Set(scc, 3, 0xC1);
        Set(scc, 5, 0x68);
        Set(scc, 14, 0x00);
        scc.WriteData(channelB: true, 0x22);
        scc.ReadControl(channelB: true).Should().Be(0x44, "nothing loops back without loopback");

        Set(scc, 14, 0x10);
        scc.WriteData(channelB: true, 0x33);
        scc.ReadControl(channelB: true).Should().Be(0x44 | Scc8530.ReceiveCharacterAvailable);
        scc.ReadData(channelB: true).Should().Be(0x33);
        scc.ReadControl(channelB: true).Should().Be(0x44);
        scc.ReadControl(channelB: false).Should().Be(0x44, "channel A got nothing");

        // WR8 and RR8 are the data port's buffers.
        scc.WriteControl(channelB: true, 0x08 | 0x00);
        scc.WriteControl(channelB: true, 0x44);
        scc.ReadControl(channelB: true).Should().Be(0x44 | Scc8530.ReceiveCharacterAvailable);
        scc.WriteControl(channelB: true, 0x08 | 0x00);
        scc.ReadControl(channelB: true).Should().Be(0x44);
        scc.ReadControl(channelB: true).Should().Be(0x44, "reading RR8 took the character");
        sent.Should().Equal((true, (byte)0x22), (true, (byte)0x33), (true, (byte)0x44));

        static void Set(Scc8530 scc, byte register, byte value)
        {
            scc.WriteControl(channelB: true, register);
            scc.WriteControl(channelB: true, value);
        }
    }

    /// <summary>
    ///  WR9's reset commands: 1 resets channel B, 2 channel A, 3 the chip.
    /// </summary>
    [TestMethod]
    public void ResetCommands()
    {
        Scc8530 scc = new();
        foreach (bool channelB in (ReadOnlySpan<bool>)[false, true])
        {
            scc.WriteControl(channelB, 5);
            scc.WriteControl(channelB, 0xEA);
        }

        scc.WriteControl(channelB: false, 9);
        scc.WriteControl(channelB: false, 0x40);
        scc.WriteRegister(channelB: true, 5).Should().Be(0);
        scc.WriteRegister(channelB: false, 5).Should().Be(0xEA);

        scc.WriteControl(channelB: true, 9);
        scc.WriteControl(channelB: true, 0x80);
        scc.WriteRegister(channelB: false, 5).Should().Be(0);

        scc.WriteControl(channelB: true, 9);
        scc.WriteControl(channelB: true, 0xC0);
        scc.MasterInterruptControl.Should().Be(0xC0);
    }
}
