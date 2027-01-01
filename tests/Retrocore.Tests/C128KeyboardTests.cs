// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 128's keyboard matrix against the guide's chapter 16 keyboard table: the 64's columns on CIA 1's port A, the
///  128's keys on K0-K2.
/// </summary>
[TestClass]
public class C128KeyboardTests
{
    /// <summary>
    ///  A key on a K line pulls its row only while that line is low, whatever port A drives.
    /// </summary>
    [TestMethod]
    public void AnExtraKeyPullsItsRowOnItsLine()
    {
        C128Keyboard keyboard = new(1_022_727);
        keyboard.Set(C128Key.Keypad1, pressed: true);
        Assert.AreEqual(0xFF, keyboard.ReadRows(0x00, 0b111));
        Assert.AreEqual(0x7F, keyboard.ReadRows(0xFF, 0b110));
        Assert.AreEqual(0xFF, keyboard.ReadRows(0xFF, 0b101));
        keyboard.Set(C128Key.NoScroll, pressed: true);
        Assert.AreEqual(0x7F, keyboard.ReadRows(0xFF, 0b011));
    }

    /// <summary>
    ///  The 64's keys stay in the 64's places: A is column 1, row 2.
    /// </summary>
    [TestMethod]
    public void TheMainKeysAreTheSixtyFoursPlaces()
    {
        C128Keyboard keyboard = new(1_022_727);
        keyboard.Main.Set(CommodoreKey.A, pressed: true);
        Assert.AreEqual(0xFB, keyboard.ReadRows(0xFD, 0b111));
        Assert.AreEqual(0xFF, keyboard.ReadRows(0xFE, 0b000));
    }

    /// <summary>
    ///  A typed key waits while the kernal's buffer is full, though STOP goes down at once; after 10 seconds keys go
    ///  down without room.
    /// </summary>
    [TestMethod]
    public void TypedKeysWaitForRoomInTheBuffer()
    {
        const int Hertz = 1_022_727;
        C128Keyboard keyboard = new(Hertz);
        keyboard.Main.Type((byte)'A');
        for (int cycle = 0; cycle < Hertz; cycle++) { keyboard.Tick(z80: false, full: true); }
        Assert.IsFalse(keyboard.Main.IsPressed(CommodoreKey.A));
        keyboard.Tick(z80: false, full: false);
        Assert.IsTrue(keyboard.Main.IsPressed(CommodoreKey.A));

        while (keyboard.Main.IsTyping) { keyboard.Tick(z80: false, full: false); }
        keyboard.Main.Type(3);
        keyboard.Main.Type((byte)'B');
        for (int cycle = 0; cycle < Hertz / 15; cycle++) { keyboard.Tick(z80: false, full: true); }
        Assert.IsTrue(keyboard.Main.IsPressed(CommodoreKey.Stop));

        int waited = 0;
        while (!keyboard.Main.IsPressed(CommodoreKey.B))
        {
            keyboard.Tick(z80: false, full: true);
            Assert.IsLessThan(11 * Hertz, ++waited);
        }

        Assert.IsGreaterThan(9 * Hertz, waited);
    }
}
