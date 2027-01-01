// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;

namespace Retrocore.Debug;

// The symbol files of the Color Computers' ROMs, of their clones' and of the Dragons'.
internal static partial class SymbolsCommand
{
    // The locations in capitals that the sources only take the address of.
    private static readonly string[] s_cocoLocations = ["LPTLCF", "V4A"];

    // The numbers that the sources write in four hex digits, as they do an address.
    private static readonly string[] s_cocoNumbers = ["DEBDEL", "PAGE_SIZE"];

    private static void WriteCoco(string folder)
    {
        string roms = CocoSdkModules.SdkDirectory(directory: null);
        string colorBasic = Path.Join(roms, CocoSdkModules.ColorBasicSource);
        string extendedBasic = Path.Join(roms, CocoSdkModules.ExtendedBasicSource);
        string diskBasic = Path.Join(roms, CocoSdkModules.DiskBasicSource);
        string coco3 = Path.Join(roms, CocoSdkModules.Coco3Source);
        string dragonBasic = Path.Join(roms, CocoSdkModules.DragonBasicSource);
        string dragonDos = Path.Join(roms, CocoSdkModules.DragonDosSource);

        List<(string Part, string Title, int Origin, (string Variant, AssemblyResult Result)[] Versions)> parts = [];
        Add(
            "ColorBasic",
            "Color BASIC",
            CocoSdkModules.ColorBasicOrigin,
            [
                ("Coco12", CocoSdkModules.AssembleColorBasic(colorBasic, 12)),
                ("Coco13", CocoSdkModules.AssembleColorBasic(colorBasic, 13)),
                ("Coco11", CocoSdkModules.AssembleColorBasic(colorBasic, 11)),
                ("Coco10", CocoSdkModules.AssembleColorBasic(colorBasic, 10)),
                .. from model in (CocoModel[])
                   [CocoModel.Cp400, CocoModel.Mx1600, CocoModel.Color64, CocoModel.Cd6809, CocoModel.Microsep1600]
                   select (model.ToString(), CocoSdkModules.AssembleColorBasic(colorBasic, CocoBoard.For(model).ColorBasicVersion, model)),
                ("Coco3", CocoSdkModules.AssembleCoco3Part(colorBasic, CocoSdkModules.ColorBasicOrigin)),
                ("Microsep3", CocoSdkModules.AssembleCoco3Part(colorBasic, CocoSdkModules.ColorBasicOrigin, CocoModel.Microsep3))
            ]);

        Add(
            "ExtendedBasic",
            "Extended Color BASIC",
            CocoSdkModules.ExtendedBasicOrigin,
            [
                ("Coco11", CocoSdkModules.AssembleExtendedBasic(extendedBasic, 11)),
                ("Coco10", CocoSdkModules.AssembleExtendedBasic(extendedBasic, 10)),
                .. from model in (CocoModel[])
                   [CocoModel.Cp400, CocoModel.Mx1600, CocoModel.Color64, CocoModel.Cd6809, CocoModel.Microsep1600]
                   select (
                       model.ToString(),
                       CocoSdkModules.AssembleExtendedBasic(extendedBasic, CocoBoard.For(model).ExtendedBasicVersion, model)),
                ("Coco3", CocoSdkModules.AssembleCoco3Part(extendedBasic, CocoSdkModules.ExtendedBasicOrigin)),
                ("Microsep3", CocoSdkModules.AssembleCoco3Part(extendedBasic, CocoSdkModules.ExtendedBasicOrigin, CocoModel.Microsep3))
            ]);

        Add(
            "DiskBasic",
            "Disk Extended Color BASIC",
            CocoSdkModules.DiskBasicOrigin,
            [
                ("Coco11", CocoSdkModules.AssembleDiskBasic(diskBasic, 11)),
                ("Coco10", CocoSdkModules.AssembleDiskBasic(diskBasic, 10)),
                ("Cp400", CocoSdkModules.AssembleDiskBasic(diskBasic, 11, CocoModel.Cp400)),
                ("Cd6809", CocoSdkModules.AssembleDiskBasic(diskBasic, 10, CocoModel.Cd6809))
            ]);

        Add(
            "Coco3",
            "CoCo 3's start-up and Super Extended Color BASIC",
            CocoSdkModules.Coco3Origin,
            [
                ("Coco3", CocoSdkModules.AssembleCoco3Part(coco3, CocoSdkModules.Coco3Origin)),
                ("Microsep3", CocoSdkModules.AssembleCoco3Part(coco3, CocoSdkModules.Coco3Origin, CocoModel.Microsep3))
            ]);

        Add(
            "SpanishBasic",
            "Micro-SEP 1600's Spanish BASIC",
            CocoSdkModules.SpanishBasicOrigin,
            [("Microsep1600", CocoSdkModules.AssembleSpanishBasic(Path.Join(roms, CocoSdkModules.SpanishBasicSource)))]);

        Add(
            "Rs232Pak",
            "Deluxe RS-232 Program Pak's ROM",
            CocoSdkModules.Rs232PakOrigin,
            [("CocoPak", CocoSdkModules.AssembleRs232Pak(Path.Join(roms, CocoSdkModules.Rs232PakSource)))]);

        // The Tano has the Dragon 200's.
        Add(
            "DragonBasic",
            "Dragon's BASIC",
            CocoSdkModules.DragonBasicOrigin,
            [
                ("Dragon32", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon32)),
                ("Dragon64", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon64)),
                ("Dragon200", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon200)),
                ("Dragon200E", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon200E))
            ]);

        Add(
            "DragonBasic",
            "Dragon's BASIC for the 64K mode",
            CocoSdkModules.DragonBasic64Origin,
            [
                ("Dragon64Ram", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon64, ram64K: true)),
                ("Dragon200Ram", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon200, ram64K: true)),
                ("Dragon200ERam", CocoSdkModules.AssembleDragonBasic(dragonBasic, CocoModel.Dragon200E, ram64K: true))
            ]);

        Add(
            "DragonDos",
            "Dragon's disk operating system",
            CocoSdkModules.DragonDosOrigin,
            [
                ("DragonDos10", CocoSdkModules.AssembleDragonDos(dragonDos)),
                ("SuperDosE7T", CocoSdkModules.AssembleDragonDos(dragonDos, superDos: true))
            ]);

        // A part often takes the address of a location that only another one's instructions read.
        string[] locations =
        [
            .. IndexedLocations(s_cocoLocations, parts.SelectMany(part => part.Versions).Select(version => version.Result))
                .Except(s_cocoNumbers)
        ];

        foreach ((string part, string title, int origin, (string Variant, AssemblyResult Result)[] versions) in parts)
        {
            new SymbolFileWriter(folder, roms)
            {
                HasIndexBases = true,
                HasLineComments = true,
                Keep = [.. CocoSdkModules.BasicNames, .. CocoSdkModules.CassetteNames, CocoSdkModules.UnhookedErrorName, "Work::CURSOR"],
                Historical = [.. locations]
            }.WriteVersions(part, _ => title, versions, origin, versions[0].Result.Sections[0].Bytes.Length);
        }

        void Add(string part, string title, int origin, (string Variant, AssemblyResult Result)[] versions) =>
            parts.Add((part, title, origin, versions));
    }
}
