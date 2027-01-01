// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The symbol file of the Apple III's boot ROM. What a SOS disk loads is no ROM's.
internal static partial class SymbolsCommand
{
    private static void WriteApple3(string folder)
    {
        string roms = Apple3SdkModules.Directory(directory: null);
        AssemblyResult bootRom = Apple3SdkModules.AssembleBootRom(Path.Join(roms, Apple3SdkModules.BootRomSource));
        new SymbolFileWriter(folder, roms)
        {
            Shared = ["Apple3Equates.asm"],
            Include = ("Apple3Equates.asm", "../Apple3Equates.asm"),
            HasLineComments = true,
            HasIndexBases = true,

            // The denibblizing table's start less its first index, which is an instruction's address.
            Elsewhere = ["DNIBL"],
            Historical = IndexedLocations(["ADR", "CSSTV", "PCH", "ROWTEMP", "SCRNLOC"], bootRom),

            // The copyright notice, mostly behind the VIAs, in which dumps differ.
            HasGaps = true,
            OtherGaps = [(0xFFC0, 0xFFEF)]
        }.Write(
            "Apple III's boot ROM",
            bootRom,
            Apple3SdkModules.BootRomOrigin,
            Apple3SdkModules.BootRomSize,
            "BootRom.Apple3.asm");
    }
}
