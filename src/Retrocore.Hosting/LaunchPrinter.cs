// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  The printer that a launch connects to a machine's Centronics port, or to a serial port through a serial interface or
///  its own port: its <c>printer</c> option, with <c>printerSpeed</c>, <c>printerLayout</c>, <c>printerFonts</c>,
///  <c>printerPaper</c> and <c>printerDensity</c>. The Macintosh and the Apple IIgs also take the ImageWriters, and the VIC-20, 64 and 128 take
///  Commodore's on their serial bus, with <c>printerUnit</c>. The ZX81 and the earlier ZX Spectrums take Sinclair's on their
///  expansion port, and those Spectrums the others on a ZX Interface 1.
/// </summary>
internal static class LaunchPrinter
{
    /// <summary>
    ///  The hardware action that connects the printer of its <c>printer</c> argument to the card in a slot, or takes off
    ///  the one it has for <c>none</c>. A printer connected sets the switches that are for its kind, and the others stay.
    /// </summary>
    internal const string Set = "setPrinter";

    /// <summary>
    ///  What a row says of a connected printer's pages.
    /// </summary>
    internal const string PagesHeld =
        "Its pages are held until Record names a file: PDF, Word, text or the characters as they were sent.";

    /// <summary>
    ///  Gets the names of all printers, for a message.
    /// </summary>
    internal static string Ids => Names(PrinterModel.All);

    /// <summary>
    ///  Gets the names of the printers that a parallel port takes, for a message.
    /// </summary>
    internal static string ParallelIds => Names(PrinterModel.Parallel);

    /// <summary>
    ///  Gets whether a launch asks for a printer.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsWanted(JsonObject args) => args.String("printer") is not (null or "none");

    /// <summary>
    ///  Reads the name of a Word document's layout.
    /// </summary>
    /// <param name="layout">
    ///  <c>flowing</c>, for paragraphs, <c>printed</c>, for every line where it was printed, or null for the usual one.
    /// </param>
    /// <returns>Whether the lines are kept, or null for another name.</returns>
    internal static bool? KeepsLines(string? layout) => layout switch
    {
        null or "flowing" => false,
        "printed" => true,
        _ => null
    };

    /// <summary>
    ///  Reads what a Word document has of the printer's fonts.
    /// </summary>
    /// <param name="fonts">
    ///  <c>used</c>, for what its text uses, <c>complete</c>, for all of them, or null for the usual one.
    /// </param>
    /// <returns>Whether they are complete, or null for another name.</returns>
    internal static bool? EmbedsCompleteFonts(string? fonts) => fonts switch
    {
        null or "used" => false,
        "complete" => true,
        _ => null
    };

    /// <summary>
    ///  Reads where a printer's pages start.
    /// </summary>
    /// <param name="paper">
    ///  <c>margin</c>, for where the printer's paper is loaded, below the perforation, <c>perforation</c>, or null for
    ///  the usual one.
    /// </param>
    /// <returns>Whether they start at the perforation, or null for another name.</returns>
    internal static bool? StartsAtPerforation(string? paper) => paper switch
    {
        null or "margin" => false,
        "perforation" => true,
        _ => null
    };

    /// <summary>
    ///  Checks how many characters to the inch the knob of a Centronics 779 is set to.
    /// </summary>
    /// <param name="density">The characters to the inch, or null for the usual ten.</param>
    /// <returns>The characters to the inch, or null for more or fewer than the knob goes to.</returns>
    internal static double? Density(double? density) => density switch
    {
        null => Centronics779Printer.LeastDensity,
        { } own when Centronics779Printer.IsDensity(own) => own,
        _ => null
    };

