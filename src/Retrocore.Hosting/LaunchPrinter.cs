// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  The printer that a launch connects to a machine's Centronics port, to a serial port through a serial interface, or
///  to Commodore's serial bus: its <c>printer</c> option, with <c>printerSpeed</c> and <c>printerLayout</c>, and
///  <c>printerUnit</c> on the bus.
/// </summary>
internal static class LaunchPrinter
{
    /// <summary>
    ///  What a row says of a connected printer's pages.
    /// </summary>
    internal const string PagesHeld =
        "Its pages are held until Record names a file: PDF, Word, text or the characters as they were sent.";

    /// <summary>
    ///  Gets the printers' names, for a message.
    /// </summary>
    internal static string Ids => Names(PrinterModel.All);

    /// <summary>
    ///  Gets the names of the printers for a Centronics port, for a message.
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

        return new(feedsAfterReturn, isInstant, keepsLines);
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
        if (Read(args, model => model.Connect is not null, feedsAfterReturn) is ({ Connect: { } create }, { } switches))
        {
            port.Connect(create(port, switches));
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
        if (Read(args, model => model.ConnectSerialBus is not null) is ({ ConnectSerialBus: { } create }, { } switches))
        {
            connect(create(switches), unit);
        }
    }

    /// <summary>
    ///  Connects the printer that a launch asks for to a serial port.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="rate">How fast the port's time passes.</param>
    /// <param name="controller">What drives the port.</param>
    /// <param name="connect">Connects the printer's serial interface to the port.</param>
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
        SerialPrinterInterface board = new((long)Math.Round(rate.Hertz), controller);
        Connect(args, board.Port, feedsAfterReturn);
        if (board.Port.Printer is not null) { connect(board); }
    }

    /// <summary>
    ///  Gets the printer's row among the hardware of a machine whose printer is on a serial port.
    /// </summary>
    /// <param name="printer">The printer's serial interface, or null without one.</param>
    /// <param name="where">Which port it is on, such as <c>the serial I/O port</c>.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow SerialRow(SerialPrinterInterface? printer, string where) => printer is null
        ? new("printer", "Printer", "none", $"The launch's printer option connects one to {where}.")
        : new(
            "printer",
            "Printer",
            printer.Port.Device.Info.Name,
            $"On {where}, through a serial interface. {PagesHeld}",
            [printer.Port.Device.Id]);

    /// <summary>
    ///  Gets the printer's row among a machine's hardware.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="where">Which port it is.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(ParallelPort port, string where = "the parallel port") => port.Printer is null
        ? new(
            "printer",
            "Printer",
            "none",
            $"What is printed goes as it is to a file named with Record. The launch's printer option connects one to {where}.",
            [port.Device.Id])
        : new(
            "printer",
            "Printer",
            port.Device.Info.Name,
            $"On {where}. {PagesHeld}",
            [port.Device.Id]);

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

    // Reads the options, for a machine that some of the printers can be connected to.
    private static (PrinterModel? Model, PrinterSwitches? Switches) Read(
        JsonObject args,
        Func<PrinterModel, bool> canConnect,
        bool feedsAfterReturn = false)
    {
        PrinterSwitches switches = Switches(args, feedsAfterReturn);
        string printer = args.String("printer") ?? "none";
        if (printer == "none") { return default; }
        if (PrinterModel.Find(printer) is not { } model || !canConnect(model))
        {
            throw new ArgumentException($"printer must be none, {Names([.. PrinterModel.All.Where(canConnect)])}.");
        }

        return (model, switches);
    }

    private static string Names(IReadOnlyList<PrinterModel> models) =>
        $"{string.Join(", ", models.SkipLast(1).Select(model => model.Id))} or {models[^1].Id}";
}
