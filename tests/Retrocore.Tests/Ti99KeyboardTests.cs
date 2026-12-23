// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A keyboard and joysticks as the console reads them through the TMS 9901: the 9901 tables [3 A.5], the
///  keyboard wiring matrix [9], the schematic's sheet 3 [8] and the joystick port's pins [10], numbered as in
///  <c>docs/backlog/Ti99.md</c>.
/// </summary>
[TestClass]
public class Ti99KeyboardTests
{
    // The wiring matrix [9], a column per 74LS156 line 0-5 (connector pins 12, 13, 14, 15, 9 and 8 [8, sheet 3]),
    // listing its keys on rows INT3-INT10 [3 A.5] ("-" for none).
    private static readonly string[][] s_matrix =
    [
        ["=", "SPACE", "ENTER", "-", "FCTN", "SHIFT", "CTRL", "-"],
        [">", "L", "O", "9", "2", "S", "W", "X"],
        ["<", "K", "I", "8", "3", "D", "E", "C"],
        ["M", "J", "U", "7", "4", "F", "R", "V"],
        ["N", "H", "Y", "6", "5", "G", "T", "B"],
        ["/", ":", "P", "0", "1", "A", "Q", "Z"]
    ];

    private static Ti99Key KeyFor(string label) => label switch
    {
        "=" => Ti99Key.Equals,
        "SPACE" => Ti99Key.Space,
        "ENTER" => Ti99Key.Enter,
        "FCTN" => Ti99Key.Function,
        "SHIFT" => Ti99Key.Shift,
        "CTRL" => Ti99Key.Control,
        ">" => Ti99Key.Period,
        "<" => Ti99Key.Comma,
        ":" => Ti99Key.Semicolon,
        "/" => Ti99Key.Slash,
        _ when char.IsDigit(label[0]) => Enum.Parse<Ti99Key>("D" + label),
        _ => Enum.Parse<Ti99Key>(label)
    };

    private static Ti99Bus Bus(Ti99Keyboard keyboard) =>
        new(new byte[Ti99Bus.RomSize], new Tms9918(Tms9918Model.Tms9918A), new Sn76489(), new Tms9901(), [])
        {
            Keyboard = keyboard
        };

    // Selects a line as the console does: P2-P4, CRU bits 18-20, P4 the most significant [3 A.5].
    private static void Select(Ti99Bus bus, int line)
    {
        bus.WriteCru(18, value: (line & 1) != 0);
        bus.WriteCru(19, value: (line & 2) != 0);
        bus.WriteCru(20, value: (line & 4) != 0);
    }

    // The rows read low, as a bit per row from INT3 (CRU bit 3).
    private static int LowRows(Ti99Bus bus)
    {
        int low = 0;
        for (int row = 0; row < Ti99Keyboard.Rows; row++)
        {
            if (!bus.ReadCru((ushort)(Ti99Keyboard.FirstRowInterrupt + row)))
            {
                low |= 1 << row;
            }
        }

        return low;
    }

    /// <summary>
    ///  Every key of the wiring matrix [9] reads low on its row's CRU bit while its column is selected, and on no other
    ///  column [3 A.5] [8, sheet 3].
    /// </summary>
    [TestMethod]
    public void EveryKeyReadsOnItsColumnAndRow()
    {
        Ti99Keyboard keyboard = new();
        Ti99Bus bus = Bus(keyboard);
        int keys = 0;
        for (int column = 0; column < Ti99Keyboard.KeyColumns; column++)
        {
            for (int row = 0; row < Ti99Keyboard.Rows; row++)
            {
                string label = s_matrix[column][row];
                if (label == "-")
                {
                    continue;
                }

                Ti99Key key = KeyFor(label);
                keyboard.SetKey(key, down: true);
                keyboard.IsDown(key).Should().BeTrue();
                for (int line = 0; line < 8; line++)
                {
                    Select(bus, line);
                    LowRows(bus).Should().Be(line == column ? 1 << row : 0, $"{label} with line {line} selected");
                }

                keyboard.SetKey(key, down: false);
                keys++;
            }
        }

        keys.Should().Be(Enum.GetValues<Ti99Key>().Length);
    }

