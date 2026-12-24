// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  The printer that a launch connects to a machine's Centronics port: its <c>printer</c> option, and
///  <c>printerSpeed</c>.
/// </summary>
internal static class LaunchPrinter
{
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

        switch (args.String("printer") ?? "none")
        {
            case "none":
                break;
            case "mx80":
                port.Connect(new Mx80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
                {
                    FeedsAfterReturn = feedsAfterReturn,
                    IsInstant = isInstant
                });

                break;
            default:
                throw new ArgumentException("printer must be none or mx80.");
        }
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
            "On the parallel port. Its pages are held until Record names a PDF file.",
            [port.Device.Id]);
}
