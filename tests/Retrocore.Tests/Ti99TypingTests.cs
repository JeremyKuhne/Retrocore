// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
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

        Ti99Typing.Chord('\n').Should().Be((Ti99Key.J, (Ti99Key?)Ti99Key.Control));
        Ti99Typing.Chord(0x80).Should().BeNull();

        // Every printable character has a key.
        for (int code = ' '; code <= '~'; code++)
        {
            Ti99Typing.Chord(code).Should().NotBeNull($"'{(char)code}' types");
        }
    }

    /// <summary>
    ///  Each code of the Pascal keyboard is a key of its own, and FCTN and CTRL give the codes TI's table has for them
    ///  (System Software Comprehensive Specification, table 4-2).
    /// </summary>
    [TestMethod]
    public void EachCodeIsAKeyOfItsOwn()
    {
        Ti99Key[] keys =
        [
            Ti99Key.D1, Ti99Key.D2, Ti99Key.D3, Ti99Key.D4, Ti99Key.D5, Ti99Key.D6, Ti99Key.D7, Ti99Key.D8, Ti99Key.D9,
            Ti99Key.D0, Ti99Key.Equals, Ti99Key.Q, Ti99Key.W, Ti99Key.E, Ti99Key.R, Ti99Key.T, Ti99Key.Y, Ti99Key.U,
            Ti99Key.I, Ti99Key.O, Ti99Key.P, Ti99Key.Slash, Ti99Key.A, Ti99Key.S, Ti99Key.D, Ti99Key.F, Ti99Key.G,
            Ti99Key.H, Ti99Key.J, Ti99Key.K, Ti99Key.L, Ti99Key.Semicolon, Ti99Key.Z, Ti99Key.X, Ti99Key.C, Ti99Key.V,
            Ti99Key.B, Ti99Key.N, Ti99Key.M, Ti99Key.Comma, Ti99Key.Period
        ];

        int[] function =
        [
            0x83, 0x84, 0x87, 0x82, 0x8E, 0x8C, 0x81, 0x86, 0x8F, 0xBC, 0x85, 0xC5, 0x7E, 0x8B, 0x5B, 0x5D, 0xC6, 0x5F,
            0x3F, 0x27, 0x22, 0xBA, 0x7C, 0x88, 0x89, 0x7B, 0x7D, 0xBF, 0xC0, 0xC1, 0xC2, 0xBD, 0x5C, 0x8A, 0x60, 0x7F,
            0xBE, 0xC4, 0xC3, 0xB8, 0xB9
        ];

        int[] control =
        [
            0xB1, 0xB2, 0xB3, 0xB4, 0xB5, 0xB6, 0xB7, 0x1E, 0x1F, 0xB0, 0x1D, 0x11, 0x17, 0x05, 0x12, 0x14, 0x19, 0x15,
            0x09, 0x0F, 0x10, 0xBB, 0x01, 0x13, 0x04, 0x06, 0x07, 0x08, 0x0A, 0x0B, 0x0C, 0x1C, 0x1A, 0x18, 0x03, 0x16,
            0x02, 0x0E, 0x0D, 0x00, 0x1B
        ];

        for (int i = 0; i < keys.Length; i++)
        {
            Ti99Typing.Chord(function[i]).Should().Be((keys[i], (Ti99Key?)Ti99Key.Function), $"code {function[i]:X2}");

            // ENTER gives CTRL-M's code, and is the key that types it.
            Ti99Typing.Chord(control[i]).Should().Be(
                keys[i] == Ti99Key.M ? (Ti99Key.Enter, null) : (keys[i], (Ti99Key?)Ti99Key.Control),
                $"code {control[i]:X2}");
        }

        Enumerable.Range(-1, 258).Select(code => Ti99Typing.Chord(code)).Where(chord => chord is not null)
            .Should().OnlyHaveUniqueItems().And.HaveCount((3 * keys.Length) + keys.Length - 1 + 2);
    }

    /// <summary>
    ///  The TI-99/4 types capitals, with the symbols and the keys that edit on SHIFT (GPL Programmer's Guide, figures D.1
    ///  and D.1.A), each code a key of its own; what it has no key for doesn't type.
    /// </summary>
    [TestMethod]
    public void TheOriginalKeyboardTypesCapitals()
    {
        const string Keys = "1234567890QWERTYUIOPASDFGHJKLZXCVBNM.";
        const string Shifted = "!@#$%'&*()\u0085\u008E\u008B\u0086\u0087>_-+\"\u0081\u0088\u0089\u0083\u0084<^/="
            + "\u008F\u008A\u0082\u008C?:;,";

        Shifted.Should().HaveLength(Keys.Length);
        HashSet<int> typed = [' ', '\r'];
        for (int i = 0; i < Keys.Length; i++)
        {
            (Ti99Key Key, Ti99Key? Modifier)? alone = Ti99Typing.OriginalChord(Keys[i]);
            alone.Should().NotBeNull();
            alone.Value.Modifier.Should().BeNull();
            Ti99Typing.OriginalChord(Shifted[i]).Should().Be((alone.Value.Key, (Ti99Key?)Ti99Key.Shift), $"{Keys[i]}");
            Ti99Typing.OriginalChord(char.ToLowerInvariant(Keys[i])).Should().Be(alone);
            typed.Add(Keys[i]);
            typed.Add(char.ToLowerInvariant(Keys[i]));
            typed.Add(Shifted[i]);
        }

        Ti99Typing.OriginalChord(' ').Should().Be((Ti99Key.Space, (Ti99Key?)null));
        Ti99Typing.OriginalChord('\r').Should().Be((Ti99Key.Enter, (Ti99Key?)null));
        Enumerable.Range(-1, 258).Where(code => Ti99Typing.OriginalChord(code) is not null).Should().BeEquivalentTo(typed);

        // Line 5 is a joystick, whose reading isn't a scan of the keyboard.
        Ti99Keyboard scanned = new(original: true);
        Ti99Typing one = new(scanned);
        Tms9901 lines = new();
        one.Type('A').Should().BeTrue();
        ReadColumn(scanned, lines, 5);
        one.Advance(1);
        scanned.IsDown(Ti99Key.A).Should().BeFalse();
        ReadColumn(scanned, lines, 4);
        one.Advance(1);
        scanned.IsDown(Ti99Key.A).Should().BeTrue();

        // SHIFT with C and with Q are CLEAR and QUIT, which go down before a program that doesn't scan the keyboard.
        Ti99Keyboard keyboard = new(original: true);
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        typing.Type('[').Should().BeFalse();
        foreach ((int code, Ti99Key key, int column) in new[]
        {
            (Ti99Typing.ClearKey, Ti99Key.C, 3),
            (Ti99Typing.QuitKey, Ti99Key.Q, 0)
        })
        {
            typing.Type(code).Should().BeTrue();
            typing.Advance(1);
            keyboard.IsDown(Ti99Key.Shift).Should().BeTrue("it goes down first");
            keyboard.IsDown(key).Should().BeFalse();
            typing.Advance(Ti99Typing.ShiftClocks);
            keyboard.IsDown(key).Should().BeTrue();
            keyboard.IsDown(Ti99Key.Shift).Should().BeTrue();
            ReadColumn(keyboard, psi, column);
            typing.Advance(Ti99Typing.HoldClocks);
            typing.Pending.Should().Be(0);
            keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();
        }

        typing.Type(Ti99Typing.ClearKey).Should().BeTrue();
        typing.Advance(Ti99Typing.HoldClocks);
        typing.Clear();
        keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();
    }

    /// <summary>
    ///  A pasted tab is left out, as code 9 is CTRL-I, not a tab.
    /// </summary>
    [TestMethod]
    public void PastedTabsAreLeftOut()
    {
        TypedText.Codes("A\tB\r\n", out int skipped, tabs: false).Should().Equal('A', 'B', '\r');
        skipped.Should().Be(1);
        TypedText.Codes("A\tB", out skipped).Should().Equal('A', 9, 'B');
        skipped.Should().Be(0);
    }

    /// <summary>
    ///  CLEAR goes down at once, before a program that doesn't scan the keyboard, in place of the characters it hasn't
    ///  taken, and is let go once the check for it has read its column.
    /// </summary>
    [TestMethod]
    public void ClearReachesABusyProgram()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        typing.Type('a').Should().BeTrue();
        typing.Type(Ti99Typing.ClearKey).Should().BeTrue();
        typing.Pending.Should().Be(1);
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.D4).Should().BeTrue();
        keyboard.IsDown(Ti99Key.Function).Should().BeTrue();

        ReadColumn(keyboard, psi, 0);
        typing.Advance(2 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.D4).Should().BeTrue();
        ReadColumn(keyboard, psi, 3);
        typing.Advance(Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.D4).Should().BeFalse();

        // QUIT's keys are both in column 0, which is all the console's interrupt routine reads for it.
        typing.Type(Ti99Typing.QuitKey).Should().BeTrue();
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.Equals).Should().BeTrue();
        ReadColumn(keyboard, psi, 0);
        typing.Advance(Ti99Typing.HoldClocks);
        typing.Pending.Should().Be(0);
    }

    /// <summary>
    ///  Once the program scans the keyboard a character goes down, with its modifier, for
    ///  <see cref="Ti99Typing.HoldClocks"/> after the next scan, then stays up for as long after the one after that
    ///  before the next goes down.
    /// </summary>
    [TestMethod]
    public void KeysAreHeldThenLetGo()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        ReadColumn(keyboard, psi, 5);
        typing.Type('H').Should().BeTrue();
        typing.Type('i').Should().BeTrue();
        typing.Type(0x80).Should().BeFalse();
        typing.Pending.Should().Be(2);

        // A busy program doesn't see the keyboard, whatever it did before the character was typed.
        typing.Advance(10 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.H).Should().BeFalse();

        ReadColumn(keyboard, psi, 5);
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
        keyboard.IsDown(Ti99Key.Shift).Should().BeTrue();

        typing.Advance(10 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue("the program hasn't scanned the keyboard");
        ReadColumn(keyboard, psi, 5);
        typing.Advance(Ti99Typing.HoldClocks - 1);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeFalse();
        keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();
        typing.Pending.Should().Be(1);

        // Reading column 0, as TI BASIC does for the CLEAR key, isn't a scan, nor is reading the timer.
        ReadColumn(keyboard, psi, 0);
        SelectLine(psi, 5);
        psi.WriteBit(0, value: true);
        keyboard.InputRead(psi, Ti99Keyboard.FirstRowInterrupt);
        psi.WriteBit(0, value: false);
        typing.Advance(2 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.I).Should().BeFalse();
        ReadColumn(keyboard, psi, 5);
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
        keyboard.MaximumCode.Should().Be(0xC6);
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
    ///  A program with its own scan gets a key in a column it doesn't read let go, and the keys after it.
    /// </summary>
    [TestMethod]
    public void KeysInAnUnreadColumnDoNotHoldUpTheRest()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        typing.Type('z').Should().BeTrue();
        typing.Type('s').Should().BeTrue();
        for (int i = 0; i < 3; i++)
        {
            ReadColumn(keyboard, psi, 1);
            typing.Advance(Ti99Typing.HoldClocks);
        }

        keyboard.IsDown(Ti99Key.Z).Should().BeFalse();
        keyboard.IsDown(Ti99Key.S).Should().BeTrue();
    }

    /// <summary>
    ///  With FCTN down the console ROM's check for the CLEAR key reads its column, 3, too, which isn't a scan.
    /// </summary>
    [TestMethod]
    public void TheClearKeysCheckIsNotAScan()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        Tms9901 psi = new();
        typing.Type('"').Should().BeTrue();
        ReadColumn(keyboard, psi, 5);
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.P).Should().BeTrue();

        ReadColumn(keyboard, psi, 0);
        ReadColumn(keyboard, psi, 3);
        typing.Advance(2 * Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.P).Should().BeTrue();

        ReadColumn(keyboard, psi, 5);
        typing.Advance(Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.P).Should().BeFalse();
        keyboard.IsDown(Ti99Key.Function).Should().BeFalse();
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
    ///  Selects a column and reads a row.
    /// </summary>
    private static void ReadColumn(Ti99Keyboard keyboard, Tms9901 psi, int column)
    {
        SelectLine(psi, column);
        keyboard.InputRead(psi, Ti99Keyboard.FirstRowInterrupt);
    }

    /// <summary>
    ///  Puts a column on the 9901's P2-P4.
    /// </summary>
    private static void SelectLine(Tms9901 psi, int column)
    {
        for (int bit = 0; bit < 3; bit++)
        {
            psi.WriteBit(18 + bit, (column & (1 << bit)) != 0);
        }
    }
}
