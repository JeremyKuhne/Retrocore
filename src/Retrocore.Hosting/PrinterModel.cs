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
/// <param name="Fonts">Its characters, by the numbers of its faces.</param>
/// <param name="Connect">Creates it for a port, with the switches that a launch sets.</param>
/// <param name="Create">
///  Creates one that no computer drives, which feeds the paper after a carriage return or not, and whose sheets go
///  where they are told.
/// </param>
internal sealed record PrinterModel(
    string Id,
    IReadOnlyList<PrinterFont> Fonts,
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
            Mx80Printer.Fonts,
            (port, switches) => new Mx80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines
            },
            Mx80Printer.Create),
        Fx("fx80", FxPrinterModel.Fx80),
        Fx("fx850", FxPrinterModel.Fx850),
        new(
            "ml80",
            Microline80Printer.Fonts,
            (port, switches) =>
                new Microline80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
                {
                    FeedsAfterReturn = switches.FeedsAfterReturn,
                    IsInstant = switches.IsInstant,
                    KeepsLines = switches.KeepsLines
                },
            Microline80Printer.Create),
        Microline("ml82a", MicrolineModel.Ml82A),
        Microline("ml83a", MicrolineModel.Ml83A)
    ];

    /// <summary>
    ///  Finds a printer.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when there is none.</returns>
    internal static PrinterModel? Find(string id) => All.FirstOrDefault(model => model.Id == id);

    /// <summary>
    ///  Finds one of the printer's fonts.
    /// </summary>
    /// <param name="face">Its <see cref="FaceId"/>.</param>
    /// <returns>The font, or null when there is none.</returns>
    internal PrinterFont? FindFont(string face) => Fonts.FirstOrDefault(font => FaceId(font) == face);

    /// <summary>
    ///  Gets what a command calls a font: its name after Retrocore's, such as <c>sans-serif</c>.
    /// </summary>
    /// <param name="font">The font.</param>
    /// <returns>The name.</returns>
    internal static string FaceId(PrinterFont font) =>
        font.Family[(font.Family.IndexOf(' ') + 1)..].Replace(' ', '-').ToLowerInvariant();

    private static PrinterModel Fx(string id, FxPrinterModel model) => new(
        id,
        FxPrinter.Fonts,
        (port, switches) => new FxPrinter(model, port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
        {
            FeedsAfterReturn = switches.FeedsAfterReturn,
            IsInstant = switches.IsInstant,
            KeepsLines = switches.KeepsLines
        },
        (feedsAfterReturn, takeSheet) => FxPrinter.Create(model, feedsAfterReturn, takeSheet));

    private static PrinterModel Microline(string id, MicrolineModel model) => new(
        id,
        Microline82Printer.Fonts,
        (port, switches) =>
            new Microline82Printer(model, port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines
            },
        (feedsAfterReturn, takeSheet) => Microline82Printer.Create(model, feedsAfterReturn, takeSheet));
}
