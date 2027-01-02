// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Desktop;

/// <summary>
///  What can be added to each machine, and how: the cards its slots take, the drives its bus takes, and the settings
///  that add something to it.
/// </summary>
internal static partial class ExpansionCatalog
{
    private const string Box = "Expansion box";
    private const string CartridgePort = "Cartridge port";
    private const string Bus = "S-100 bus";
    private const string AltoBoards = "Boards and drives";
    private const string ParallelPort = "Parallel port";
    private const string PrinterPort = "Printer port";
    private const string UserPort = "User port";

    private static readonly ExpansionOption[] s_options =
    [
        new("ti99-4a", "memoryExpansion", Box, Name: null),
        new("ti99-4a", "diskController", Box, Name: null, "disks"),
        new("ti99-4a", "rs232Card", Box, Name: null, "rs232"),
        new("ti99-4a", "pcodeCard", Box, Name: null, "pcode"),
        new("ti99-4a", "speech", "Side port", Name: null, "speech"),
        new("ti99-4a", "tiExtendedBasic", CartridgePort, Name: null, "cartridge"),
        new("vic20", "ramExpansion", "Expansion port", Name: null),
        new("c64", "ramExpansion", "Expansion port", Name: null, "ramExpansion"),
        new("c128", "ramExpansion", "Expansion port", Name: null, "ramExpansion"),
        new("vic20", "userPort", UserPort, Name: null, "userPort"),
        new("c64", "userPort", UserPort, Name: null, "userPort"),
        new("c128", "userPort", UserPort, Name: null, "userPort"),
        new("coco", "diskController", CartridgePort, Name: null, "disk"),
        new("dragon", "diskController", CartridgePort, Name: null, "disk"),
        new("altair", "diskController", Bus, Name: null, "disk", "northStar"),
        new("sol", "diskController", Bus, Name: null, "disk"),
        new("imsai", "diskController", Bus, "FIF disk controller", "disk"),
        new("imsai", "vio", Bus, "VIO-C video board", "video"),
        new("trs80-model1", "expansionInterface", "Expansion connector", "Expansion Interface", "expansion"),
        new("trs80-model1", "printer", ParallelPort, Name: null, "printer"),
        new("kaypro2", "printer", ParallelPort, Name: null, "printer"),
        new("atarist", "printer", ParallelPort, Name: null, "printer"),
        new("trs80-model2", "printer", ParallelPort, Name: null, "printer"),
        new("trs80-model3", "printer", ParallelPort, Name: null, "printer"),
        new("trs80-model100", "printer", ParallelPort, Name: null, "printer"),
        new("dragon", "printer", ParallelPort, Name: null, "printer"),
        new("bbc", "printer", ParallelPort, Name: null, "printer"),
        new("atari800", "printer", "850 Interface Module", Name: null, "printer"),
        new("coco", "printer", "Serial I/O port", Name: null, "printer"),
        new("apple2", "printer", "Serial port 1", Name: null, "printer"),
        new("apple2gs", "printer", PrinterPort, Name: null, "printer"),
        new("imsai", "printer", "LIF", Name: null, "printer"),
        new("altair", "printer", "88-C700", Name: null, "printer"),
        new("ti99-4a", "printer", "RS232 card", Name: null, "printer"),
        new("msx", "diskController", "Expansion bus", "Disk drives", "disks"),
        new("msx", "fmUnit", "Side slot", "FM unit", "fmUnit"),
        new("msx", "printer", ParallelPort, Name: null, "printer"),
        new("spectrum", "printer", PrinterPort, Name: null, "printer"),
        new("spectrum", "interface1", "Expansion port", Name: null, "interface1"),
        new("zx81", "printer", "Expansion port", Name: null, "printer"),
        new("cpc", "diskInterface", "Expansion port", "Disk drives", "disks"),
        new("cpc", "printer", PrinterPort, Name: null, "printer"),
        new("ibmpc", "printer", ParallelPort, Name: null, "printer"),
        new("ibmpc", "hardDiskCard", "Expansion slots", Name: null, "hardDisk0", "hardDisk1"),
        new("ibmpc", "soundCard", "Expansion slots", Name: null, "soundCard"),
        new("ibmpc", "midiCard", "Expansion slots", Name: null, "midiCard"),
        new("pcjr", "printer", ParallelPort, Name: null, "printer"),
        new("tandy1000", "printer", ParallelPort, Name: null, "printer"),
        new("tandy1000", "hardDiskCard", "Expansion slots", Name: null, "hardDisk0", "hardDisk1"),
        new("tandy1000", "soundCard", "Expansion slots", Name: null, "soundCard"),
        new("tandy1000", "midiCard", "Expansion slots", Name: null, "midiCard"),
        new("trs80-model3", "diskController", "Drive bays", "Disk drives", "disk"),
        new("atari800", "diskDrives", "Serial bus", "Disk drives", "disk"),
        new("bbc", "diskInterface", "Main board", "Disk interface", "disk"),
        new("apple1", "cassetteInterface", "Expansion connector", "Apple Cassette Interface", "cassette"),
        new("apple2", "programmersAid", "D0 socket", Name: null, "d0Socket"),
        new("colecovision", "superGameModule", "Expansion port", Name: null, "expansion"),
        new("adam", "memoryExpander", "Expansion slot", Name: null),
        new("mac128k", "externalDrive", "External drive port", "External drive"),
        new("mac128k", "printer", PrinterPort, Name: null, "printer"),
        new("mac128k", "localTalk", PrinterPort, "LocalTalk", "localTalk"),
        new("mac512k", "externalDrive", "External drive port", "External drive"),
        new("mac512k", "printer", PrinterPort, Name: null, "printer"),
        new("mac512k", "localTalk", PrinterPort, "LocalTalk", "localTalk"),
        new("macplus", "externalDrive", "External drive port", "External drive"),
        new("macplus", "printer", PrinterPort, Name: null, "printer"),
        new("macplus", "localTalk", PrinterPort, "LocalTalk", "localTalk"),
        new("macse", "externalDrive", "External drive port", "External drive"),
        new("macse", "upperDrive", "Drive bay", "Second internal drive"),
        new("macse", "printer", PrinterPort, Name: null, "printer"),
        new("macse", "localTalk", PrinterPort, "LocalTalk", "localTalk"),
        new("lisa", "profileSize", "Parallel port", "Hard disk", "profile"),
        new("alto", "tridentDrives", AltoBoards, "Trident disks", "trident"),
        new("alto", "ethernet", AltoBoards, "Ethernet", "ethernet"),
        new("alto", "doverPrinter", AltoBoards, "Dover printer", "printer"),
        new("alto", "musicHardware", AltoBoards, "Music hardware", "music"),
    ];

