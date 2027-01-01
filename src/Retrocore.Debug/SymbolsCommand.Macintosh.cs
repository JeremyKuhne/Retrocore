// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Debug;

// The symbol files of the Macintosh 128K's, 512K's, Plus's, SE's and Classic's ROMs.
internal static partial class SymbolsCommand
{
    private static void WriteMacintosh(string folder)
    {
        string roms = MacDebugTarget.SourceFolder(SdkModules.RomDirectory);
        string[] variables = ["LowMemory.asm", "LowMemory128KRom.asm", "LowMemory256KRom.asm"];
        SymbolFileWriter Writer((int, int)[] gaps) => new(folder, roms)
        {
            Shared = variables,
            Includes = [.. variables.Select(file => (file, $"../{file}"))],
            HasGaps = gaps.Length != 0,
            OtherGaps = gaps
        };

        string plus = Path.Join(roms, "PlusRom.asm"), early = Path.Join(roms, "Rom64K.asm"), se = Path.Join(roms, "SeRom.asm");
        SymbolFileWriter writer = Writer([]);
        WriteRom(
            writer,
            "PlusRom",
            variants => $"Macintosh Plus's ROM, revision {string.Join(" and ", variants.Select(variant => variant[^1..]))}",
            [.. from revision in (int[])[1, 2, 3] select ($"MacPlus{revision}", MacDebugTarget.AssemblePlusRom(plus, revision))]);

        WriteRom(
            writer,
            "Rom64K",
            variants => $"Macintosh {string.Join(" and ", variants.Select(variant => variant[3..]))}'s ROM",
            [.. from model in (int[])[128, 512] select ($"Mac{model}K", MacDebugTarget.AssembleRom64K(early, model))]);

        WriteRom(writer, "SeRom", _ => "Macintosh SE's ROM", [("MacSE", MacDebugTarget.AssembleSeRom(se, MacModel.MacSE))]);
        WriteRom(writer, "SeRom", _ => "Macintosh SE FDHD's ROM", [("MacSEFdhd", MacDebugTarget.AssembleSeRom(se, MacModel.MacSEFdhd))]);
        WriteRom(
            Writer(MacDebugTarget.ClassicDiskAddresses),
            "SeRom",
            _ => "Macintosh Classic's ROM but for its startup disk",
            [("MacClassic", MacDebugTarget.AssembleSeRom(se, MacModel.MacClassic))]);
    }
}
