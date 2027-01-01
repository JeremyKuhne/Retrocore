// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The symbol files of the Atari STs' ROMs: each TOS, the first machines' boot ROM and the keyboard's.
internal static partial class SymbolsCommand
{
    private static void WriteAtariST(string folder)
    {
        const string CallScope = "GemCall";
        string roms = StSdkModules.RomDirectory;
        string[] shared = ["SystemVariables.asm", "Hardware.asm"];
        SymbolFileWriter Writer(Func<AssemblySymbol, bool> leftOut) => new(folder, roms)
        {
            Shared = shared,
            Includes = [.. shared.Select(file => (file, $"../{file}"))],
            Numbered = CallScope,
            Historical = ["X1", "Y1", "X2", "Y2"],
            LeftOut = leftOut
        };

        string tos = Path.Join(roms, StSdkModules.TosSource);
        foreach (string version in StSdkModules.TosVersions)
        {
            // Up to 1.04, GEM's routines call each other by a number, which a listing finds the routine's name by.
            bool isNumbered = string.CompareOrdinal(version, "1.04") <= 0;
            WriteRom(
                Writer(symbol => symbol.IsConstant
                    && (symbol.Name.StartsWith($"{CallScope}::", StringComparison.Ordinal) ? !isNumbered : IsNoPlace(symbol))),

                "Tos",
                _ => $"Atari ST family's TOS {version}",
                [(StSdkModules.TosVariant(version), StSdkModules.AssembleTos(tos, version))]);
        }

        SymbolFileWriter writer = Writer(static _ => false);
        WriteRom(
            writer,
            "BootRom",
            _ => "first Atari ST's boot ROM",
            [(StSdkModules.BootRomVariant, StSdkModules.AssembleBootRom(Path.Join(roms, StSdkModules.BootRomSource)))]);

        WriteRom(
            writer,
            "IntelligentKeyboard",
            _ => "Atari ST's keyboard's ROM",
            [(StSdkModules.KeyboardVariant, StSdkModules.AssembleKeyboard(Path.Join(roms, StSdkModules.KeyboardSource)))]);

        // A variable that the version doesn't have is at 0, where nothing of TOS's own is. The sources take the others' addresses
        // from names in the scope At, and the numbers that the macros of the fonts' source make are the letters' dots. A
        // value that is named like a variable, and is past the CPU's memory, is four bytes of a text.
        static bool IsNoPlace(AssemblySymbol symbol) =>
            Path.GetFileName(symbol.Location?.Path) == "Tos.Fonts.asm"
                || symbol.Name.StartsWith("At::", StringComparison.Ordinal)
                || (symbol.Value is 0 or (> 0xFF_FFFF and <= int.MaxValue)
                    && symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..].Any(char.IsLower));
    }
}