    /// <summary>
    ///  Reads how a launch sets its printers up.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="feedsAfterReturn">
    ///  Whether the computer leaves line feeds to the printer, whose switch for them is then on.
    /// </param>
    /// <returns>The switches.</returns>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static PrinterSwitches Switches(JsonObject args, bool feedsAfterReturn = false)
    {
        bool isInstant = (args.String("printerSpeed") ?? "real") switch
        {
            "real" => false,
            "full" => true,
            _ => throw new ArgumentException("printerSpeed must be real or full.")
        };

        bool keepsLines = KeepsLines(args.String("printerLayout"))
            ?? throw new ArgumentException("printerLayout must be flowing or printed.");

        bool embedsCompleteFonts = EmbedsCompleteFonts(args.String("printerFonts"))
            ?? throw new ArgumentException("printerFonts must be used or complete.");

        bool startsAtPerforation = StartsAtPerforation(args.String("printerPaper"))
            ?? throw new ArgumentException("printerPaper must be margin or perforation.");

        double density = Density(args.Double("printerDensity"))
            ?? throw new ArgumentException("printerDensity must be from 10 to 16.5.");

        return new(feedsAfterReturn, isInstant, keepsLines, density, startsAtPerforation, embedsCompleteFonts);
    }

    /// <summary>
    ///  Connects the printer that a launch asks for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="port">The port.</param>
    /// <param name="feedsAfterReturn">
    ///  Whether the computer leaves line feeds to the printer, whose switch for them is then on.
    /// </param>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static void Connect(JsonObject args, ParallelPort port, bool feedsAfterReturn = false)
    {
        if (Find(args, model => model.Connect is not null, feedsAfterReturn) is ({ Connect: { } create }, var switches))
        {
            port.Connect(create(port, switches));
        }
    }

