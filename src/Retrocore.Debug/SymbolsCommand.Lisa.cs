// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The symbol file of the Lisa's boot ROM.
internal static partial class SymbolsCommand
{
    private static void WriteLisa(string folder)
    {
        string roms = LisaDebugTarget.SourceFolder(directory: null);
        AssemblyResult rom = LisaDebugTarget.AssembleBootRom(Path.Join(roms, "BootRom.asm"));
        new SymbolFileWriter(folder, roms).Write(
            "Lisa 2's boot ROM, revision H",
            rom,
            rom.Sections[0].Origin,
            rom.Sections[0].Bytes.Length,
            $"BootRom.{LisaDebugTarget.Symbols.Variants[0]}.asm");
    }
}
