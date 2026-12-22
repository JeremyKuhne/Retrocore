// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's Control Panel, run by its keys, with the settings it keeps in the copy of the battery-powered memory.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>). ROM 03's Control Panel is
///   another program.
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsControlPanelTests
{
    // Settings in the copy of the battery-powered memory.
    private const uint TextColor = 0xE1_02DA, Background = 0xE1_02DB, Slot1 = 0xE1_02E1, Slot7 = 0xE1_02E7;

    private const string Down = "\n", Up = "\v", Left = "\b", Right = "\x15", Return = "\r", Escape = "\x1B";

    /// <summary>
    ///  The text's color goes past the background's, the standards' row says whether the colors are the standard ones and
    ///  puts them back, and Escape leaves the colors as they were while Return keeps them.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    public void TextNeverHasTheBackgroundsColor(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = OpenScreen(version, "Display");
        Colors().Should().Be((15, 6));
        Screen(machine).Should().Contain("Standards: Yes");

        // Up to deep red, 1, then on to medium blue, 6, which the background has.
        Press(machine, Down + Down + Right + Right);
        Colors().Should().Be((1, 6));
        Screen(machine).Should().Contain("Text: Deep Red").And.Contain("Standards: No");
        Press(machine, Right + Right + Right + Right + Right);
        Colors().Should().Be((7, 6));
        Press(machine, Left);
        Colors().Should().Be((5, 6));

        Press(machine, Down + Down + Down + Right);
        Colors().Should().Be((15, 6));
        Screen(machine).Should().Contain("Standards: Yes");

        Press(machine, Up + Up + Up + Left);
        Colors().Should().Be((14, 6));
        Press(machine, Escape);
        Colors().Should().Be((15, 6));

        Press(machine, Return + Down + Down + Left + Return);
        Colors().Should().Be((14, 6));
        Screen(machine).Should().Contain("Printer Port").And.NotContain("Background");

        (byte Text, byte Background) Colors() => (machine.Bus.Peek(TextColor), machine.Bus.Peek(Background));
    }

    /// <summary>
    ///  Return does not leave the slots' screen while slots 1, 2 and 7 all have their built-in firmware.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    public void SlotsScreenKeepsAPortForAppleTalk(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = OpenScreen(version, "Slots");
        Press(machine, Up + Up + Right);
        machine.Bus.Peek(Slot7).Should().Be(0);
        Screen(machine).Should().Contain("Built-in AppleTalk").And.Contain("cannot be active at the same time!!!");
        Press(machine, Return);
        Screen(machine).Should().Contain("Startup Slot");

        Press(machine, Down + Down + Right);
        machine.Bus.Peek(Slot1).Should().Be(1);
        Screen(machine).Should().NotContain("cannot be active");
        Press(machine, Return);
        Screen(machine).Should().NotContain("Startup Slot").And.Contain("Quit");
    }

    /// <summary>
    ///  The clock's screen keeps the day within the month as the month and the year change.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    public void ClockScreenKeepsTheDayInTheMonth(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = OpenScreen(version, "Clock");
        Screen(machine).Should().Contain("Month: 1 ").And.Contain("Day: 1 ");

        // The day before the first is the last, and February's in the year 88 is the 29th.
        Press(machine, Down + Left);
        Screen(machine).Should().Contain("Day: 31 ");
        for (int i = 0; i < 100 && !Screen(machine).Contains("Year: 88 "); i++) { Press(machine, Down + Right + Up); }
        Screen(machine).Should().Contain("Year: 88 ");
        Press(machine, Up + Right);
        Screen(machine).Should().Contain("Month: 2 ").And.Contain("Day: 29 ");
        Press(machine, Down + Down + Right);
        Screen(machine).Should().Contain("Year: 89 ").And.Contain("Day: 28 ");
    }

    // Opens the Control Panel, and one of its screens.
    private static Apple2gsMachine OpenScreen(Apple2gsRomVersion version, string name)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        machine.Bus.MegaII.Adb.SendData(0x20);
        machine.RunUntil("Alternate Display Mode");
        machine.Run(seconds: 0.5);

        // Both menus start at Quit, from which the down arrow goes round to the first item.
        Press(machine, Down + Return);
        machine.RunUntil("System Speed");
        string[] screens = ["Display", "Sound", "System Speed", "Clock", "Options", "Slots"];
        for (int i = 0; i <= Array.IndexOf(screens, name); i++) { Press(machine, Down); }
        Press(machine, Return);
        machine.RunUntil("Save");
        return machine;
    }

    // The text screen, with the capital letters that are inverse, whose codes are control characters', as letters too.
    private static string Screen(Apple2gsMachine machine) =>
        string.Concat(machine.Screen().Select((code, i) => code < ' ' && i % 41 < 40 ? (char)(code + '@') : code));

    private static void Press(Apple2gsMachine machine, string keys)
    {
        foreach (char key in keys)
        {
            machine.Type(key.ToString());
            machine.Run(seconds: 0.3);
        }
    }
}