    // The slot each card is usually in.
    private static readonly Dictionary<string, string> s_usual = new()
    {
        ["addDiskII"] = "slot6",
        ["addMockingboard"] = "slot4",
        ["addMouse"] = "slot4",
        ["addSoftCard"] = "slot4",
        ["addDisk35"] = "slot5",
        ["addSuperDrive"] = "slot5",
        ["addProFile"] = "slot7",
        ["addScsi"] = "slot7",
        ["addSuperSerial"] = "slot2",
        ["addSuperSerialImageWriter"] = "slot1",
        ["addSuperSerialImageWriter2"] = "slot1",
        ["addGrappler"] = "slot1",
        ["addVideoterm"] = "slot3",
    };

    /// <summary>
    ///  Gets whether a hardware row is a place for a card or a drive: a slot, or a number on a bus.
    /// </summary>
    /// <param name="row">The row's id.</param>
    /// <returns>True for one.</returns>
    internal static bool IsPlace(string row) => PlaceId().IsMatch(row);

    /// <summary>
    ///  Gets where a slot or a number on a bus is, in a few words, such as <c>slot 6</c> or
    ///  <c>serial bus · device 8</c>.
    /// </summary>
    /// <param name="row">The hardware row.</param>
    /// <returns>The words.</returns>
    internal static string PlaceOf(HardwareRow row)
    {
        string bus = row.Id.StartsWith("serial", StringComparison.Ordinal) ? "serial bus · " : "";
        if (row.Id.StartsWith("ieee", StringComparison.Ordinal)) { bus = "IEEE-488 bus · "; }
        return bus + row.Name.ToLowerInvariant();
    }

    /// <summary>
    ///  Gets whether a machine's cards go in with its power off, as all do but the drives on a Commodore's bus.
    /// </summary>
    /// <param name="machine">The machine option.</param>
    /// <returns>True when they do.</returns>
    internal static bool CardsNeedPowerOff(string machine) => machine is "apple2" or "apple2gs" or "apple3";

    /// <summary>
    ///  Gets the settings of a machine that add something to it.
    /// </summary>
    /// <param name="machine">The machine option.</param>
    /// <param name="choices">The machine's settings.</param>
    /// <returns>Each with what it adds.</returns>
    internal static IEnumerable<(ExpansionOption Option, MachineChoice Choice)> Options(string machine, IReadOnlyList<MachineChoice> choices) =>
        from choice in choices
        from option in s_options
        where option.Machine == machine && option.Option == choice.Option
        select (InItsPlace(option, choice, choices), choice);