    /// <summary>
    ///  Connects the printer that a launch asks for to a serial port.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="rate">How fast the port's time passes.</param>
    /// <param name="controller">What drives the port.</param>
    /// <param name="connect">Connects the printer's serial port to the machine's.</param>
    /// <param name="feedsAfterReturn">
    ///  Whether the computer leaves line feeds to the printer, whose switch for them is then on.
    /// </param>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static void ConnectSerial(
        JsonObject args,
        ClockRate rate,
        string controller,
        Action<SerialPrinterInterface> connect,
        bool feedsAfterReturn = false)
    {
        bool isBuiltIn = args.String("printer") is { } id && PrinterModel.Find(id) is { HasSerialPort: true };
        SerialPrinterInterface board = new((long)Math.Round(rate.Hertz), controller, isBuiltIn);
        Connect(args, board.Port, feedsAfterReturn);
        if (board.Port.Printer is not null) { connect(board); }
    }

    /// <summary>
    ///  Connects the printer that a launch asks for to an Apple computer's serial port, which an ImageWriter is made
    ///  for.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="ticksPerSecond">How fast the port's time passes.</param>
    /// <param name="controller">What drives the port.</param>
    /// <param name="connect">Connects the printer to the port.</param>
    /// <param name="takesOthers">
    ///  Whether the port also takes the other printers, through a serial interface or their own port.
    /// </param>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static void ConnectApple(
        JsonObject args,
        long ticksPerSecond,
        string controller,
        Action<ISerialPrinter> connect,
        bool takesOthers)
    {
        if (Find(args, model => model.ConnectSerial is not null || (takesOthers && model.Connect is not null)) is not (var printer, var switches))
        {
            return;
        }

        if (printer.ConnectSerial is { } create)
        {
            connect(create(ticksPerSecond, controller, switches));
        }
        else if (printer.Connect is { } createParallel)
        {
            SerialPrinterInterface board = new(ticksPerSecond, controller, printer.HasSerialPort);
            board.Port.Connect(createParallel(board.Port, switches));
            connect(board);
        }
    }

    /// <summary>
    ///  Connects the printer that a launch asks for to Commodore's serial bus.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="connect">Connects the printer to the bus, given its device number.</param>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static void ConnectSerialBus(JsonObject args, Action<CommodorePrinter, int> connect)
    {
        int unit = args.Int("printerUnit") ?? 4;
        if (unit is not (4 or 5)) { throw new ArgumentException("printerUnit must be 4 or 5."); }
        if (Find(args, model => model.ConnectSerialBus is not null) is ({ ConnectSerialBus: { } create }, var switches))
        {
            connect(create(switches), unit);
        }
    }

    /// <summary>
    ///  Connects the printer that a launch asks for to a ZX81's or ZX Spectrum's expansion port.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="ticksPerSecond">The computer's clock.</param>
    /// <param name="orParallel">
    ///  Whether the computer also takes the printers of a parallel port, elsewhere: they connect nothing here.
    /// </param>
    /// <returns>The printer, or null without one.</returns>
    /// <exception cref="ArgumentException">An option is invalid.</exception>
    internal static ZxPrinter? ConnectExpansionPort(JsonObject args, int ticksPerSecond, bool orParallel = false)
    {
        if (Find(args, Takes) is not (var model, var switches))
        {
            return null;
        }

        return model.ConnectExpansionPort?.Invoke(ticksPerSecond, switches);

        bool Takes(PrinterModel printer) =>
            printer.ConnectExpansionPort is not null || (orParallel && printer.Connect is not null);
    }

    // Reads the options: the printer, of those that the port takes, or null without one, and how it is set up.
    private static (PrinterModel Model, PrinterSwitches Switches)? Find(
        JsonObject args,
        Func<PrinterModel, bool> takes,
        bool feedsAfterReturn = false)
    {
        PrinterSwitches switches = Switches(args, feedsAfterReturn);
        string printer = args.String("printer") ?? "none";
        if (printer == "none")
        {
            return null;
        }

        return PrinterModel.Find(printer) is { } model && takes(model)
            ? (model, switches)
            : throw new ArgumentException(Refusal([.. PrinterModel.All.Where(takes)]));
    }

    private static string Refusal(IReadOnlyList<PrinterModel> models) =>
        $"printer must be none{(models.Count == 1 ? " or" : ",")} {Names(models)}.";

    private static string Names(IReadOnlyList<PrinterModel> models) => models.Count == 1
        ? models[0].Id
        : $"{string.Join(", ", models.SkipLast(1).Select(model => model.Id))} or {models[^1].Id}";

    /// <summary>
    ///  Gets the printer's row among the hardware of a machine whose printer is on a serial port.
    /// </summary>
    /// <param name="printer">The printer, or the serial interface of one, or null without one.</param>
    /// <param name="where">Which port it is on, such as <c>the serial I/O port</c>.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow SerialRow(ISerialPrinter? printer, string where)
    {
        if (printer is null)
        {
            return new("printer", "Printer", "none", $"The launch's printer option connects one to {where}.");
        }

        bool hasBoard = printer is SerialPrinterInterface board && !board.IsBuiltIn;
        return new(
            "printer",
            "Printer",
            printer.Device.Info.Name,
            $"On {where}{(hasBoard ? ", through a serial interface" : "")}. {PagesHeld}",
            [printer.Device.Id]);
    }

    /// <summary>
    ///  Gets the printer's row among a machine's hardware.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="where">Which port it is.</param>
    /// <param name="withoutPrinter">What becomes of what is printed without a printer.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(
        ParallelPort port,
        string where = "the parallel port",
        string withoutPrinter = "What is printed goes as it is to a file named with Record.") => port.Printer is null
            ? new(
                "printer",
                "Printer",
                "none",
                $"{withoutPrinter} The launch's printer option connects one to {where}.",
                [port.Device.Id])
            : new(
                "printer",
                "Printer",
                port.Device.Info.Name,
                $"On {where}. {PagesHeld}",
                [port.Device.Id]);

    /// <summary>
    ///  Gets the printer's row among a ZX81's or ZX Spectrum's hardware.
    /// </summary>
    /// <param name="printer">The printer on the expansion port, or null without one.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(ZxPrinter? printer) => printer is null
        ? new("printer", "Printer", "none", "The launch's printer option connects a ZX Printer to the expansion port, or on a "
            + "ZX Spectrum another printer to the ZX Interface 1's serial port.")
        : new(
            "printer",
            "Printer",
            printer.Device.Info.Name,
            "On the expansion port, for LPRINT, LLIST and COPY in the ZX81's 8K BASIC or 48 BASIC. Its paper is held until "
                + "Record names a file: PDF, or the rows of dots as they were sent.",
            [printer.Device.Id]);

    /// <summary>
    ///  Gets the printer's row among the hardware of a machine with Commodore's serial bus.
    /// </summary>
    /// <param name="printer">The printer on the bus, or null without one.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(CommodorePrinterPort? printer) => printer is null
        ? new("printer", "Printer", "none", "The launch's printer option connects one to the serial bus.")
        : new(
            "printer",
            "Printer",
            printer.Printer.Device.Info.Name,
            $"On the serial bus as device {printer.Address}. {PagesHeld}",
            [printer.Printer.Device.Id]);
}
