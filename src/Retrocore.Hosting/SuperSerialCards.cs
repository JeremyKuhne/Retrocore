// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;
using AppleImageWriter = Retrocore.Machines.Chips.ImageWriter;

namespace Retrocore.Hosting;

/// <summary>
///  The Super Serial Card's launch option, saved names, row and settings, which the Apple II and the Apple IIgs share.
/// </summary>
internal static class SuperSerialCards
{
    /// <summary>
    ///  The card as a saved machine keeps it.
    /// </summary>
    internal const string Saved = "superSerial";

    /// <summary>
    ///  The card with an ImageWriter on it as a saved machine keeps it.
    /// </summary>
    internal const string SavedWithImageWriter = "superSerialImageWriter";

    /// <summary>
    ///  The hardware action that puts a card in.
    /// </summary>
    internal const string Add = "addSuperSerial";

    /// <summary>
    ///  The hardware action that puts a card in with an ImageWriter on it.
    /// </summary>
    internal const string AddWithImageWriter = "addSuperSerialImageWriter";

    /// <summary>
    ///  The card with an ImageWriter II on it as a saved machine keeps it.
    /// </summary>
    internal const string SavedWithImageWriter2 = "superSerialImageWriter2";

    /// <summary>
    ///  The hardware action that puts a card in with an ImageWriter II on it.
    /// </summary>
    internal const string AddWithImageWriter2 = "addSuperSerialImageWriter2";

    private const string FullSpeed = "fullSpeed";
    private const string PaperAtPerforation = "paperAtPerforation";
    private const int DefaultBaud = 9600;
    private const string Printer = "printer";
    private const string Communications = "communications";

    /// <summary>
    ///  Reads the launch's <c>superSerialCards</c> as the hardware actions that put them in.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="slots">The slots a card can go in, for the error message.</param>
    /// <returns>Each card's slot, its action and the action's arguments, in the order given.</returns>
    /// <exception cref="ArgumentException">The option is not an array of objects with a slot.</exception>
    internal static List<(int Slot, string Action, JsonObject Args)> LaunchCards(JsonObject args, string slots)
    {
        List<(int, string, JsonObject)> cards = [];
        if (args["superSerialCards"] is not { } option) { return cards; }
        if (option is not JsonArray array)
        {
            throw new ArgumentException("superSerialCards must be an array of { slot, mode, baud, imageWriter }.");
        }

        foreach (JsonNode? node in array)
        {
            if (node is not JsonObject card || card.Int("slot") is not { } slot)
            {
                throw new ArgumentException($"Each of superSerialCards needs a slot: {slots}.");
            }

            cards.Add((slot, card.Bool("imageWriter") ?? false ? AddWithImageWriter : Add, card));
        }

        return cards;
    }

    /// <summary>
    ///  Gets the printer that an action puts on its card.
    /// </summary>
    /// <param name="action">The action that puts the card in.</param>
    /// <returns>The printer, or null for a card alone.</returns>
    internal static ImageWriterModel? ImageWriterOn(string action) => action switch
    {
        AddWithImageWriter => ImageWriterModel.ImageWriter,
        AddWithImageWriter2 => ImageWriterModel.ImageWriter2,
        _ => null
    };

    /// <summary>
    ///  Gets a card's switches: for a printer in slot 1 or with an ImageWriter, and for communications elsewhere, unless
    ///  the arguments say which.
    /// </summary>
    /// <param name="slot">The card's slot.</param>
    /// <param name="action">The action that puts it in.</param>
    /// <param name="args">The action's arguments, <c>mode</c> and <c>baud</c>.</param>
    /// <returns>The switches that are on.</returns>
    /// <exception cref="ArgumentException">An argument is not one the switches can choose.</exception>
    internal static SuperSerialSwitches Switches(int slot, string action, JsonObject args)
    {
        bool communications = args.String("mode") switch
        {
            null => slot != 1 && ImageWriterOn(action) is null,
            Printer => false,
            Communications => true,
            _ => throw new ArgumentException($"A Super Serial Card's mode is {Printer} or {Communications}.")
        };

        int baud = args.Int("baud") ?? DefaultBaud;
        if (!Apple2SuperSerialCard.BaudRates.Contains(baud))
        {
            throw new ArgumentException(
                $"A Super Serial Card's baud is one of {string.Join(", ", Apple2SuperSerialCard.BaudRates.ToArray())}, "
                    + $"not {baud}.");
        }

        return Apple2SuperSerialCard.SwitchesFor(communications, baud);
    }

    /// <summary>
    ///  Connects an ImageWriter to a card, or takes off the one it has. The card keeps its switches, but one set for
    ///  communications is set for the printer, at the rate it had.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="args">The arguments of <see cref="LaunchPrinter.Set"/>.</param>
    /// <param name="replace">Puts a card with switches and a printer in the card's place.</param>
    /// <exception cref="ArgumentException">There is no such printer.</exception>
    internal static void SetPrinter(
        Apple2SuperSerialCard card,
        JsonObject args,
        Action<SuperSerialSwitches, ImageWriterModel?> replace)
    {
        ImageWriterModel? printer = args.String("printer") switch
        {
            "none" => null,
            "imagewriter" => ImageWriterModel.ImageWriter,
            "imagewriter2" => ImageWriterModel.ImageWriter2,
            _ => throw new ArgumentException("printer must be none, imagewriter or imagewriter2.")
        };

        bool changes = printer is not null && IsOn(card, SuperSerialSwitches.Communications);
        replace(changes ? Apple2SuperSerialCard.SwitchesFor(communications: false, card.SwitchBaudRate) : card.Switches, printer);
    }

