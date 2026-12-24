// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  A dot matrix printer that a launch can connect, and that can print a file again.
/// </summary>
/// <param name="Id">What the <c>printer</c> option calls it.</param>
/// <param name="Font">Its characters.</param>
/// <param name="Connect">Creates it for a port, with the switches that a launch sets.</param>
/// <param name="Create">
///  Creates one that no computer drives, which feeds the paper after a carriage return or not, and whose sheets go
///  where they are told.
/// </param>
internal sealed record PrinterModel(
    string Id,
    PrinterFont Font,
    Func<ParallelPort, PrinterSwitches, IParallelPrinter> Connect,
    Func<bool, Action<PrintedSheet>, IPagePrinter> Create)
{
    /// <summary>
    ///  Gets the printers.
    /// </summary>
    internal static IReadOnlyList<PrinterModel> All { get; } =
    [
        new(
            "mx80",
            Mx80Printer.Font,
            (port, switches) => new Mx80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines
            },
            Mx80Printer.Create)
    ];

    /// <summary>
    ///  Finds a printer.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when there is none.</returns>
    internal static PrinterModel? Find(string id) => All.FirstOrDefault(model => model.Id == id);
}
