// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  A dot matrix printer that a launch can connect, and that can print a file again.
/// </summary>
/// <param name="Id">What the <c>printer</c> option calls it.</param>
/// <param name="Name">What its device is called.</param>
/// <param name="Fonts">Its characters, by the numbers of its faces.</param>
/// <param name="Connect">Creates it for a port, with the switches that a launch sets.</param>
/// <param name="Create">
///  Creates one that no computer drives, which feeds the paper after a carriage return or not, and whose sheets go
///  where they are told.
/// </param>
internal sealed record PrinterModel(
    string Id,
    string Name,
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
            "Epson MX-80",
            Mx80Printer.Fonts,
            (port, switches) => new Mx80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines
            },
            Mx80Printer.Create),
        Fx("fx80", "Epson FX-80", FxPrinterModel.Fx80),
        Fx("fx850", "Epson FX-850", FxPrinterModel.Fx850),
        new(
            "ml80",
            "Okidata Microline 80",
            Microline80Printer.Fonts,
            (port, switches) =>
                new Microline80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
                {
                    FeedsAfterReturn = switches.FeedsAfterReturn,
                    IsInstant = switches.IsInstant,
                    KeepsLines = switches.KeepsLines
                },
            Microline80Printer.Create)
        {
            GrapplerKind = GrapplerPrinter.Okidata
        },
        Microline("ml82a", "Okidata Microline 82A", MicrolineModel.Ml82A),
        Microline("ml83a", "Okidata Microline 83A", MicrolineModel.Ml83A)
    ];

    /// <summary>
    ///  Gets the kind of printer that a Grappler+'s switches are set for with this one on it.
    /// </summary>
    internal GrapplerPrinter GrapplerKind { get; private init; } = GrapplerPrinter.Epson;

    /// <summary>
    ///  Finds a printer.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when there is none.</returns>
    internal static PrinterModel? Find(string id) => All.FirstOrDefault(model => model.Id == id);

    /// <summary>
    ///  Finds which printer a connected one is.
    /// </summary>
    /// <param name="printer">The connected printer, or null.</param>
    /// <returns>The printer, or null when it is none of these.</returns>
    internal static PrinterModel? Of(IParallelPrinter? printer) =>
        printer is null ? null : All.FirstOrDefault(model => model.Name == printer.Device.Info.Name);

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

    private static PrinterModel Fx(string id, string name, FxPrinterModel model) => new(
        id,
        name,
        FxPrinter.Fonts,
        (port, switches) => new FxPrinter(model, port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
        {
            FeedsAfterReturn = switches.FeedsAfterReturn,
            IsInstant = switches.IsInstant,
            KeepsLines = switches.KeepsLines
        },
        (feedsAfterReturn, takeSheet) => FxPrinter.Create(model, feedsAfterReturn, takeSheet));

    private static PrinterModel Microline(string id, string name, MicrolineModel model) => new(
        id,
        name,
        Microline82Printer.Fonts,
        (port, switches) =>
            new Microline82Printer(model, port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines
            },
        (feedsAfterReturn, takeSheet) => Microline82Printer.Create(model, feedsAfterReturn, takeSheet))
    {
        GrapplerKind = GrapplerPrinter.Okidata
    };
}