    /// <summary>
    ///  Gets the name a saved machine keeps a card by.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <returns>The name.</returns>
    internal static string SavedName(Apple2SuperSerialCard card) => card.ImageWriter?.Model switch
    {
        null => Saved,
        ImageWriterModel.ImageWriter2 => SavedWithImageWriter2,
        _ => SavedWithImageWriter
    };

    /// <summary>
    ///  Gets a card's row.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="note">What else the machine has to say of it, or empty.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(Apple2SuperSerialCard card, string note = "")
    {
        bool communications = IsOn(card, SuperSerialSwitches.Communications);
        string use = card.ImageWriter is not null
            ? $"An {AppleImageWriter.Name(card.ImageWriter.Model)} on Apple's serial card. Its pages are held until Record names a PDF, Word or text file. "
            : "Apple's serial card, for a printer, a modem or a terminal. What it sends is held until Record names a file, and "
                + "Send types into it. ";

        string how = communications
            ? $"IN#{card.Slot} and PR#{card.Slot} use it, and Control-A starts its commands. "
            : $"PR#{card.Slot} prints on it, and Control-I starts its commands. ";

        return new(
            $"slot{card.Slot}",
            $"Slot {card.Slot}",
            card.ImageWriter is null
                ? $"Super Serial Card, {card.SwitchBaudRate} baud"
                : $"Super Serial Card and {AppleImageWriter.Name(card.ImageWriter.Model)}, {card.SwitchBaudRate} baud",
            $"{use}{how}The launch's superSerialCards installs it; Remove Card takes it out.{(note.Length == 0 ? "" : " ")}{note}",
            [card.Device.Id],
            ["removeCard", LaunchPrinter.Set],
            [
                new(
                    "communications",
                    "Communications mode",
                    communications,
                    "Switch SW1-5: on for a modem or a terminal, off for a printer. It sets the other switches to the "
                        + "usual ones for that use too, but keeps the rate. The firmware reads the switches at the first PR# or IN# after a reset."),
                new(
                    "lineFeeds",
                    "Line feed after each return",
                    IsOn(card, SuperSerialSwitches.LineFeeds),
                    "Switch SW2-5. A printer that feeds the paper itself after a return double spaces with it on."),
                new(
                    "interrupts",
                    "Interrupts",
                    IsOn(card, SuperSerialSwitches.Interrupts),
                    "Switch SW2-6: the 6551's interrupts reach the Apple, as some terminal programs need."),
                .. card.ImageWriter is not IPagePrinter printer
                    ? (HardwareSetting[])[]
                    :
                    [
                        new(
                            FullSpeed,
                            "Print at full speed",
                            printer.IsInstant,
                            "On, the printer takes characters as fast as they come. Off, the Apple waits while it prints."),
                        new(
                            PaperAtPerforation,
                            "Start pages at the perforation",
                            printer.StartsAtPerforation,
                            "On, a page starts with the head at its sheet's top edge, for programs that leave the margin there "
                                + "themselves. Off, it starts below it, with a margin. Paper at the start of a sheet with nothing "
                                + "on it moves at once; otherwise the setting counts from Form Feed.")
                    ]
            ]);
    }

    /// <summary>
    ///  Changes one of a card's settings.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="args">The action's arguments, <c>setting</c> and <c>value</c>.</param>
    /// <exception cref="ArgumentException">The card has no such setting.</exception>
    internal static void Set(Apple2SuperSerialCard card, JsonObject args)
    {
        bool on = args.Bool("value") ?? throw new ArgumentException("value is required.");
        SuperSerialSwitches position;
        switch (args.String("setting"))
        {
            case FullSpeed when card.ImageWriter is { } printer:
                printer.IsInstant = on;
                return;
            case PaperAtPerforation when card.ImageWriter is { } printer:
                printer.StartsAtPerforation = on;
                return;
            case "communications":
                if (on != IsOn(card, SuperSerialSwitches.Communications))
                {
                    card.Switches = Apple2SuperSerialCard.SwitchesFor(on, card.SwitchBaudRate);
                }

                return;
            case "lineFeeds":
                position = SuperSerialSwitches.LineFeeds;
                break;
            case "interrupts":
                position = SuperSerialSwitches.Interrupts;
                break;
            default:
                throw new ArgumentException($"The Super Serial Card has no setting '{args.String("setting")}'.");
        }

        card.Switches = on ? card.Switches | position : card.Switches & ~position;
    }

    private static bool IsOn(Apple2SuperSerialCard card, SuperSerialSwitches position) => (card.Switches & position) != 0;
}
