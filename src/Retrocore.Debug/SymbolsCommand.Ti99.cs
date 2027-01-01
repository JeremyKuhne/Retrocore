// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;

namespace Retrocore.Debug;

// The symbol files of the TI-99/4A's and 99/4's consoles, of its cards and of the Extended BASIC cartridge.
internal static partial class SymbolsCommand
{
    private static void WriteTi99(string folder)
    {
        string roms = Ti99SdkModules.SourceDirectory(directory: null);
        SymbolFileWriter writer = new(folder, roms) { Keep = Ti99DebugTarget.RomNames };
        (string Variant, Ti99Model Model, string Title)[] consoles =
        [
            ("Ti994A", Ti99Model.Ti994A, "TI-99/4A"),
            ("Ti994", Ti99Model.Ti994, "TI-99/4")
        ];

        (string, AssemblyResult)[] Build(string source, Func<string, Ti99Model, AssemblyResult> assemble, bool hasQi = false) =>
        [
            .. from console in hasQi ? [.. consoles, ("Ti994QI", Ti99Model.Ti994QI, "TI-99/4QI")] : consoles
               select (console.Variant, Whole(assemble(Path.Join(roms, source), console.Model)))
        ];

        Write(Ti99SdkModules.ConsoleSource, variants => $"{Console(variants)}'s ROM", Build(Ti99SdkModules.ConsoleSource, Ti99SdkModules.AssembleConsole));
        Write(
            Ti99SdkModules.MonitorSource,
            variants => $"{Console(variants)}'s first GROM, the monitor's",
            Build(Ti99SdkModules.MonitorSource, Ti99SdkModules.AssembleMonitor, hasQi: true));

        Write(
            Ti99SdkModules.BasicSource,
            variants => $"{Console(variants)}'s TI BASIC",
            Build(Ti99SdkModules.BasicSource, Ti99SdkModules.AssembleBasic));

        Card(Ti99SdkModules.DiskSource, "TI disk controller's ROM", Ti99SdkModules.AssembleDisk);
        Card(Ti99SdkModules.Rs232Source, "RS232 card's ROM", Ti99SdkModules.AssembleRs232);
        Card(Ti99SdkModules.ExtendedBasicSource, "TI Extended BASIC cartridge's GROMs", Ti99SdkModules.AssembleExtendedBasic);
        Banks(
            "TI Extended BASIC cartridge's ROM",
            [("Ti994A", Ti99SdkModules.AssembleExtendedBasicRom(Path.Join(roms, Ti99SdkModules.ExtendedBasicRomSource)))],
            Ti99SdkModules.ExtendedBasicRomBanks);

        Banks(
            "P-Code card's interpreter",
            [("Ti994A", Ti99SdkModules.AssemblePcodeInterpreter(Path.Join(roms, Ti99SdkModules.PcodeInterpreterSource)))],
            Ti99SdkModules.PcodeBanks);

        List<(string, AssemblyResult)> corComp = [];
        foreach (int version in Ti99SdkModules.CorCompVersions)
        {
            corComp.Add(($"CorComp{version}", Ti99SdkModules.AssembleCorComp(Path.Join(roms, Ti99SdkModules.CorCompSource), version)));
        }

        CardBanks(Ti99SdkModules.CorCompSource, "CorComp disk controller's ROM", corComp, Ti99PeripheralCard.DsrSpace);
        CardBanks(
            Ti99SdkModules.MyarcSource,
            "Myarc DDCC-1's ROM",
            [("Ti994A", Ti99SdkModules.AssembleMyarc(Path.Join(roms, Ti99SdkModules.MyarcSource)))],
            Ti99SdkModules.MyarcBank);

        CardBanks(
            Ti99SdkModules.HfdcSource,
            "Myarc HFDC's ROM",
            [("Ti994A", Ti99SdkModules.AssembleHfdc(Path.Join(roms, Ti99SdkModules.HfdcSource)))],
            Ti99SdkModules.HfdcBank);

        // The statements for another CPU, such as what Extended BASIC's GROMs have for the console to copy, are data here.
        static AssemblyResult Whole(AssemblyResult result) =>
            result.Part(0, result.Sections[0].Bytes.Length, result.Sections[0].Origin);

        string Console(string[] variants) =>
            string.Join(" and ", variants.Select(variant => variant == "Ti994QI" ? "TI-99/4QI" : consoles.First(console => console.Variant == variant).Title));

        // The CPU's memory and a card's registers have addresses that a ROM's code has too, as a bank's does.
        void Write(string source, Func<string[], string> title, (string Variant, AssemblyResult Result)[] versions) => writer.WriteVersions(
            Path.GetFileNameWithoutExtension(source),
            title,
            versions,
            versions[0].Result.Sections[0].Origin,
            versions[0].Result.Sections[0].Bytes.Length,
            banked: true);

        void Card(string source, string title, Func<string, AssemblyResult> assemble) =>
            Write(source, _ => title, [("Ti994A", Whole(assemble(Path.Join(roms, source))))]);

        void CardBanks(string source, string title, List<(string Variant, AssemblyResult Result)> versions, int bankSize) =>
            Banks(title, versions, Ti99SdkModules.BanksOf(source, versions[0].Result.Sections[0].Bytes.Length, bankSize));

        void Banks(
            string title,
            List<(string Variant, AssemblyResult Result)> versions,
            (string Name, int First, int Size, int Origin)[] banks)
        {
            foreach ((string name, int first, int size, int origin) in banks)
            {
                string number = name[^1..];
                writer.WriteVersions(
                    name,
                    variants => $"{title}{Year(variants)}, bank {number}",
                    versions.Select(version => (version.Variant, version.Result.Part(first, size, origin))),
                    origin,
                    size,
                    banked: true);
            }
        }

        static string Year(string[] variants) => variants[0].StartsWith("CorComp", StringComparison.Ordinal)
            ? $" of {string.Join(" and ", variants.Select(variant => variant["CorComp".Length..]))}"
            : "";
    }
}
