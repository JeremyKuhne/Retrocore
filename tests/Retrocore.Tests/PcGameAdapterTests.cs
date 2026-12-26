// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  IBM's Game Control Adapter alone: its port, its one-shots' times and its buttons.
/// </summary>
[TestClass]
public sealed class PcGameAdapterTests
{
    // IBM's formula, 24.2 µs and 0.011 µs an ohm, in the channel's clocks of 4.772727 MHz.
    private const int Shortest = 116;
    private const int Middle = 2741;
    private const int Longest = 5366;

    /// <summary>
    ///  The card has port 201h alone, as its two decoders see all ten address lines.
    /// </summary>
    [TestMethod]
    public void OnePortIsTheCards()
    {
        PcGameAdapter card = new();
        Enumerable.Range(0, 0x400).Where(card.HasPort).Should().Equal(0x201);
        card.HasPort(0x8201).Should().BeTrue("the channel's cards see ten bits");
    }

    /// <summary>
    ///  Each axis's bit stays 1 for its potentiometer's time after a write, whatever the byte.
    /// </summary>
    [TestMethod]
    public void EachAxisHasItsTime()
    {
        PcGameAdapter card = new();
        card.Set(0, x: 0, y: 1, button1: false, button2: false);
        card.Set(1, x: 0.5f, y: 0, button1: false, button2: false);
        card.ReadPort(0x201).Should().Be(0xF0, "nothing has fired the one-shots");
        card.WritePort(0x201, 0);
        TimesOf(card).Should().Equal(Shortest, Longest, Middle, Shortest);
        card.ReadPort(0x201).Should().Be(0xF0);
    }

    /// <summary>
    ///  A write while a one-shot is on doesn't start it again, and starts the ones that are over.
    /// </summary>
    [TestMethod]
    public void AOneShotEndsBeforeItStartsAgain()
    {
        PcGameAdapter card = new();
        card.Set(0, x: 0, y: 1, button1: false, button2: false);
        card.Set(1, x: 0, y: 0, button1: false, button2: false);
        card.WritePort(0x201, 0xFF);
        for (int clock = 0; clock < 1000; clock++) { card.Clock(); }
        card.ReadPort(0x201).Should().Be(0xF2);
        card.WritePort(0x201, 0xFF);
        TimesOf(card).Should().Equal(Shortest, Longest - 1000, Shortest, Shortest);
    }

    /// <summary>
    ///  An axis with no joystick never ends, until one is plugged in.
    /// </summary>
    [TestMethod]
    public void AnUnpluggedAxisStaysOn()
    {
        PcGameAdapter card = new();
        card.Set(0, x: 0, y: 0, button1: true, button2: true);
        card.Unplug(0);
        card.WritePort(0x201, 0);
        for (int clock = 0; clock < Longest * 10; clock++) { card.Clock(); }
        card.Reset();
        card.ReadPort(0x201).Should().Be(0xFF, "no button is pressed, and the card doesn't have the RESET line");
        card.Set(0, x: 0, y: 0, button1: false, button2: false);
        for (int clock = 0; clock < Shortest; clock++) { card.Clock(); }
        card.ReadPort(0x201).Should().Be(0xFC);
    }

    /// <summary>
    ///  Disconnecting a joystick mid-pulse pauses its charging until the same axis is plugged in again.
    /// </summary>
    [TestMethod]
    public void PluggingBackInKeepsTheElapsedCharge()
    {
        PcGameAdapter card = new();
        card.Set(1, x: 0, y: 0, button1: false, button2: false);
        card.WritePort(0x201, 0);
        for (int clock = 0; clock < 17; clock++) { card.Clock(); }
        card.Unplug(1);
        for (int clock = 0; clock < Longest; clock++) { card.Clock(); }
        card.ReadPort(0x201).Should().Be(0xFF);
        card.Set(1, x: 0, y: 0, button1: false, button2: false);
        for (int clock = 0; clock < Shortest - 18; clock++) { card.Clock(); }
        card.ReadPort(0x201).Should().Be(0xFF);
        card.Clock();
        card.ReadPort(0x201).Should().Be(0xF3);
    }

    /// <summary>
    ///  A pressed button is a 0 in its bit.
    /// </summary>
    /// <param name="stick">The joystick.</param>
    /// <param name="button1">Its first button.</param>
    /// <param name="button2">Its second button.</param>
    /// <param name="value">What the port reads.</param>
    [TestMethod]
    [DataRow(0, true, false, 0xE0)]
    [DataRow(0, false, true, 0xD0)]
    [DataRow(1, true, false, 0xB0)]
    [DataRow(1, false, true, 0x70)]
    [DataRow(1, true, true, 0x30)]
    public void APressedButtonIsAZero(int stick, bool button1, bool button2, int value)
    {
        PcGameAdapter card = new();
        card.Set(stick, x: 0, y: 0, button1, button2);
        card.ReadPort(0x201).Should().Be((byte)value);
    }

    // The clocks until each axis's bit falls.
    private static int[] TimesOf(PcGameAdapter card)
    {
        int[] times = new int[4];
        for (int clock = 1; clock <= Longest + 1; clock++)
        {
            card.Clock();
            int value = card.ReadPort(0x201);
            for (int axis = 0; axis < times.Length; axis++)
            {
                if (times[axis] == 0 && (value & (1 << axis)) == 0) { times[axis] = clock; }
            }
        }

        return times;
    }
}
