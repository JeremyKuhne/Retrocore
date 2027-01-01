// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Acorn;

namespace Retrocore.Debug;

// The symbol files of the BBC Micro's MOS, BASIC and DNFS.
internal static partial class SymbolsCommand
{
    // Locations that BASIC and DNFS use only as numbers, or that are made from others.
    private static readonly string[] s_bbcLocations =
    [
        "FP_A", "FP_B", "OPERAND", "DFS_INFO_BLOCK", "ECONET_MACHINE_TYPE_BYTES", "ECONET_SCOUT", "KEY_TABLE",
        "OS_COMMAND_WORKSPACE"
    ];

    private static void WriteBbc(string folder)
    {
        string roms = BbcSdkModules.SdkDirectory(directory: null);
        AssemblyResult mos = BbcSdkModules.AssembleMos(roms);
        AssemblyResult basic = BbcSdkModules.AssembleBasic(roms);
        AssemblyResult dnfs = BbcSdkModules.AssembleDnfs(roms);
        SymbolFileWriter writer = new(folder, roms)
        {
            // The project header includes these two, so they are there without the ROMs' sources.
            Shared = ["MosEquates.asm", "ascii.inc"],
            Entries = [("MosEntries.asm", "Mos")],
            Include = ("MosEquates.asm", "../MosEquates.asm"),

            // It is in the 1 MHz bus's memory, which covers the ROM.
            Elsewhere = ["JIM_VECTOR"],
            HasIndexBases = true,
            HasLineComments = true,
            Keep = [.. BbcSdkModules.BasicNames, .. BbcSdkModules.InputNames],

            // LIST_DEFAULT_END is a line number.
            Historical = [.. IndexedLocations(s_bbcLocations, mos, basic, dnfs).Except(["LIST_DEFAULT_END"])]
        };

        writer.Write("BBC Micro's MOS 1.20", mos, BbcSdkModules.MosOrigin, BbcRoms.RomSize, "Mos.Bbc.asm");
        writer.Write("BBC Micro's BASIC II", basic, BbcSdkModules.PagedOrigin, BbcRoms.RomSize, "BbcBasic.Bbc.asm");
        writer.Write("BBC Micro's DNFS 1.20", dnfs, BbcSdkModules.PagedOrigin, BbcRoms.RomSize, "Dnfs.Bbc.asm");
    }
}
