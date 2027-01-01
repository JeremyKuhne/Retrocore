// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The symbol files of the Apple-1's Monitor, cassette interface and BASIC.
internal static partial class SymbolsCommand
{
    private static void WriteApple1(string folder)
    {
        const int PromSize = 0x100;
        string roms = Apple1SdkModules.SdkDirectory(directory: null);
        AssemblyResult basic = Apple1SdkModules.AssembleBasic(Apple1SdkModules.BasicPath(roms));
        SymbolFileWriter writer = new(folder, roms)
        {
            HasLineComments = true,
            Keep = Apple1SdkModules.BasicNames,
            // The Monitor's vectors alone name its two handlers.
            Historical = [.. IndexedLocations(basic), "NMI_HANDLER", "IRQ_HANDLER"]
        };

        writer.Write(
            "Apple-1's Monitor",
            Apple1SdkModules.AssembleMonitor(Path.Join(roms, "WozMonitor.asm")),
            Apple1SdkModules.MonitorOrigin,
            PromSize,
            "WozMonitor.Apple1.asm");

        writer.Write(
            "Apple Cassette Interface's PROM",
            Apple1SdkModules.AssembleCassette(Path.Join(roms, "Aci.asm")),
            Apple1SdkModules.CassetteOrigin,
            PromSize,
            "Aci.Apple1.asm");

        writer.Write(
            "Apple-1's BASIC",
            basic,
            Apple1SdkModules.BasicOrigin,
            Apple1SdkModules.BasicSize,
            "Basic.Apple1.asm");
    }
}
