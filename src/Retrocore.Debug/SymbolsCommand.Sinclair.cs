// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.JupiterAce;
using Retrocore.Machines.Spectrum;
using Retrocore.Machines.Zx81;

namespace Retrocore.Debug;

// The symbol files of the ZX Spectrum's, the ZX81 and ZX80's, and the Jupiter Ace's ROMs.
internal static partial class SymbolsCommand
{
    // These ROMs are all marked as banked: their ports, and values such as an address less an index, are numbers that a place
    // in the ROM has too, and a Spectrum's ROMs name places in each other.
    private static void WriteSpectrum(string folder)
    {
        string roms = SpectrumSdkModules.RomDirectory;
        foreach (string source in SpectrumSdkModules.SymbolModels.SelectMany(SpectrumSdkModules.Sources).Distinct())
        {
            SpectrumModel[] models = [.. SpectrumSdkModules.SymbolModels.Where(model => SpectrumSdkModules.Sources(model).Contains(source))];
            string part = Path.GetFileNameWithoutExtension(source);

            // The ROM whose entry points these are defines them itself. To the others they are another ROM's.
            string? entries = part switch
            {
                "Plus3Dos" => "Dos::",
                "Plus3Syntax" => "SyntaxRom",
                _ => null
            };

            new SymbolFileWriter(folder, roms)
            {
                OwnInBank = (name, _, _) => entries is not null && name.StartsWith(entries, StringComparison.Ordinal)
            }.WriteVersions(
                part,
                variants => $"ZX Spectrum {string.Join(" and ", variants.Select(Title))}'s {Rom(part)}",
                [.. models.Select(model => (SpectrumSdkModules.SymbolVariant(model), SpectrumSdkModules.Assemble(Path.Join(roms, source), model)))],
                origin: 0,
                SpectrumRoms.RomSize,
                banked: true);
        }

        new SymbolFileWriter(folder, roms).WriteVersions(
            "Interface1",
            variants => $"ZX Interface 1's ROM, version{(variants.Length == 1 ? "" : "s")} {string.Join(" and ", variants.Select(variant => variant[^1]))}",
            [
                .. Enumerable.Range(1, SpectrumSdkModules.Interface1Versions).Select(version => (
                    SpectrumSdkModules.Interface1Variant(version),
                    SpectrumSdkModules.AssembleInterface1(Path.Join(roms, SpectrumSdkModules.Interface1Source), version)))
            ],
            origin: 0,
            SpectrumInterface1.RomSize,
            banked: true);

        static string Title(string variant) => variant switch
        {
            "Spectrum48K" => "48K",
            "Spectrum128K" => "128",
            "SpectrumPlus2" => "+2",
            _ => "+3"
        };

        static string Rom(string part) => part switch
        {
            "Spectrum128" => "editor ROM",
            "Plus3Editor" => "editor ROM",
            "Plus3Syntax" => "syntax ROM",
            "Plus3Dos" => "+3DOS ROM",
            _ => "48 BASIC ROM"
        };
    }

    private static void WriteZx81(string folder)
    {
        string roms = Zx81SdkModules.RomDirectory;
        SymbolFileWriter writer = new(folder, roms);
        writer.WriteVersions(
            "Zx81",
            variants => $"ZX81's ROM, version{(variants.Length == 1 ? "" : "s")} {string.Join(" and ", variants.Select(variant => variant[^1]))}",
            [
                .. Enumerable.Range(1, Zx81SdkModules.Versions).Select(version => (
                    Zx81SdkModules.SymbolVariant(version),
                    Zx81SdkModules.Assemble(Path.Join(roms, Zx81SdkModules.Source), version)))
            ],
            origin: 0,
            Zx81Roms.Zx81Size,
            banked: true);

        writer.Write(
            "ZX80's ROM",
            Zx81SdkModules.AssembleZx80(Path.Join(roms, Zx81SdkModules.Zx80Source)),
            origin: 0,
            Zx81Roms.Zx80Size,
            $"Zx80.{Zx81SdkModules.Zx80Variant}.asm",
            banked: true);
    }

    private static void WriteJupiterAce(string folder)
    {
        string roms = JupiterAceSdkModules.RomDirectory;
        AssemblyResult rom = JupiterAceSdkModules.Assemble(Path.Join(roms, JupiterAceSdkModules.Source));
        new SymbolFileWriter(folder, roms)
        {
            // The debugger finds these to run FORTH and to compile its source files.
            Keep =
            [
                "MainLoop::NextLine", "Line::Unknown", "Next::AtAddress", "Exit::Code",
                "INPUT_END", "STACK_GAP", "LINE_DONE", "TAKES_KEYS", "INCOMPLETE"
            ]
        }.Write("Jupiter Ace's ROM", rom, origin: 0, JupiterAceRoms.Size, "JupiterAce.Ace.asm", banked: true);
    }
}
