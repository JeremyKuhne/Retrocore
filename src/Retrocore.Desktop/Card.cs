// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  A card Add Card offers: what it is, a note, the <c>retro/hardware</c> arguments that add it, the slots it goes in
///  if not any but slot 0, and the machines that take it if not only the Apple II.
/// </summary>
/// <param name="Label">The card's name.</param>
/// <param name="Detail">What it does.</param>
/// <param name="Action">The action that adds it.</param>
/// <param name="Arguments">The action's other arguments.</param>
/// <param name="Slots">The slots it goes in, or null for any but slot 0.</param>
/// <param name="Machines">The machines that take it, or null for the Apple II alone.</param>
internal sealed record Card(
    string Label,
    string Detail,
    string Action,
    IReadOnlyDictionary<string, object>? Arguments = null,
    IReadOnlyList<string>? Slots = null,
    IReadOnlyList<string>? Machines = null)
{
    /// <summary>
    ///  Gets the name of the printer that comes on the card, or null for a card alone.
    /// </summary>
    internal string? Printer { get; init; }

    /// <summary>
    ///  Gets the printer's value of a launch's <c>printer</c> option, or null for a card alone.
    /// </summary>
    internal string? PrinterId { get; init; }

    /// <summary>
    ///  Gets the name of the card alone, without the printer on it.
    /// </summary>
    internal string Alone => Printer is null ? Label : Label[..^$" and {Printer}".Length];

    /// <summary>
    ///  The cards, as the extension's Add Card offers them (<c>hardware.ts</c>).
    /// </summary>
    internal static IReadOnlyList<Card> All { get; } =
    [
        new("Disk II controller", "16-sector: DOS 3.3 and ProDOS disks", "addDiskII", new Dictionary<string, object>
        {
            ["sectors"] = 16
        }, Machines: ["apple2", "apple2gs"]),
        new("Disk II controller, 13-sector", "DOS 3.2 and earlier disks", "addDiskII", new Dictionary<string, object>
        {
            ["sectors"] = 13
        }, Machines: ["apple2", "apple2gs"]),
        new("Mockingboard", "Two AY-3-8910 sound chips; Sound: speaker + Mockingboard plays them", "addMockingboard", Slots: ["slot4"]),
        new("Mockingboard", "Two AY-3-8910 sound chips, heard with the machine's own sound", "addMockingboard", Machines: ["apple2gs"]),
        new("Mouse card", "An AppleMouse II-compatible mouse; click the screen to move it, Escape to let go", "addMouse"),
        new(
            "ProFile interface card",
            "Apple's ProFile hard disk; insert a .po, .hdv or .chd image",
            "addProFile",
            Machines: ["apple2", "apple2gs", "apple3"]),
        new(
            "Apple II SCSI Card",
            "Apple's card for SCSI hard disks; insert .hda, .img, .hdv, .po or .chd images",
            "addScsi",
            Machines: ["apple2", "apple2gs"]),
        new("3.5 disk controller", "Two SuperDrives: 400K and 800K Apple disks, 720K and 1.44 MB MFM disks", "addDisk35"),
        new(
            "3.5 disk controller, Apple's firmware",
            "Apple's card in full: its firmware on its own 65C02, driving two SuperDrives",
            "addSuperDrive",
            Machines: ["apple2", "apple2gs"]),
        new(
            "Super Serial Card",
            "Apple's serial card: a printer port in slot 1, a modem or terminal port in the others",
            "addSuperSerial",
            Machines: ["apple2", "apple2gs"]),
        new(
            "Super Serial Card and ImageWriter",
            "Apple's dot matrix printer; PR# prints, and its pages can be saved: PDF, Word or text",
            "addSuperSerialImageWriter",
            Machines: ["apple2", "apple2gs"])
        {
            Printer = "ImageWriter",
            PrinterId = "imagewriter",
        },
        new(
            "Super Serial Card and ImageWriter II",
            "Also with near letter quality, MouseText and a four-color ribbon",
            "addSuperSerialImageWriter2",
            Machines: ["apple2", "apple2gs"])
        {
            Printer = "ImageWriter II",
            PrinterId = "imagewriter2",
        },
        new(
            "Grappler+",
            "Orange Micro's parallel printer card; PR# prints, and its commands print the screen",
            "addGrappler",
            Machines: ["apple2", "apple2gs"]),
        Grappler("Epson MX-80", "mx80", "PR# prints, and its pages can be saved: PDF, Word or text"),
        Grappler("Epson FX-80", "fx80", "Also with proportional letters and finer pictures"),
        Grappler("Epson JX-80", "jx80", "An FX-80 with a color ribbon"),
        Grappler("Epson FX-850", "fx850", "Also with near letter quality, Roman and Sans Serif"),
        Grappler("Star Gemini-10X", "gemini10x", "Like the MX-80, with more pitches, and symbols and blocks"),
        Grappler("Okidata Microline 80", "ml80", "For text: it prints no pictures of the screen"),
        Grappler("Okidata Microline 82A", "ml82a", "Also text alone, with nine pins and form lengths"),
        Grappler("Okidata Microline 83A", "ml83a", "The 82A for wide paper, 136 characters to the line"),
        Grappler("Centronics 779", "centronics779", "Capitals only, and no pictures"),
        Grappler("Radio Shack DMP-100", "dmp100", "Text alone, on every other line until Control-I K"),
        new(
            "Videx Videoterm",
            "80 columns with lowercase, for slot 3 of a II or II Plus; PR#3 turns it on",
            "addVideoterm",
            Slots: ["slot3"]),
        new("Z80 SoftCard", "Microsoft's Z80 card, for CP/M; one at a time", "addSoftCard"),
        new("Language card", "16 KB of RAM at $D000-$FFFF, for slot 0 of a II or II Plus", "addLanguageCard", Slots: ["slot0"]),
        new("Firmware card", "The other BASIC in ROM: Applesoft on a II, Integer BASIC on a II Plus", "addFirmwareCard", Slots: ["slot0"]),
        new(
            "4040 dual disk drive",
            "Commodore's DOS 2.0 drive on the IEEE-488 bus; insert .d64, .d67 or .g64 disks",
            "add4040",
            Slots: ["ieee8", "ieee9", "ieee10", "ieee11", "ieee12", "ieee13", "ieee14", "ieee15"],
            Machines: ["pet"]),
        new(
            "2040 dual disk drive",
            "Commodore's DOS 1.2 drive on the IEEE-488 bus; insert .d67, .d64 or .g64 disks",
            "add2040",
            Slots: ["ieee8", "ieee9", "ieee10", "ieee11", "ieee12", "ieee13", "ieee14", "ieee15"],
            Machines: ["pet"]),
        new(
            "1571 disk drive",
            "The 128's double-sided drive on the serial bus, with its fast serial mode; insert .d64, .g64, .d71, .g71, .nib or .nbz disks, or another machine's MFM disks, such as a Kaypro's",
            "add1571",
            Slots: ["serial8", "serial9", "serial10", "serial11"],
            Machines: ["c128"]),
        new(
            "1541 disk drive",
            "Commodore's single drive on the serial bus; insert .d64, .g64, .nib or .nbz disks",
            "add1541",
            Slots: ["serial8", "serial9", "serial10", "serial11"],
            Machines: ["vic20", "c64", "c128"]),
        new(
            "1581 disk drive",
            "Commodore's 3.5-inch drive on the serial bus; insert .d81, .imd, .dmk or .hfe disks",
            "add1581",
            Slots: ["serial8", "serial9", "serial10", "serial11"],
            Machines: ["c64", "c128"]),
        new(
            "1540 disk drive",
            "The 1541's forerunner, timed for the VIC-20's serial bus alone; insert .d64, .g64, .nib or .nbz disks",
            "add1540",
            Slots: ["serial8", "serial9", "serial10", "serial11"],
            Machines: ["vic20"]),
    ];

    // A Grappler+ with one of the printers that can be connected.
    private static Card Grappler(string printer, string id, string detail) => new(
        $"Grappler+ and {printer}",
        detail,
        "addGrappler",
        new Dictionary<string, object>
        {
            ["printer"] = id
        },
        Machines: ["apple2", "apple2gs"])
    {
        Printer = printer,
        PrinterId = id,
    };

    /// <summary>
    ///  Gets the cards a machine's slot takes: on the Apple II, slot 0 the language or firmware card, slots 1 to 7 the
    ///  others.
    /// </summary>
    /// <param name="slot">The slot's hardware id, such as <c>slot5</c>.</param>
    /// <param name="machine">The launch's machine option.</param>
    /// <returns>The cards.</returns>
    internal static IEnumerable<Card> For(string slot, string machine) => All.Where(card =>
        (card.Machines ?? ["apple2"]).Contains(machine)
            && (card.Slots is null ? slot != "slot0" : card.Slots.Contains(slot)));

    /// <summary>
    ///  Gets the card with a printer on it that is in a slot.
    /// </summary>
    /// <param name="row">The slot's row.</param>
    /// <returns>The card, or null when the slot has none with a printer.</returns>
    internal static Card? WithPrinter(HardwareRow row) => All
        .Where(card => card.Printer is not null && row.Value.StartsWith(card.Label, StringComparison.Ordinal))
        .MaxBy(card => card.Label.Length);

    /// <summary>
    ///  Gets whether a slot has this card without its printer, and the card isn't set for a modem or a terminal.
    /// </summary>
    /// <param name="row">The slot's row.</param>
    /// <returns>Whether the printer can go on it.</returns>
    internal bool IsAlone(HardwareRow row) => row.Actions?.Contains(LaunchPrinter.Set) == true
        && row.Value.StartsWith(Alone, StringComparison.Ordinal)
        && WithPrinter(row) is null
        && row.Settings?.Any(setting => setting is { Id: "communications", Value: true }) != true;

    /// <summary>
    ///  Gets the <c>retro/hardware</c> arguments that put a printer on a card that is in a slot, or take it off.
    /// </summary>
    /// <param name="printer">The printer's id, or <c>none</c>.</param>
    /// <returns>The arguments, with the action.</returns>
    internal static JsonObject PrinterArgs(string printer) => new()
    {
        ["action"] = LaunchPrinter.Set,
        ["printer"] = printer,
    };

    /// <summary>
    ///  Gets the <c>retro/hardware</c> arguments that add the card.
    /// </summary>
    /// <returns>The arguments, with the action.</returns>
    internal JsonObject Args()
    {
        JsonObject args = new() { ["action"] = Action };
        foreach ((string key, object value) in Arguments ?? new Dictionary<string, object>())
        {
            args[key] = MachineCatalog.Node(value);
        }

        return args;
    }
}