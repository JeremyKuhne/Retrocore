// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Grappler+'s launch option, saved name, row and settings, which the Apple II and the Apple IIgs share.
/// </summary>
internal static class GrapplerCards
{
    /// <summary>
    ///  The card as a saved machine keeps it.
    /// </summary>
    internal const string Saved = "grappler";

    /// <summary>
    ///  The hardware action that puts a card in.
    /// </summary>
    internal const string Add = "addGrappler";

    // The printers by the name a launch gives them, at the number the switches choose them by.
    private static readonly string[] s_printers =
        ["epson", "cItoh", "star", "anadex", "okidata", "appleDotMatrix", "okidata84", "transparent"];

    /// <summary>
    ///  Reads the launch's <c>grapplerCards</c> as the arguments of the actions that put them in.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>Each card's slot and the arguments of its <see cref="Add"/>, in the order given.</returns>
    /// <exception cref="ArgumentException">The option is not an array of objects with a slot.</exception>
    internal static List<(int Slot, JsonObject Args)> LaunchCards(JsonObject args)
    {
        List<(int, JsonObject)> cards = [];
        if (args["grapplerCards"] is not { } option) { return cards; }
        if (option is not JsonArray array)
        {
            throw new ArgumentException("grapplerCards must be an array of { slot, printer, sevenBits, rom }.");
        }

        foreach (JsonNode? node in array)
        {
            if (node is not JsonObject card || card.Int("slot") is not { } slot)
            {
                throw new ArgumentException("Each of grapplerCards needs a slot: a free slot, 1 to 7.");
            }

            cards.Add((slot, card));
        }

        return cards;
    }

    /// <summary>
    ///  Gets the kind of printer a card's arguments choose, an Epson unless they say.
    /// </summary>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <returns>The printer.</returns>
    /// <exception cref="ArgumentException">There is no such printer.</exception>
    internal static GrapplerPrinter Printer(JsonObject args)
    {
        if (args.String("printer") is not { } name) { return GrapplerPrinter.Epson; }
        int number = Array.IndexOf(s_printers, name);
        return number >= 0
            ? (GrapplerPrinter)number
            : throw new ArgumentException($"A Grappler+'s printer is one of {string.Join(", ", s_printers)}, not {name}.");
    }

    /// <summary>
    ///  Reads the ROM dump that a card's arguments name.
    /// </summary>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <returns>Its bytes, or null when the arguments name none and the card runs the SDK's firmware.</returns>
    /// <exception cref="ArgumentException">The file is missing, or is not a Grappler+'s ROM.</exception>
    internal static byte[]? Dump(JsonObject args)
    {
        if (args.String("rom") is not { Length: > 0 } path) { return null; }
        if (!File.Exists(path)) { throw new ArgumentException($"The Grappler+'s ROM {path} was not found."); }
        long length = new FileInfo(path).Length;
        return length == Apple2GrapplerCard.RomSize
            ? File.ReadAllBytes(path)
            : throw new ArgumentException($"The Grappler+'s ROM is 4 KB, and {path} is {length} bytes.");
    }

    /// <summary>
    ///  Gets a card's row.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="note">What else the machine has to say of it, or empty.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(Apple2GrapplerCard card, string note = "")
    {
        const string Table = " Switches 2, 3 and 4 choose the printer: all on an Epson; 4 off a C.Itoh or NEC 8023; 3 off a Star; 3 and 4 "
            + "off an Anadex; 2 off an Okidata; 2 and 4 off an Apple Dot Matrix Printer; 2 and 3 off an Okidata 84; and all "
            + "off passes everything on, for a letter quality printer. The firmware reads them for each picture, and whether to pass everything on at PR#.";

        return new(
            $"slot{card.Slot}",
            $"Slot {card.Slot}",
            $"Grappler+ for {Name(card.Printer)}",
            "Orange Micro's parallel printer card. What it prints is held until Record names a file. "
                + $"PR#{card.Slot} prints on it, and Control-I starts its commands, such as G for the hi-res screen. The "
                + $"launch's grapplerCards installs it; Remove Card takes it out.{(note.Length == 0 ? "" : " ")}{note}",
            [card.Port.Device.Id],
            ["removeCard"],
            [
                new(
                    "switch1",
                    "Switch 1: seven bits",
                    card.SevenBits,
                    "On, every byte goes to the printer with bit 7 clear. Off, the firmware chooses."),
                new("switch2", "Switch 2", IsOn(card, 4), $"On or off.{Table}"),
                new("switch3", "Switch 3", IsOn(card, 2), $"On or off.{Table}"),
                new("switch4", "Switch 4", IsOn(card, 1), $"On or off.{Table}")
            ]);
    }

    /// <summary>
    ///  Changes one of a card's settings.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="args">The action's arguments, <c>setting</c> and <c>value</c>.</param>
    /// <exception cref="ArgumentException">The card has no such setting.</exception>
    internal static void Set(Apple2GrapplerCard card, JsonObject args)
    {
        bool on = args.Bool("value") ?? throw new ArgumentException("value is required.");
        string? setting = args.String("setting");
        if (setting == "switch1")
        {
            card.SevenBits = on;
            return;
        }

        int bit = setting switch
        {
            "switch2" => 4,
            "switch3" => 2,
            "switch4" => 1,
            _ => throw new ArgumentException($"The Grappler+ has no setting '{setting}'.")
        };

        card.Printer = (GrapplerPrinter)(on ? (int)card.Printer & ~bit : (int)card.Printer | bit);
    }

    // A switch that is on reads 0.
    private static bool IsOn(Apple2GrapplerCard card, int bit) => ((int)card.Printer & bit) == 0;

    private static string Name(GrapplerPrinter printer) => printer switch
    {
        GrapplerPrinter.Epson => "an Epson",
        GrapplerPrinter.CItoh => "a C.Itoh or NEC 8023",
        GrapplerPrinter.Star => "a Star",
        GrapplerPrinter.Anadex => "an Anadex",
        GrapplerPrinter.Okidata => "an Okidata",
        GrapplerPrinter.AppleDotMatrix => "an Apple Dot Matrix Printer",
        GrapplerPrinter.Okidata84 => "an Okidata 84",
        _ => "a letter quality printer"
    };
}
