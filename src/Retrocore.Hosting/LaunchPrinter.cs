// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  The printer that a launch connects to a machine's Centronics port: its <c>printer</c> option, with
///  <c>printerSpeed</c> and <c>printerLayout</c>.
/// </summary>
internal static class LaunchPrinter
{
    /// <summary>
    ///  Gets the printers' names, for a message.
    /// </summary>
    internal static string Ids =>
        $"{string.Join(", ", PrinterModel.All.SkipLast(1).Select(model => model.Id))} or {PrinterModel.All[^1].Id}";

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
        bool isInstant = (args.String("printerSpeed") ?? "real") switch
        {
            "real" => false,
            "full" => true,
            _ => throw new ArgumentException("printerSpeed must be real or full.")
        };

        bool keepsLines = KeepsLines(args.String("printerLayout"))
            ?? throw new ArgumentException("printerLayout must be flowing or printed.");

        string printer = args.String("printer") ?? "none";
        if (printer == "none")
        {
            return;
        }

        PrinterModel model = PrinterModel.Find(printer)
            ?? throw new ArgumentException($"printer must be none, {Ids}.");

        port.Connect(model.Connect(port, new(feedsAfterReturn, isInstant, keepsLines)));
    }

    /// <summary>
    ///  Gets the printer's row among a machine's hardware.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The row.</returns>
    internal static HardwareRow Row(ParallelPort port) => port.Printer is null
        ? new(
            "printer",
            "Printer",
            "none",
            "What is printed goes as it is to a file named with Record. The launch's printer option connects a printer.",
            [port.Device.Id])
        : new(
            "printer",
            "Printer",
            port.Device.Info.Name,
            "On the parallel port. Its pages are held until Record names a file: PDF, Word, text or the characters as they were sent.",
            [port.Device.Id]);
}