    /// <summary>
    ///  Lines 6 and 7 are joysticks A and B (the joystick port's pins 7 and 2 [10] [8, sheet 3]); their switches are on
    ///  INT3 fire, INT4 left, INT5 right, INT6 down and INT7 up [3 A.5].
    /// </summary>
    [TestMethod]
    public void JoysticksAreLinesSixAndSeven()
    {
        Ti99Keyboard keyboard = new();
        Ti99Bus bus = Bus(keyboard);
        keyboard.SetJoystick(1, Ti99Joystick.Fire | Ti99Joystick.Up);
        keyboard.SetJoystick(2, Ti99Joystick.Left | Ti99Joystick.Down);

        Select(bus, 6);
        LowRows(bus).Should().Be(0b1_0001);
        Select(bus, 7);
        LowRows(bus).Should().Be(0b0_1010);
        Select(bus, 5);
        LowRows(bus).Should().Be(0);

        keyboard.SetJoystick(1, Ti99Joystick.Right);
        Select(bus, 6);
        LowRows(bus).Should().Be(0b0_0100);
    }

    /// <summary>
    ///  The TI-99/4's 40 keys read on the places its console ROM looks for them, in columns 0-4, with the joysticks on
    ///  lines 5 and 6; keys it lacks, and Alpha Lock, do nothing.
    /// </summary>
    [TestMethod]
    public void TheOriginalKeyboardHasFortyKeys()
    {
        // A column a string, its keys on rows INT3-INT10; # is ENTER, ^ SHIFT and _ the space bar.
        string[] matrix = ["#LP0^_Q1", ".KO9ZAW2", "MJI8XSE3", "NHU7CDR4", "BGY6VFT5"];
        Ti99Keyboard keyboard = new(original: true) { AlphaLock = true };
        Ti99Bus bus = Bus(keyboard);
        HashSet<Ti99Key> seen = [];
        for (int column = 0; column < matrix.Length; column++)
        {
            for (int row = 0; row < Ti99Keyboard.Rows; row++)
            {
                char label = matrix[column][row];
                Ti99Key key = label switch
                {
                    '#' => Ti99Key.Enter,
                    '^' => Ti99Key.Shift,
                    '_' => Ti99Key.Space,
                    '.' => Ti99Key.Period,
                    _ => KeyFor(label.ToString())
                };

                seen.Add(key).Should().BeTrue();
                keyboard.SetKey(key, down: true);
                keyboard.IsDown(key).Should().BeTrue();
                for (int line = 0; line < 8; line++)
                {
                    Select(bus, line);
                    LowRows(bus).Should().Be(line == column ? 1 << row : 0, $"{key} with line {line} selected");
                }

                keyboard.SetKey(key, down: false);
            }
        }

        foreach (Ti99Key key in Enum.GetValues<Ti99Key>().Except(seen))
        {
            keyboard.SetKey(key, down: true);
            keyboard.IsDown(key).Should().BeFalse();
        }

        keyboard.SetJoystick(1, Ti99Joystick.Fire | Ti99Joystick.Up);
        keyboard.SetJoystick(2, Ti99Joystick.Left | Ti99Joystick.Down);
        int[] expected = [0, 0, 0, 0, 0, 0b1_0001, 0b0_1010, 0];
        for (int line = 0; line < 8; line++)
        {
            Select(bus, line);
            LowRows(bus).Should().Be(expected[line], $"line {line}");
        }
    }

    /// <summary>
    ///  Alpha Lock is in a column of its own on the INT7 row, driven by P5, CRU bit 21 [9] [3 A.5]: it reads while P5
    ///  is low, whatever P2-P4 select.
    /// </summary>
    [TestMethod]
    public void AlphaLockReadsWhileP5IsLow()
    {
        Ti99Keyboard keyboard = new() { AlphaLock = true };
        Ti99Bus bus = Bus(keyboard);
        Select(bus, 3);
        bus.WriteCru(21, value: true);
        LowRows(bus).Should().Be(0);

        bus.WriteCru(21, value: false);
        LowRows(bus).Should().Be(1 << 4);
        Select(bus, 6);
        LowRows(bus).Should().Be(1 << 4);

        keyboard.AlphaLock = false;
        LowRows(bus).Should().Be(0);
    }

    /// <summary>
    ///  Before the 9901 makes P2-P4 outputs they float, which the 74LS156 takes as high, line 7 (the class's reading).
    /// </summary>
    [TestMethod]
    public void FloatingSelectsReadAsLineSeven()
    {
        Ti99Keyboard keyboard = new();
        Tms9901 psi = new();
        Ti99Keyboard.SelectedLine(psi).Should().Be(7);
        keyboard.SetJoystick(2, Ti99Joystick.Fire);
        keyboard.Apply(psi);
        psi.ReadBit(3).Should().BeFalse();

        keyboard.ReleaseAll();
        keyboard.Apply(psi);
        psi.ReadBit(3).Should().BeTrue();
    }
}
