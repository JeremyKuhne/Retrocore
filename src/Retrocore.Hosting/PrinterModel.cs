// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using AppleImageWriter = Retrocore.Machines.Chips.ImageWriter;

namespace Retrocore.Hosting;

/// <summary>
///  A printer that a launch can connect, and that can print a file again.
/// </summary>
/// <param name="Id">What the <c>printer</c> option calls it.</param>
/// <param name="Name">What its device is called.</param>
/// <param name="Fonts">Its characters, by the numbers of its faces: none for one that is only sent dots.</param>
/// <param name="Connect">
///  Creates it for a port, with the switches that a launch sets; null for one that has only a serial interface
///  or is for Commodore's serial bus or Sinclair's expansion port.
/// </param>
/// <param name="Create">
///  Creates one that no computer drives, with the switches that say what it prints, and whose sheets go where they are
///  told.
/// </param>
/// <param name="ConnectSerial">
///  Creates one that has a serial interface of its own, for a port whose time passes at so many ticks a second and that
///  is driven by what the text says; null for the others.
/// </param>
internal sealed record PrinterModel(
    string Id,
    string Name,
    IReadOnlyList<PrinterFont> Fonts,
    Func<ParallelPort, PrinterSwitches, IParallelPrinter>? Connect,
    Func<PrinterSwitches, Action<PrintedSheet>, IPagePrinter> Create,
    Func<long, string, PrinterSwitches, ISerialPrinter>? ConnectSerial = null)
{
    /// <summary>
    ///  Creates it for Commodore's serial bus, with the switches that a launch sets, or null when it isn't for that.
    /// </summary>
    internal Func<PrinterSwitches, CommodorePrinter>? ConnectSerialBus { get; private init; }

    /// <summary>
    ///  Creates it for the expansion port of a ZX81 or ZX Spectrum, given the port's clock and the switches that a launch
    ///  sets, or null when it isn't for that.
    /// </summary>
    internal Func<int, PrinterSwitches, ZxPrinter>? ConnectExpansionPort { get; private init; }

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
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            },
            (switches, takeSheet) => Mx80Printer.Create(switches.FeedsAfterReturn, takeSheet)),
        Fx("fx80", "Epson FX-80", FxPrinterModel.Fx80),
        Fx("jx80", "Epson JX-80", FxPrinterModel.Jx80),
        Fx("fx850", "Epson FX-850", FxPrinterModel.Fx850),
        new(
            "gemini10x",
            "Star Gemini-10X",
            GeminiPrinter.Fonts,
            (port, switches) => new GeminiPrinter(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            },
            (switches, takeSheet) => GeminiPrinter.Create(switches.FeedsAfterReturn, takeSheet)),
        new(
            "ml80",
            "Okidata Microline 80",
            Microline80Printer.Fonts,
            (port, switches) => new Microline80Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            },
            (switches, takeSheet) => Microline80Printer.Create(switches.FeedsAfterReturn, takeSheet)),
        Microline("ml82a", "Okidata Microline 82A", MicrolineModel.Ml82A),
        Microline("ml83a", "Okidata Microline 83A", MicrolineModel.Ml83A),
        new(
            "centronics779",
            "Centronics 779",
            Centronics779Printer.Fonts,
            (port, switches) => new Centronics779Printer(
                port.TicksPerSecond,
                port.Device.Info.Controller,
                port.Device.Id,
                switches.Density)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            },
            (switches, takeSheet) => Centronics779Printer.Create(switches.FeedsAfterReturn, switches.Density, takeSheet)),
        new(
            "dmp100",
            "Radio Shack DMP-100",
            Dmp100Printer.Fonts,
            (port, switches) => new Dmp100Printer(port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            },
            (_, takeSheet) => Dmp100Printer.Create(takeSheet))
            { HasSerialPort = true },
        Apple("imagewriter", ImageWriterModel.ImageWriter),
        Apple("imagewriter2", ImageWriterModel.ImageWriter2),
        Mps801("mps801", "Commodore MPS-801", Mps801Model.Mps801),
        new(
            "mps802",
            "Commodore MPS-802",
            [Mps802Printer.Font],
            Connect: null,
            (_, takeSheet) => Mps802Printer.Create(takeSheet))
        {
            ConnectSerialBus = switches => new Mps802Printer
            {
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            }
        },
        Mps801("mps803", "Commodore MPS-803", Mps801Model.Mps803),
        new("zxprinter", ZxPrinter.Name, [], Connect: null, (_, takeSheet) => ZxPrinter.Create(takeSheet))
        {
            ConnectExpansionPort = (ticksPerSecond, switches) => new(ticksPerSecond)
            {
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            }
        }

    ];

    /// <summary>
    ///  Gets the printers that a parallel port takes.
    /// </summary>
    internal static IReadOnlyList<PrinterModel> Parallel { get; } = [.. All.Where(model => model.Connect is not null)];

    /// <summary>
    ///  Gets whether a printer with <see cref="Connect"/> has a serial port too, and needs no board for one.
    /// </summary>
    internal bool HasSerialPort { get; init; }

    /// <summary>
    ///  Finds a printer.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when there is none.</returns>
    internal static PrinterModel? Find(string id) => All.FirstOrDefault(model => model.Id == id);

    /// <summary>
    ///  Finds a printer that a parallel port takes.
    /// </summary>
    /// <param name="id">Its <see cref="Id"/>.</param>
    /// <returns>The printer, or null when there is none.</returns>
    internal static PrinterModel? FindParallel(string id) => Parallel.FirstOrDefault(model => model.Id == id);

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
    ///  Gets what a command calls a font: its face, such as <c>sans-serif</c>, with <c>-prop</c> when it is proportional,
    ///  or for a face without a name the font's <see cref="PrinterFont.Name"/>.
    /// </summary>
    /// <param name="font">The font.</param>
    /// <returns>The name.</returns>
    internal static string FaceId(PrinterFont font) =>
        (font.Face.Length == 0
            ? font.Name
            : $"{font.Face}{(font.IsProportional ? " Prop" : "")}").Replace(' ', '-').ToLowerInvariant();

    private static PrinterModel Fx(string id, string name, FxPrinterModel model) => new(
        id,
        name,
        FxPrinter.Fonts(model),
        (port, switches) => new FxPrinter(model, port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
        {
            FeedsAfterReturn = switches.FeedsAfterReturn,
            IsInstant = switches.IsInstant,
            KeepsLines = switches.KeepsLines,
            EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
            StartsAtPerforation = switches.StartsAtPerforation
        },
        (switches, takeSheet) => FxPrinter.Create(model, switches.FeedsAfterReturn, takeSheet));

    private static PrinterModel Microline(string id, string name, MicrolineModel model) => new(
        id,
        name,
        Microline82Printer.Fonts(model),
        (port, switches) =>
            new Microline82Printer(model, port.TicksPerSecond, port.Device.Info.Controller, port.Device.Id)
            {
                FeedsAfterReturn = switches.FeedsAfterReturn,
                IsInstant = switches.IsInstant,
                KeepsLines = switches.KeepsLines,
                EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
                StartsAtPerforation = switches.StartsAtPerforation
            },
        (switches, takeSheet) => Microline82Printer.Create(model, switches.FeedsAfterReturn, takeSheet));

    private static PrinterModel Apple(string id, ImageWriterModel model) => new(
        id,
        AppleImageWriter.Name(model),
        AppleImageWriter.Fonts(model),
        Connect: null,
        (switches, takeSheet) => AppleImageWriter.Create(model, switches.FeedsAfterReturn, takeSheet),
        (ticksPerSecond, controller, switches) => new AppleImageWriter(ticksPerSecond, model, controller: controller)
        {
            FeedsAfterReturn = switches.FeedsAfterReturn,
            IsInstant = switches.IsInstant,
            KeepsLines = switches.KeepsLines,
            EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
            StartsAtPerforation = switches.StartsAtPerforation
        });

    private static PrinterModel Mps801(string id, string name, Mps801Model model) => new(
        id,
        name,
        [model.Font],
        Connect: null,
        (_, takeSheet) => Mps801Printer.Create(model, takeSheet))
    {
        ConnectSerialBus = switches => new Mps801Printer(model)
        {
            IsInstant = switches.IsInstant,
            KeepsLines = switches.KeepsLines,
            EmbedsCompleteFonts = switches.EmbedsCompleteFonts,
            StartsAtPerforation = switches.StartsAtPerforation
        }
    };
}