    // The CX5M has no expansion bus: its disk interface takes the second cartridge slot. The ZX Spectrums before the +2A
    // have no printer port: their ZX Printer goes on the expansion port, and the others on the ZX Interface 1, which is
    // on it too.
    private static ExpansionOption InItsPlace(
        ExpansionOption option,
        MachineChoice choice,
        IReadOnlyList<MachineChoice> choices) => option switch
        {
            { Machine: "msx", Option: "diskController" } when choices.Any(other => other.Option == "fmUnit") =>
                option with { Connector = "Rear cartridge slot" },
            { Machine: "spectrum", Option: "printer" } when choice.Values.Any(value => value.Value is "zxprinter") =>
                option with { Connector = "Expansion port" },
            _ => option
        };

    /// <summary>
    ///  Gets whether a setting's value adds nothing.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>True for none.</returns>
    internal static bool IsNone(object value) => value is false or 0 or "none";

    /// <summary>
    ///  Gets what can be added to a machine.
    /// </summary>
    /// <param name="machine">The machine option.</param>
    /// <param name="choices">The machine's settings.</param>
    /// <param name="configuration">The launch configuration.</param>
    /// <param name="hardware">The installed hardware.</param>
    /// <returns>The expansions, those that plug into one thing together.</returns>
    internal static IReadOnlyList<Expansion> For(
        string machine,
        IReadOnlyList<MachineChoice> choices,
        JsonObject configuration,
        IReadOnlyList<HardwareRow> hardware)
    {
        List<Expansion> found = [];
        HardwareRow[] places = [.. hardware.Where(row => IsPlace(row.Id))];
        List<(Card Card, HardwareRow[] Free, HardwareRow? Alone)> printers = [];
        bool printerPort = Options(machine, choices).Any(entry => entry.Option.Option == "printer");
        foreach (Card card in Card.All)
        {
            HardwareRow[] fits = [.. places.Where(row => Card.For(row.Id, machine).Contains(card))];
            HardwareRow[] free = [.. fits.Where(row => row.Actions?.Contains("addCard") == true)];
            if (card.Printer is not null)
            {
                HardwareRow? alone = fits.FirstOrDefault(card.IsAlone);
                bool goes = free.Length != 0 || alone is not null || (printerPort && fits.Length != 0);
                if (goes) { printers.Add((card, free, alone)); }
                continue;
            }

            if (free.Length == 0) { continue; }
            bool slots = free[0].Id.StartsWith("slot", StringComparison.Ordinal);
            string usual = machine == "apple3" ? "slot4" : s_usual.GetValueOrDefault(card.Action, "");
            HardwareRow suggested = free.FirstOrDefault(row => row.Id == usual) ?? (slots ? free[^1] : free[0]);
            found.Add(new(
                slots ? "Slots" : free[0].Id.StartsWith("ieee", StringComparison.Ordinal) ? "IEEE-488 bus" : "Serial bus",
                card.Label,
                card.Detail,
                [
                    .. free.Select(row => new ExpansionPlace(row.Name, row == suggested && !slots ? "The next free number" : null)
                    {
                        Row = row.Id,
                        Suggested = row == suggested,
                    }),
                    .. fits.Where(row => row.Value != "empty").Select(row => new ExpansionPlace(row.Name, $"Holds the {row.Value}")
                    {
                        Row = row.Id,
                        Taken = true,
                    }),
                ])
            {
                Card = card,
                OffOnly = CardsNeedPowerOff(machine),
            });
        }

        foreach ((ExpansionOption option, MachineChoice choice) in Options(machine, choices))
        {
            // The printers of cards and those of the machine's own port are one list.
            if (option.Option == "printer" && printers.Count != 0) { continue; }
            object current = MachineCatalog.Value(choice, configuration);
            ChoiceValue[] kinds = [.. choice.Values.Where(value => !IsNone(value.Value))];
            ChoiceValue? fitted = kinds.FirstOrDefault(value => Equals(value.Value, current));
            string label = kinds.Length > 1 ? option.Name ?? choice.Label : option.Name ?? kinds[0].Label;
            string detail = kinds.Length == 1 ? kinds[0].Detail ?? ""
                : fitted is null ? $"{kinds.Length} to choose from" : $"In place of the {fitted.Label}";

            found.Add(new(
                option.Connector,
                label,
                detail,
                [
                    .. kinds.Select(value => new ExpansionPlace(value.Label, value.Detail)
                    {
                        Value = value,
                        Taken = value == fitted,
                    }),
                ])
            {
                Choice = choice,
                OffOnly = true,
                Unavailable = fitted is null
                    ? PrinterPortIsUsed(option) ? "port in use" : null
                    : kinds.Length == 1 ? "added" : null,
            });
        }

        if (printers.Count != 0) { found.Insert(0, Printer(machine, choices, configuration, printers)); }

        // Those that plug into one thing are together, in the order the first of each came.
        return [.. found.GroupBy(expansion => expansion.Group).SelectMany(group => group)];

        // A Macintosh's printer port takes one of the things for it.
        bool PrinterPortIsUsed(ExpansionOption option) => option.Connector == PrinterPort
            && Options(machine, choices).Any(other =>
                other.Option.Connector == PrinterPort && !IsNone(MachineCatalog.Value(other.Choice, configuration)));
    }

