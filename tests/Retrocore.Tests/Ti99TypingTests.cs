// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  Typing on the TI-99/4A's keyboard, from the User's Reference Guide (I-4 to I-5) and the Editor/Assembler manual
///  (§1.3): a key alone types its lower-case character, SHIFT its upper-case one, and FCTN the braces and brackets.
/// </summary>
[TestClass]
public class Ti99TypingTests
{
    /// <summary>
    ///  Letters: small capitals alone, capitals with SHIFT; the symbols printed at the tops of the keys with SHIFT; the
    ///  braces and brackets with FCTN.
    /// </summary>
    [TestMethod]
    public void CharactersMapToTheirKeys()
    {
        Ti99Typing.Chord('a').Should().Be((Ti99Key.A, (Ti99Key?)null));
        Ti99Typing.Chord('Q').Should().Be((Ti99Key.Q, (Ti99Key?)Ti99Key.Shift));
        Ti99Typing.Chord('7').Should().Be((Ti99Key.D7, (Ti99Key?)null));
        Ti99Typing.Chord('\r').Should().Be((Ti99Key.Enter, (Ti99Key?)null));
        Ti99Typing.Chord('$').Should().Be((Ti99Key.D4, (Ti99Key?)Ti99Key.Shift));
        Ti99Typing.Chord('+').Should().Be((Ti99Key.Equals, (Ti99Key?)Ti99Key.Shift));
        Ti99Typing.Chord(':').Should().Be((Ti99Key.Semicolon, (Ti99Key?)Ti99Key.Shift));
        Ti99Typing.Chord('[').Should().Be((Ti99Key.R, (Ti99Key?)Ti99Key.Function));
        Ti99Typing.Chord('}').Should().Be((Ti99Key.G, (Ti99Key?)Ti99Key.Function));

        Ti99Typing.Chord('\n').Should().BeNull();

        // Every printable character has a key.
        for (int code = ' '; code <= '~'; code++)
        {
            Ti99Typing.Chord(code).Should().NotBeNull($"'{(char)code}' types");
        }
    }

    /// <summary>
    ///  Once the program scans the keyboard a character goes down, with its modifier, for
    ///  <see cref="Ti99Typing.HoldClocks"/> after the program reads its column, then stays up for as long after the
    ///  next scan before the next goes down.
    /// </summary>
    [TestMethod]
    public void KeysAreHeldThenLetGo()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        Scan(keyboard, psi);
        typing.Type('H').Should().BeTrue();
        typing.Type('i').Should().BeTrue();
        typing.Type('\n').Should().BeFalse();
        typing.Pending.Should().Be(2);

        // A busy program doesn't see the keyboard, whatever it did before the character was typed.
        typing.Advance(10 * Ti99Typing.PartialScanClocks);
        keyboard.IsDown(Ti99Key.H).Should().BeFalse();

        Scan(keyboard, psi);
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
        keyboard.IsDown(Ti99Key.Shift).Should().BeTrue();

        typing.Advance(10 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue("the program hasn't read its column");
        ReadColumn(keyboard, psi, Ti99Keyboard.LineOf(Ti99Key.H));
        typing.Advance(Ti99Typing.HoldClocks - 1);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeFalse();
        keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();
        typing.Pending.Should().Be(1);

        // Looking at some columns, as TI BASIC does for the CLEAR key, isn't a scan.
        ReadColumn(keyboard, psi, Ti99Keyboard.LineOf(Ti99Key.I));
        typing.Advance(2 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.I).Should().BeFalse();
        Scan(keyboard, psi);
        typing.Advance(Ti99Typing.HoldClocks - 1);
        keyboard.IsDown(Ti99Key.I).Should().BeFalse();
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.I).Should().BeTrue();
        keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();

        typing.Clear();
        keyboard.IsDown(Ti99Key.I).Should().BeFalse();
        typing.Pending.Should().Be(0);
    }

    /// <summary>
    ///  The machine's keyboard types through the console's steps, and the typed key reaches the TMS 9901's rows when
    ///  its line is selected.
    /// </summary>
    [TestMethod]
    public void MachineTypesThroughTheConsole()
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        rom[0] = 0x83;
        rom[3] = 0x10;
        rom[0x10] = 0x10;
        rom[0x11] = 0xFF;
        Ti99Machine machine = new(new Ti99Roms(rom, new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
        IKeyboard keyboard = machine;
        keyboard.MaximumCode.Should().Be(0x7F);
        keyboard.Type('z').Should().BeTrue();
        keyboard.Pending.Should().Be(1);

        Ti99Bus bus = machine.Console.Bus;
        for (int column = 0; column < Ti99Keyboard.KeyColumns; column++)
        {
            Select(bus, column);
            bus.ReadCru(Ti99Keyboard.FirstRowInterrupt).Should().BeTrue();
        }

        machine.Run(1_000);
        machine.Console.Keyboard.IsDown(Ti99Key.Z).Should().BeTrue();

        // Line 5 (P2-P4 = 5) carries Z on the row of INT10, which reads low while it is held.
        Select(bus, 5);
        bus.ReadCru(Ti99Keyboard.FirstRowInterrupt + 7).Should().BeFalse();

        machine.Run(Ti99Typing.HoldClocks);
        bus.ReadCru(Ti99Keyboard.FirstRowInterrupt + 7).Should().BeTrue();
        keyboard.Pending.Should().Be(0);
    }

    /// <summary>
    ///  A program that reads only the key's column gets the key after <see cref="Ti99Typing.PartialScanClocks"/>.
    /// </summary>
    [TestMethod]
    public void ReadingTheKeysColumnAloneIsEnoughInTime()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        typing.Type('h').Should().BeTrue();
        ReadColumn(keyboard, psi, Ti99Keyboard.LineOf(Ti99Key.H));
        typing.Advance(Ti99Typing.PartialScanClocks - 1);
        keyboard.IsDown(Ti99Key.H).Should().BeFalse();
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
    }

    /// <summary>
    ///  Puts a line on P2-P4.
    /// </summary>
    private static void Select(Ti99Bus bus, int line)
    {
        for (int bit = 0; bit < 3; bit++)
        {
            bus.WriteCru((ushort)(18 + bit), (line & (1 << bit)) != 0);
        }
    }

    /// <summary>
    ///  Reads every column, as the console's key scan does.
    /// </summary>
    private static void Scan(Ti99Keyboard keyboard, Tms9901 psi)
    {
        for (int column = 0; column < Ti99Keyboard.KeyColumns; column++)
        {
            ReadColumn(keyboard, psi, column);
        }
    }

    /// <summary>
    ///  Selects a column and reads a row.
    /// </summary>
    private static void ReadColumn(Ti99Keyboard keyboard, Tms9901 psi, int column)
    {
        for (int bit = 0; bit < 3; bit++)
        {
            psi.WriteBit(18 + bit, (column & (1 << bit)) != 0);
        }

        keyboard.InputRead(psi, Ti99Keyboard.FirstRowInterrupt);
    }
}
