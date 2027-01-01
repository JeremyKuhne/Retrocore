// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Cpc;

namespace Retrocore.Debug;

// The symbol files of the Amstrad CPC's ROMs.
internal static partial class SymbolsCommand
{
    private static void WriteCpc(string folder)
    {
        const int Upper = 0xC000;
        Write("firmware", "Firmware", CpcSdkModules.FirmwarePath(directory: null), origin: 0, CpcSdkModules.AssembleFirmware);
        Write("Locomotive BASIC", "Basic", CpcSdkModules.BasicPath(directory: null), Upper, CpcSdkModules.AssembleBasic);
        Write("disk interface's ROM", "Amsdos", CpcSdkModules.AmsdosPath(directory: null), Upper, (path, _) => CpcSdkModules.AssembleAmsdos(path));

        void Write(string title, string part, string source, int origin, Func<string, CpcModel, AssemblyResult> assemble)
        {
            (string Variant, AssemblyResult Result)[] versions =
            [
                ("Cpc464", assemble(source, CpcModel.Cpc464)),
                ("Cpc664", assemble(source, CpcModel.Cpc664)),
                ("Cpc6128", assemble(source, CpcModel.Cpc6128))
            ];

            // The system's RAM is from $AC00, after the programs' last byte. The sources name its parts in capitals, as constants
            // are.
            new SymbolFileWriter(folder, CpcSdkModules.RomDirectory)
            {
                HasLineComments = true,

                // A routine's document has these values with no link to them.
                Keep = ["Area::STACK", "Area::HEADER"],
                Historical = Locations(versions.Select(version => version.Result), (0xABFF, 0xBFFF))
            }.WriteVersions(
                part,
                variants => $"CPC {(variants.Length == 3 ? "464's, 664's and 6128" : variants[0]["Cpc".Length..])}'s {title}",
                versions,
                origin,
                CpcRoms.RomSize,
                banked: true);
        }
    }
}