    // The one entry for the printers that come on a card: each goes on a card of its kind that has none, or comes with one
    // in a free slot. Where the machine has a port for them too, each asks which, or goes there when no slot is free.
    private static Expansion Printer(
        string machine,
        IReadOnlyList<MachineChoice> choices,
        JsonObject configuration,
        List<(Card Card, HardwareRow[] Free, HardwareRow? Alone)> cards)
    {
        (ExpansionOption? port, MachineChoice? choice) = Options(machine, choices).FirstOrDefault(entry => entry.Option.Option == "printer");
        object? current = choice is null ? null : MachineCatalog.Value(choice, configuration);
        ChoiceValue? fitted = choice?.Values.FirstOrDefault(value => !IsNone(value.Value) && Equals(value.Value, current));
        List<ExpansionPlace> places = [];
        foreach ((Card card, HardwareRow[] free, HardwareRow? alone) in cards)
        {
            string name = card.Printer ?? card.Label;
            ChoiceValue? value = choice?.Values.FirstOrDefault(value => Equals(value.Value, card.PrinterId));
            string? onPort = value?.Detail;
            if (fitted is not null) { onPort = value == fitted ? "Has it already" : $"In place of the {fitted.Label}"; }

            // A card in an Apple IIgs's slot 1, the usual one, takes the place of its printer port, so it goes in another
            // free one while the port has a printer.
            HardwareRow? row = alone
                ?? (fitted is null ? free.FirstOrDefault(row => row.Id == s_usual.GetValueOrDefault(card.Action)) : null)
                ?? free.LastOrDefault();

            if (row is null)
            {
                if (port is null || value is null) { continue; }
                places.Add(new(name, fitted is null ? $"On the {port.Connector.ToLowerInvariant()}" : onPort)
                {
                    Choice = choice,
                    Value = value,
                    Taken = value == fitted,
                });

                continue;
            }

            string slot = row.Name.ToLowerInvariant();
            ExpansionPlace onCard = new(name, card.Detail)
            {
                Group = alone is null ? $"On a {card.Alone}, in {slot}" : $"On the {card.Alone} in {slot}",
                Card = card,
                Row = row.Id,
                HasCard = alone is not null,
            };

            if (port is null || value is null)
            {
                places.Add(onCard);
                continue;
            }

            // A card comes first when one without a printer waits for it, when slot 1's card has taken the port's place, or
            // when the port has a printer and the card leaves it in use.
            bool cardFirst = alone is not null
                || !free.Any(other => other.Id == "slot1")
                || (fitted is not null && row.Id != "slot1");

            places.Add(new(name, Detail: null)
            {
                Places =
                [
                    new(port.Connector, onPort)
                    {
                        Choice = choice,
                        Value = value,
                        Suggested = !cardFirst && value != fitted,
                        Taken = value == fitted,
                    },
                    onCard with
                    {
                        Label = alone is null ? $"{card.Alone}, in {slot}" : $"The {card.Alone} in {slot}",
                        Group = null,
                        Suggested = cardFirst,
                    },
                ],
            });
        }

        string where = "its card comes with it";
        if (port is not null)
        {
            where = places.Any(place => place.Places.Count != 0) ? "on the printer port or a card" : "on the printer port";
        }

        return new(
            "Printers",
            "Printer",
            $"{places.Count} to choose from; {where}",
            places)
        {
            OffOnly = true,
        };
    }

    [GeneratedRegex(@"^(slot|ieee|serial)\d+$")]
    private static partial Regex PlaceId();
}