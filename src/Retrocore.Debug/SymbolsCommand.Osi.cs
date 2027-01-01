// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Osi;

namespace Retrocore.Debug;

// The symbol files of the OSI Model 400's PROMs.
internal static partial class SymbolsCommand
{
    private static void WriteOsi(string folder)
    {
        string roms = Osi400SdkModules.SdkDirectory(directory: null);
        SymbolFileWriter writer = new(folder, roms) { HasLineComments = true };
        Write(Osi400SdkModules.Monitor65ASource, "65A serial monitor", Osi400SdkModules.Assemble65A, Osi400SdkModules.PromOrigin, "Osi65A");
        Write(Osi400SdkModules.BootSource, "H/D/M boot PROM", Osi400SdkModules.AssembleBoot, Osi400SdkModules.SecondPromOrigin, "Osi65A");
        Write(
            Osi400SdkModules.Monitor68ASource,
            "68A 8K serial monitor",
            static path => Osi400SdkModules.Assemble68A(path, 0xFE),
            Osi400SdkModules.PromOrigin,
            "Osi68A");

        Write(
            Osi400SdkModules.Monitor68ASource,
            "68A2 serial monitor",
            static path => Osi400SdkModules.Assemble68A(path, 0xFF),
            Osi400SdkModules.SecondPromOrigin,
            "Osi68A2");

        void Write(string source, string title, Func<string, AssemblyResult> assemble, int origin, string variant) => writer.Write(
            $"OSI Model 400's {title}",
            assemble(Path.Join(roms, source)),
            origin,
            Osi400Roms.PromSize,
            $"{Path.GetFileNameWithoutExtension(source)}.{variant}.asm");
    }
}
