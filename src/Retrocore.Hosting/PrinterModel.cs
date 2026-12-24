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
/// <param name="Name">What its device is called.</param>
/// <param name="Fonts">Its characters, by the numbers of its faces.</param>
/// <param name="Connect">Creates it for a port, with the switches that a launch sets.</param>
/// <param name="Create">
///  Creates one that no computer drives, which feeds the paper after a carriage return or not, where the printer
///  has a choice, and whose sheets go where they are told.
/// </param>
internal sealed record PrinterModel(
    string Id,
    string Name,
    IReadOnlyList<PrinterFont> Fonts,
    Func<ParallelPort, PrinterSwitches, IParallelPrinter> Connect,
    Func<bool, Action<PrintedSheet>, IPagePrinter> Create)
{
    /// <summary>
    ///  Gets Epson's printers, which are those that a Grappler+ has commands for.
    /// </summary>
    internal static IReadOnlyList<PrinterModel> Epsons { get; } =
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
        Fx("fx850", "Epson FX-850", FxPrinterModel.Fx850)
    ];

    /// <summary>
    ///  Gets all the printers.
    /// </summary>
    internal static IReadOnlyList<PrinterModel> All { get; } =
    [
        .. Epsons,
        new(
            "dmp100",
            "Radio Shack DMP-100",
            Dmp100Printer.Fonts,
            (port, switches) => new Dmp100Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines
            },
            (_, takeSheet) => Dmp100Printer.Create(takeSheet))
            { HasSerialPort = true }
    ];

    /// <summary>
    ///  Gets whether the printer has a serial port of its own, and needs no board for one.
    /// </summary>
    internal bool HasSerialPort { get; init; }

    /// <summary>
    ///  Finds a printer.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when there is none.</returns>
    internal static PrinterModel? Find(string id) => All.FirstOrDefault(model => model.Id == id);

    /// <summary>
    ///  Finds one of Epson's printers.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when it is none of them.</returns>
    internal static PrinterModel? FindEpson(string id) => Epsons.FirstOrDefault(model => model.Id == id);

    /// <summary>
    ///  Lists printers for a message.
    /// </summary>
    /// <param name="models">The printers, two or more.</param>
    /// <returns>What the <c>printer</c> option calls them, such as <c>mx80, fx80 or fx850</c>.</returns>
    internal static string Ids(IReadOnlyList<PrinterModel> models) =>
        $"{string.Join(", ", models.SkipLast(1).Select(model => model.Id))} or {models[^1].Id}";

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
}
