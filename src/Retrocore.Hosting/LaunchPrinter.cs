// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  The printer that a launch connects to a machine's Centronics port, or to a serial port through a serial interface or
///  its own port: its <c>printer</c> option, with <c>printerSpeed</c>, <c>printerLayout</c> and <c>printerDensity</c>.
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
    internal static string Ids =>
        $"{string.Join(", ", PrinterModel.All.SkipLast(1).Select(model => model.Id))} or {PrinterModel.All[^1].Id}";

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

        double density = Density(args.Double("printerDensity"))
            ?? throw new ArgumentException("printerDensity must be from 10 to 16.5.");

        return new(feedsAfterReturn, isInstant, keepsLines, density);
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
        PrinterSwitches switches = Switches(args, feedsAfterReturn);
        string printer = args.String("printer") ?? "none";
        if (printer == "none")
        {
            return;
        }

        PrinterModel model = PrinterModel.Find(printer)
            ?? throw new ArgumentException($"printer must be none, {Ids}.");

        port.Connect(model.Connect(port, switches));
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
    ///  Gets the printer's row among the hardware of a machine whose printer is on a serial port.
    /// </summary>
    /// <param name="printer">The printer's serial port, or null without a printer.</param>
    /// <param name="where">Which port it is on, such as <c>the serial I/O port</c>.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow SerialRow(SerialPrinterInterface? printer, string where) => printer is null
        ? new("printer", "Printer", "none", $"The launch's printer option connects one to {where}.")
        : new(
            "printer",
            "Printer",
            printer.Port.Device.Info.Name,
            $"On {where}, {(printer.IsBuiltIn ? "by its own serial port" : "through a serial interface")}. {PagesHeld}",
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
}
