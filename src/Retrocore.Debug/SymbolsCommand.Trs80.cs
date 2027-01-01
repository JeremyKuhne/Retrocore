// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Debug;

// The TRS-80s', the Model 100's and the Kaypros' ROMs.
internal static partial class SymbolsCommand
{
    private static void WriteTrs80(string folder)
    {
        string roms = Trs80SdkModules.RomDirectory;
        Write(
            "Level1",
            variants => $"TRS-80 Model {(variants is ["Level1Model1"] ? "I" : "III")}'s Level I ROM",
            [("Level1Model1", path => Trs80SdkModules.AssembleLevel1(path)), ("Level1Model3", path => Trs80SdkModules.AssembleLevel1(path, 3))],
            Trs80SdkModules.Level1Size);

        Write(
            "Level2",
            variants => $"TRS-80 Model I's Level II ROM, version {(variants is ["Level2Rom12"] ? "1.2" : "1.3")}",
            [
                ("Level2Rom12", path => Trs80SdkModules.AssembleLevel2(path, 12)),
                ("Level2Rom13", path => Trs80SdkModules.AssembleLevel2(path, 13))
            ],
            Trs80SdkModules.Level2Size);

        // The Model III's two ROM Cs have the same names, so its second has no variant of its own.
        Write(
            "Model3",
            variants => $"TRS-80 Model {(variants[0] == "Model4Rom" ? "4" : "III")}'s ROM",
            [
                ("Model3RomC", path => Trs80SdkModules.AssembleModel3(path, 3)),
                ("Model3RomB", path => Trs80SdkModules.AssembleModel3(path, 3, 'B')),
                ("Model4Rom", path => Trs80SdkModules.AssembleModel3(path, 4))
            ],
            Trs80SdkModules.Model3Size);

        Write(
            "Model4PBoot",
            _ => "TRS-80 Model 4P's boot ROM",
            [("Model4PRom", Trs80SdkModules.AssembleModel4PBoot)],
            Trs80SdkModules.Model4PBootSize);

        Write(
            "Model2Boot",
            variants => $"TRS-80 Model II's boot ROM, version {variants[0]["Model2RomV".Length..]}",
            [
                .. Trs80SdkModules.Model2BootVersions.Select(version => (
                    Trs80SdkModules.Model2BootVariant(version.Version, version.Fill11Be),
                    (Func<string, AssemblyResult>)(path => Trs80SdkModules.AssembleModel2Boot(path, version.Version, version.Fill11Be))))
            ],
            Trs80SdkModules.Model2BootSize);

        void Write(string part, Func<string[], string> title, (string Variant, Func<string, AssemblyResult> Assemble)[] versions, int size)
        {
            (string Variant, AssemblyResult Result)[] built =
                [.. versions.Select(version => (version.Variant, version.Assemble(Path.Join(roms, $"{part}.asm"))))];

            // The Model II's ROM has a disk's first sectors, its stacks and the RAM that it tests between $0E00 and $8000, and
            // the screen at the end of memory. The others have the disk controller, the keyboard and the screen from $37E0, and then the system's RAM,
            // up to the least memory BASIC takes. The Model 4P also has a Model III's jump table at $3000.
            (int First, int Last)[] ranges = part switch
            {
                "Model2Boot" => [(0x0E00, 0x8000), (0xF800, 0xFFFE)],
                "Model4PBoot" => [(0x3000, 0x3000), (0x37E0, 0x4514)],
                _ => [(0x37E0, 0x4514)]
            };

            new SymbolFileWriter(folder, roms)
            {
                Historical = Locations(built.Select(version => version.Result), ranges)
            }.WriteVersions(part, title, built, origin: 0, size, banked: true);
        }
    }

    // The constants in ranges of addresses outside the ROM. These sources name them all in capitals, and many are only put in
    // a register, which doesn't tell them from numbers.
    private static string[] Locations(IEnumerable<AssemblyResult> results, params (int First, int Last)[] ranges) =>
    [
        .. results.SelectMany(result => result.SymbolDefinitions)
            .Where(symbol => symbol.IsConstant && ranges.Any(range => symbol.Value >= range.First && symbol.Value <= range.Last))
            .Select(symbol => symbol.Name)
            .Distinct()
    ];

    private static void WriteModel100(string folder)
    {
        string roms = Trs80Model100SdkModules.RomDirectory;
        string source = Path.Join(roms, Trs80Model100SdkModules.Source);
        (string Variant, AssemblyResult Result)[] versions =
        [
            ("Model100Rom", Trs80Model100SdkModules.Assemble(source, Trs80Model100Variant.Model100)),
            ("Tandy102Rom", Trs80Model100SdkModules.Assemble(source, Trs80Model100Variant.Tandy102))
        ];

        // The system's RAM and the LCD's are from $E000. The last addresses are the interrupt and restart hooks' end, and
        // $FFFF is a number.
        new SymbolFileWriter(folder, roms)
        {
            Historical = Locations(versions.Select(version => version.Result), (0xE000, 0xFFFE))
        }.WriteVersions(
            "Model100",
            variants => variants is ["Tandy102Rom"] ? "Tandy 102's ROM" : "TRS-80 Model 100's ROM",
            versions,
            origin: 0,
            Trs80Model100Roms.RomSize,
            banked: true);
    }

    private static void WriteKaypro(string folder)
    {
        string roms = KayproSdkModules.RomDirectory;
        foreach ((string variant, KayproModel model, string name) in ((string, KayproModel, string)[])
            [("KayproIIRom", KayproModel.KayproII, "Kaypro II"), ("Kaypro4Rom", KayproModel.Kaypro4, "Kaypro 4")])
        {
            AssemblyResult rom = KayproSdkModules.AssembleMonitor(Path.Join(roms, KayproSdkModules.MonitorSource), model);

            // The screen and its end, and the boot record and the disk's tables and buffers at the top of RAM.
            new SymbolFileWriter(folder, roms)
            {
                Historical = Locations([rom], (0x3000, 0x3C00), (0xFA00, 0xFFFE))
            }.Write(
                $"{name}'s monitor ROM",
                rom,
                origin: 0,
                KayproRoms.MonitorSizeOf(model),
                $"Kaypro2.{variant}.asm",
                banked: true);
        }
    }
}
