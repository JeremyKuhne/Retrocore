// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The RAM expansion unit of a launched 64 or 128, from its <c>ramExpansion</c>, as the debugger shows it.
/// </summary>
internal static class RamExpansionUnit
{
    /// <summary>
    ///  What the names of the banks that show its RAM start with, before the bank's number.
    /// </summary>
    internal const string BankName = "reu";

    /// <summary>
    ///  Reads a 64's or 128's <c>ramExpansion</c>.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The unit, or null for none.</returns>
    /// <exception cref="ArgumentException">There is no such unit.</exception>
    internal static CommodoreRamExpansion? Launched(JsonObject args) => (args.String("ramExpansion") ?? "none") switch
    {
        "none" => null,
        "1700" => new(128),
        "1764" => new(256),
        "1750" => new(512),
        _ => throw new ArgumentException("ramExpansion must be none, 1700, 1764 or 1750.")
    };

    /// <summary>
    ///  Gets the Machine view's row.
    /// </summary>
    /// <param name="unit">The unit, or null for none.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(CommodoreRamExpansion? unit) => new(
        "ramExpansion",
        "RAM expansion",
        unit is null ? "none" : $"{unit.Model}, {unit.Ram.Length >> 10} KB",
        "The launch's ramExpansion option: none, or in the expansion port the 1700 (128 KB), the 1764 (256 KB) or the "
            + "1750 (512 KB), whose controller moves blocks between its RAM and the computer's.");

    /// <summary>
    ///  Gets the banks that show the unit's RAM, one for each 64K as its bank register numbers them, at no address of the
    ///  processor's.
    /// </summary>
    /// <param name="unit">The unit, or null for none.</param>
    /// <param name="area">The machine's memory area for it.</param>
    /// <returns>The banks, or none without a unit.</returns>
    internal static IEnumerable<DebugMemoryBank> Banks(CommodoreRamExpansion? unit, Enum area)
    {
        if (unit is null) { return []; }
        return Enumerable.Range(0, unit.Ram.Length >> 16).Select(Bank);

        DebugMemoryBank Bank(int number) => new(
            BankName + number,
            $"The {unit.Model}'s RAM, bank {number}",
            [area],
            [(0x0000, 0x10000)],
            address => unit.Ram[(number << 16) | address],
            Poke: (address, value) =>
            {
                unit.Ram[(number << 16) | address] = value;
                return true;
            },
            ReadsHere: _ => false,
            WritesHere: _ => false)
        {
            IsOffTheBus = true
        };
    }

    /// <summary>
    ///  Gets the controller, for the Chips scope.
    /// </summary>
    /// <param name="unit">The unit, or null for none.</param>
    /// <param name="io">The machine's I/O bank.</param>
    /// <returns>The chip, or none without a unit.</returns>
    internal static IEnumerable<DebugChip> Chips(CommodoreRamExpansion? unit, DebugMemoryBank io) => unit is null
        ? []
        : [new("RAM expansion controller", () => Summary(unit), () => Registers(unit), io)];

    private static string Summary(CommodoreRamExpansion unit)
    {
        string command = Command(unit);
        return unit.HasBus
            ? $"has the bus: {command}"
            : (unit.Read(1) & 0x80) != 0 ? $"waits for a write to $FF00: {command}" : "idle";
    }

    private static string Command(CommodoreRamExpansion unit) => (unit.Read(1) & 3) switch
    {
        0 => "computer to expansion",
        1 => "expansion to computer",
        2 => "exchange",
        _ => "compare"
    };

    private static List<DebugChipRegister> Registers(CommodoreRamExpansion unit)
    {
        int status = unit.Read(0, sideEffects: false);
        int command = unit.Read(1);
        int mask = unit.Read(9);
        int control = unit.Read(0xA);
        int length = Word(7);
        string flags = Text((status & 0x80) != 0, "interrupt")
            + Text((status & 0x40) != 0, "end of block")
            + Text((status & 0x20) != 0, "a byte differed");

        string interrupts = (mask & 0x80) == 0
            ? ", off"
            : Text((mask & 0x40) != 0, "at the end of a block") + Text((mask & 0x20) != 0, "when a byte differs");

        string start = (command & 0x10) != 0 ? "at once" : "after a write to $FF00";
        string moves = (control & 0xC0) switch
        {
            0x00 => "both move on",
            0x40 => "the expansion's stays",
            0x80 => "the computer's stays",
            _ => "both stay"
        };

        return
        [
            new("$DF00 Status", $"${status:X2}{flags}", 0xDF00),
            new(
                "$DF01 Command",
                $"${command:X2}: {Command(unit)}, {start}{Text((command & 0x20) != 0, "registers brought back")}",
                0xDF01),
            new("$DF02 Computer's address", $"${Word(2):X4}", 0xDF02),
            new("$DF04 Expansion address", $"${((unit.Read(6) & 7) << 16) | Word(4):X5}", 0xDF04),
            new("$DF07 Length", $"${length:X4}{(length == 0 ? " (64K)" : "")}", 0xDF07),
            new("$DF09 Interrupts", $"${mask:X2}{interrupts}", 0xDF09),
            new("$DF0A Addresses", $"${control:X2}: {moves}", 0xDF0A)
        ];

        int Word(int register) => unit.Read(register) | (unit.Read(register + 1) << 8);
        static string Text(bool set, string text) => set ? $", {text}" : "";
    }
}
