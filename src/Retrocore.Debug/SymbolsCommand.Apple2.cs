// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Debug;

// The symbol files of the Apple II, II Plus, IIe, IIc and IIgs's ROMs.
internal static partial class SymbolsCommand
{
    // The models, each with the name its files have.
    private static readonly (Apple2Model Model, string Variant, string Title)[] s_models =
    [
        (Apple2Model.II, "II", "Apple II"),
        (Apple2Model.IIPlus, "IIPlus", "Apple II Plus"),
        (Apple2Model.IIe, "Original", "original Apple IIe"),
        (Apple2Model.IIeEnhanced, "Enhanced", "Enhanced Apple IIe")
    ];

    // The IIc's ROM versions, newest first, each with the name its files have.
    private static readonly (byte Version, string Variant)[] s_versions =
    [
        (5, "IIcPlus"),
        (4, "IIc4"),
        (3, "IIc3"),
        (0, "IIc0"),
        (0xFF, "IIc255")
    ];

    private static void WriteApple2(string folder)
    {
        string roms = SdkModules.Apple2Directory(directory: null);
        string monitor = Path.Join(roms, "System", "Monitor.asm");
        SymbolFileWriter writer = new(folder, roms)
        {
            Shared = ["IIeEquates.asm", "ControlCodes.asm", "ascii.inc"],
            Entries = [("MonitorEntries.asm", "Monitor")],
            Include = ("IIeEquates.asm", "../IIeEquates.asm"),

            // DOS has names of its own spelled like the current ones.
            Historical = ["LOC1", "CV"],

            // These sources have a name in capitals only for a value, such as where code is copied to.
            CapitalLocations = false,

            // Apple2cFirmware/SecondBank.asm's names are places in the second bank itself.
            OwnInBank = (name, _, last) => last >= SdkModules.AppleSoftOrigin && name.StartsWith("SecondBank::", StringComparison.Ordinal)
        };

        foreach ((Apple2Model model, string variant, string title) in s_models)
        {
            writer.Write(
                $"{title}'s {(model == Apple2Model.IIPlus ? "Autostart " : "")}Monitor",
                SdkModules.AssembleSystem(monitor, SdkModules.MonitorOrigin, SdkModules.MonitorSize, model),
                SdkModules.MonitorOrigin,
                SdkModules.MonitorSize,
                $"Monitor.{variant}.asm");

            if (model == Apple2Model.II)
            {
                writer.Write(
                    $"{title}'s Integer BASIC",
                    SdkModules.AssembleIntegerBasic(SdkModules.IntegerBasicPath(roms)),
                    SdkModules.IntegerBasicOrigin,
                    SdkModules.IntegerBasicSize,
                    $"IntegerBasic.{variant}.asm");

                writer.Write(
                    "Programmer's Aid #1",
                    SdkModules.AssembleProgrammersAid(SdkModules.ProgrammersAidPath(roms)),
                    SdkModules.ProgrammersAidOrigin,
                    SdkModules.ProgrammersAidSize,
                    $"ProgrammersAid.{variant}.asm");

                continue;
            }

            // The II Plus's AppleSoft has the original IIe's names at the same addresses, so one file is for both.
            if (model != Apple2Model.IIPlus)
            {
                string appleSoft = SdkModules.AppleSoftPath(roms);
                writer.Write(
                    $"{title}{(model == Apple2Model.IIe ? " and II Plus" : "")}'s Applesoft II",
                    SdkModules.AssembleAppleSoft(appleSoft, model),
                    SdkModules.AppleSoftOrigin,
                    SdkModules.AppleSoftSize,
                    $"AppleSoft.{variant}.asm",
                    model == Apple2Model.IIe ? [SdkModules.AssembleAppleSoft(appleSoft, Apple2Model.IIPlus)] : []);
            }

            if (!model.IsIIe()) { continue; }
            writer.Write(
                $"{title}'s internal firmware",
                SdkModules.AssembleSystem(SdkModules.FirmwarePath(model, roms), SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, model),
                SdkModules.FirmwareOrigin,
                SdkModules.FirmwareSize,
                $"Firmware.{variant}.asm");
        }

        WriteIIc(writer);
        WriteIIgs(writer);
    }

    // Writes the files of the Apple IIc and IIc Plus's ROMs, by version.
    private static void WriteIIc(SymbolFileWriter writer)
    {
        var roms = s_versions.Select(version => (version.Variant, Parts: SdkModules.AssembleApple2c(version.Version))).ToArray();
        Write("Apple2cFirmware", "firmware", roms.Select(rom => (rom.Variant, rom.Parts.Firmware)), SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, banked: true);
        Write("AppleSoft", "Applesoft II", roms.Select(rom => (rom.Variant, rom.Parts.AppleSoft)), SdkModules.AppleSoftOrigin, SdkModules.AppleSoftSize);
        Write("Monitor", "Monitor", roms.Select(rom => (rom.Variant, rom.Parts.Monitor)), SdkModules.MonitorOrigin, SdkModules.MonitorSize);
        Write(
            "Apple2cSecondBank",
            "second bank",
            [.. from rom in roms where rom.Parts.SecondBank is not null select (rom.Variant, rom.Parts.SecondBank)],
            SdkModules.FirmwareOrigin,
            0x10000 - SdkModules.FirmwareOrigin,
            banked: true);

        void Write(string part, string name, IEnumerable<(string, AssemblyResult)> versions, int origin, int size, bool banked = false) =>
            writer.WriteVersions(part, variants => $"Apple IIc's {name}, ROM version {string.Join(" and ", variants.Select(Number))}", versions, origin, size, banked);

        static string Number(string variant) => variant == "IIcPlus" ? "5 (the IIc Plus)" : variant[3..];
    }

    // Writes the files of the Apple IIgs's ROMs, by version. A part can be at other addresses in each, or in another bank.
    private static void WriteIIgs(SymbolFileWriter writer)
    {
        var roms = ((Apple2gsRomVersion Version, string Variant)[])
            [(Apple2gsRomVersion.Rom03, "IIgs3"), (Apple2gsRomVersion.Rom01, "IIgs1"), (Apple2gsRomVersion.Rom00, "IIgs0")];

        var parts =
            from rom in roms
            from source in Apple2gsRomSource.For(rom.Version, directory: null)
            let result = source.Assemble(source.Path, rom.Version)
            let section = result.Sections[0]
            group (rom.Variant, result) by (Part: Path.GetFileNameWithoutExtension(source.Path), section.Origin, section.Bytes.Length, source.Bank);

        foreach (var part in parts)
        {
            writer.WriteVersions(
                part.Key.Part,
                variants => $"Apple IIgs's {part.Key.Part["Apple2gs".Length..]}, ROM {string.Join(" and ", variants.Select(variant => $"0{variant[^1]}"))}",
                part,
                part.Key.Origin,
                part.Key.Length,
                bank: part.Key.Bank >> 16);
        }

        writer.Write(
            "Apple IIgs's Applesoft II",
            SdkModules.AssembleApple2gsAppleSoft(SdkModules.AppleSoftPath()),
            SdkModules.AppleSoftOrigin,
            SdkModules.AppleSoftSize,
            "AppleSoft.IIgs.asm");
    }
}
