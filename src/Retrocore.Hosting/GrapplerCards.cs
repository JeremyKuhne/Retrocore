// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Grappler+'s launch option, saved name, row and settings, which the Apple II and the Apple IIgs share.
/// </summary>
internal static class GrapplerCards
{
    /// <summary>
    ///  The card as a saved machine keeps it, with the name of the printer on it after it, such as <c>grapplerMx80</c>.
    /// </summary>
    private const string Saved = "grappler";

    /// <summary>
    ///  The hardware action that puts a card in.
    /// </summary>
    internal const string Add = "addGrappler";

    private const string FullSpeed = "fullSpeed";
    private const string KeepsLines = "keepsLines";
    private const string CompleteFonts = "completeFonts";
    private const string PaperAtPerforation = "paperAtPerforation";

    /// <summary>
    ///  Gets the settings of a card's printer that the launch's <c>printerSpeed</c>, <c>printerLayout</c>,
    ///  <c>printerFonts</c> and <c>printerPaper</c> give too.
    /// </summary>
    internal static IReadOnlyList<string> LaunchSettings { get; } =
        [FullSpeed, KeepsLines, CompleteFonts, PaperAtPerforation];

    // The launch's options that count for each card's printer.
    private static readonly string[] s_printerOptions =
        ["printerSpeed", "printerLayout", "printerFonts", "printerPaper", "printerDensity"];

    // The kinds of printer by the name a launch gives them, at the number the switches choose them by.
    private static readonly string[] s_printers =
        ["epson", "cItoh", "star", "anadex", "okidata", "appleDotMatrix", "okidata84", "transparent"];

    /// <summary>
    ///  Reads the launch's <c>grapplerCards</c> as the arguments of the actions that put them in.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="takesPrinter">
    ///  Whether the launch's <c>printer</c> goes on a card: the first that names no printer, or one in slot 1 that it
    ///  brings when the launch has none.
    /// </param>
    /// <returns>Each card's slot and the arguments of its <see cref="Add"/>, in the order given.</returns>
    /// <exception cref="ArgumentException">
    ///  The option is not an array of objects with a slot, or no card is left for the launch's printer.
    /// </exception>
    internal static List<(int Slot, JsonObject Args)> LaunchCards(JsonObject args, bool takesPrinter = false)
    {
        List<(int Slot, JsonObject Args)> cards = Listed(args);
        if (takesPrinter && LaunchPrinter.IsWanted(args))
        {
            string printer = args.String("printer") ?? "";
            if (PrinterModel.FindParallel(printer) is null)
            {
                throw new ArgumentException($"printer must be none, {LaunchPrinter.ParallelIds}.");
            }

            if (cards.Count == 0) { cards.Add((1, [])); }
            JsonObject card = cards.Find(card => card.Args["printer"] is null).Args
                ?? throw new ArgumentException("printer needs a Grappler+, and each of grapplerCards names its own.");

            card["printer"] = printer;
        }

        // How the launch sets its printers up counts for each card's.
        LaunchPrinter.Switches(args);
        foreach ((_, JsonObject card) in cards)
        {
            foreach (string option in s_printerOptions) { card[option] = args[option]?.DeepClone(); }
        }

        return cards;
    }

    // The launch's grapplerCards, as copies.
    private static List<(int Slot, JsonObject Args)> Listed(JsonObject args)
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

