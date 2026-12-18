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

        // Symbols the documents do not legibly place.
        Ti99Typing.Chord('"').Should().BeNull();
        Ti99Typing.Chord('?').Should().BeNull();
        Ti99Typing.Chord('\n').Should().BeNull();
    }

    /// <summary>
    ///  A character is held, with its modifier, for <see cref="Ti99Typing.HoldClocks"/>, then let go for as long
    ///  before the next.
    /// </summary>
    [TestMethod]
    public void KeysAreHeldThenLetGo()
    {
        Ti99Keyboard keyboard = new();
        Ti99Typing typing = new(keyboard);
        typing.Type('H').Should().BeTrue();
        typing.Type('i').Should().BeTrue();
        typing.Type('"').Should().BeFalse();
        typing.Pending.Should().Be(2);

        // The key is pressed at the start of the step that runs, so that step's clock counts toward the hold.
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
        keyboard.IsDown(Ti99Key.Shift).Should().BeTrue();

        typing.Advance(Ti99Typing.HoldClocks - 2);
        keyboard.IsDown(Ti99Key.H).Should().BeTrue();
        typing.Advance(1);
        keyboard.IsDown(Ti99Key.H).Should().BeFalse();
        keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();
        typing.Pending.Should().Be(1);

        typing.Advance(Ti99Typing.HoldClocks);
        keyboard.IsDown(Ti99Key.I).Should().BeTrue();
        keyboard.IsDown(Ti99Key.Shift).Should().BeFalse();

        typing.Clear();
        keyboard.IsDown(Ti99Key.I).Should().BeFalse();
        typing.Pending.Should().Be(0);

        keyboard.AlphaLock = true;
        typing.Type('a').Should().BeFalse();
        typing.Type('A').Should().BeTrue();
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

        machine.Run(1_000);
        machine.Console.Keyboard.IsDown(Ti99Key.Z).Should().BeTrue();

        // Line 5 (P2-P4 = 5) carries Z on the row of INT10, which reads low while it is held.
        Ti99Bus bus = machine.Console.Bus;
        bus.WriteCru(18, value: true);
        bus.WriteCru(19, value: false);
        bus.WriteCru(20, value: true);
        bus.ReadCru(Ti99Keyboard.FirstRowInterrupt + 7).Should().BeFalse();

        machine.Run(Ti99Typing.HoldClocks);
        bus.ReadCru(Ti99Keyboard.FirstRowInterrupt + 7).Should().BeTrue();
        keyboard.Pending.Should().Be(0);
    }
}