            cards.Add((slot, (JsonObject)card.DeepClone()));
        }

        return cards;
    }

    /// <summary>
    ///  Gets the kind of printer a card's arguments choose: an Epson unless they say, or that of the printer that they
    ///  connect. The card's guide has an Epson for a printer that isn't on its list too, as a Centronics, whose pictures
    ///  the card can't print.
    /// </summary>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <returns>The printer.</returns>
    /// <exception cref="ArgumentException">There is no such printer.</exception>
    internal static GrapplerPrinter Printer(JsonObject args)
    {
        if (args.String("printer") is not { } name) { return GrapplerPrinter.Epson; }
        if (PrinterModel.FindParallel(name) is { } model) { return Kind(model); }

        int number = Array.IndexOf(s_printers, name);
        return number >= 0
            ? (GrapplerPrinter)number
            : throw new ArgumentException(
                $"A Grappler+'s printer is {LaunchPrinter.ParallelIds}, or, for a file alone, one of {string.Join(", ", s_printers)}, "
                    + $"not {name}.");
    }

    // Which kind a printer that can be connected is, for the card's switches.
    private static GrapplerPrinter Kind(PrinterModel? model) => model?.Id switch
    {
        "gemini10x" => GrapplerPrinter.Star,
        "ml80" or "ml82a" or "ml83a" => GrapplerPrinter.Okidata,
        _ => GrapplerPrinter.Epson
    };

    /// <summary>
    ///  Gets what connects the printer that a card's arguments name. The firmware sends line feeds itself, so the
    ///  printer's switch for them is off.
    /// </summary>
    /// <param name="args">The arguments of <see cref="Add"/>.</param>
    /// <returns>What to do with the card's port, or null when they name only a kind of printer.</returns>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static Action<ParallelPort>? Connector(JsonObject args)
    {
        if (args.String("printer") is not { } name || PrinterModel.FindParallel(name)?.Connect is not { } connect)
        {
            return null;
        }

        PrinterSwitches switches = LaunchPrinter.Switches(args);
        return port => port.Connect(connect(port, switches));
    }

    /// <summary>
    ///  Connects a printer to a card, or takes off the one it has. The card keeps its ROM and its seven-bit switch, and
    ///  the others unless a printer is connected, which sets them for its kind.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="args">The arguments of <see cref="LaunchPrinter.Set"/>.</param>
    /// <param name="replace">Puts a card with a ROM, a kind of printer and a printer in the card's place.</param>
    /// <exception cref="ArgumentException">There is no such printer.</exception>
    internal static void SetPrinter(
        Apple2GrapplerCard card,
        JsonObject args,
        Func<byte[], GrapplerPrinter, Action<ParallelPort>?, Apple2GrapplerCard> replace)
    {
        bool none = args.String("printer") == "none";
        Action<ParallelPort>? connect = Connector(args);
        if (!none && connect is null)
        {
            throw new ArgumentException($"printer must be none, {LaunchPrinter.ParallelIds}.");
        }

        replace(card.Rom.ToArray(), none ? card.Printer : Printer(args), connect).SevenBits = card.SevenBits;
    }

    /// <summary>
    ///  Gets the name a saved machine keeps a card by.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <returns>The name.</returns>
    internal static string SavedName(Apple2GrapplerCard card) =>
        PrinterModel.Of(card.Port.Printer) is { } model ? SavedName(model) : Saved;

    /// <summary>
    ///  Reads the name a saved machine keeps a card by.
    /// </summary>
    /// <param name="saved">The name, which can be another card's.</param>
    /// <returns>The arguments of the card's <see cref="Add"/>, or null when it is no Grappler+.</returns>
    internal static JsonObject? Restored(string? saved)
    {
        if (saved == Saved) { return []; }
        return PrinterModel.Parallel.FirstOrDefault(model => SavedName(model) == saved) is { } model
            ? new() { ["printer"] = model.Id }
            : null;
    }

    private static string SavedName(PrinterModel model) => $"{Saved}{char.ToUpperInvariant(model.Id[0])}{model.Id[1..]}";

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
        PrinterModel? model = PrinterModel.Of(card.Port.Printer);
        IPagePrinter? printer = model is null ? null : card.Port.Printer as IPagePrinter;
        string kind = Name(card.Printer);
        const string Table = " Switches 2, 3 and 4 choose the printer: all on an Epson; 4 off a C.Itoh or NEC 8023; 3 off a Star; 3 and 4 "
            + "off an Anadex; 2 off an Okidata; 2 and 4 off an Apple Dot Matrix Printer; 2 and 3 off an Okidata 84; and all "
            + "off passes everything on, for a letter quality printer. The firmware reads them for each picture, and whether to pass everything on at PR#.";

        return new(
            $"slot{card.Slot}",
            $"Slot {card.Slot}",
            printer is null
                ? $"Grappler+ for {kind}"
                : $"Grappler+ and {model?.Name}{(card.Printer == Kind(model) ? "" : $", set for {kind}")}",
            $"Orange Micro's parallel printer card{(printer is null ? "" : " and a printer on it")}. "
                + $"{(printer is null ? "What it prints is held until Record names a file." : LaunchPrinter.PagesHeld)} "
                + $"PR#{card.Slot} prints on it, and Control-I starts its commands, such as G for the hi-res screen. The "
                + $"launch's grapplerCards installs it; Remove Card takes it out.{(note.Length == 0 ? "" : " ")}{note}",
            [card.Port.Device.Id],
            ["removeCard", LaunchPrinter.Set],
            [
                new(
                    "switch1",
                    "Switch 1: seven bits",
                    card.SevenBits,
                    "On, every byte goes to the printer with bit 7 clear. Off, the firmware chooses."),
                new("switch2", "Switch 2", IsOn(card, 4), $"On or off.{Table}"),
                new("switch3", "Switch 3", IsOn(card, 2), $"On or off.{Table}"),
                new("switch4", "Switch 4", IsOn(card, 1), $"On or off.{Table}"),
                .. printer is null
                    ? (HardwareSetting[])[]
                    :
                    [
                        new(
                            FullSpeed,
                            "Print at full speed",
                            printer.IsInstant,
                            "On, the printer takes characters as fast as they come. Off, the Apple waits while it prints."),
                        new(
                            KeepsLines,
                            "Word documents as printed",
                            printer.KeepsLines,
                            "On, every line of a Word document stays where it was printed. Off, lines that a program "
                                + "wrapped are paragraphs again. It counts from the next file that Record names."),
                        new(
                            CompleteFonts,
                            "Complete fonts in Word documents",
                            printer.EmbedsCompleteFonts,
                            "On, a Word document has every style and mode of the printer's fonts, to edit it with where they "
                                + "aren't installed. Off, it has only what its text uses. It counts from the next file that Record names."),
                        new(
                            PaperAtPerforation,
                            "Start pages at the perforation",
                            printer.StartsAtPerforation,
                            "On, a page starts with the head at its sheet's top edge, for programs that leave the margin there "
                                + "themselves, such as The Print Shop. A line of text there is cut off by the edge. Off, it starts below it, with a margin. Paper at the "
                                + "start of a sheet with nothing on it moves at once; otherwise the setting counts from Form Feed.")
                    ]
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

        if (card.Port.Printer is IPagePrinter printer)
        {
            switch (setting)
            {
                case FullSpeed:
                    printer.IsInstant = on;
                    return;
                case KeepsLines:
                    printer.KeepsLines = on;
                    return;
                case CompleteFonts:
                    printer.EmbedsCompleteFonts = on;
                    return;
                case PaperAtPerforation:
                    printer.StartsAtPerforation = on;
                    return;
            }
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
