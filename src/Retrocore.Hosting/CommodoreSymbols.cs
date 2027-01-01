// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  The symbol files of the Commodore machines' ROMs and their drives', and how a debug target finds a part's names.
/// </summary>
internal static class CommodoreSymbols
{
    /// <summary>
    ///  The CPU of every part but the 128's Z80 BIOS. The 8502, the 6510 and the 6504 have its instructions.
    /// </summary>
    internal const string Mos6502 = nameof(ProcessorVariant.Mos6502);

    private const string Folder = "Symbols";

    /// <summary>
    ///  Gets the 64's set, a variant for each revision of the kernal chip.
    /// </summary>
    internal static RomSymbolSet C64 { get; } = new(
        Folder,
        ["C64R3", "C64R2", "C64R1"],
        static directory => In(C64DebugTarget.SdkDirectory(directory), "Basic.asm", "Kernal.asm"),
        new() { ["c64"] = "C64R3" })
    {
        // The second revision's BASIC is in the third's file.
        Nearness = static (other, variant) => other == "C64R3" ? 1 : 2
    };

    /// <summary>
    ///  Gets the VIC-20's set, a variant for each video standard.
    /// </summary>
    internal static RomSymbolSet Vic20 { get; } = new(
        Folder,
        ["Vic20Ntsc", "Vic20Pal"],
        static directory => In(Vic20DebugTarget.SdkDirectory(directory), "Basic.asm", "Kernal.asm"),
        new() { ["vic20"] = "Vic20Ntsc" });

    /// <summary>
    ///  Gets the PET's set, a variant for each BASIC, with those of the original chips and of the business keyboard.
    /// </summary>
    internal static RomSymbolSet Pet { get; } = new(
        Folder,
        ["Pet1", "Pet1Original", "Pet2", "Pet4", "Pet4Original", "Pet4Business"],
        static directory =>
        [
            .. from version in (int[])[1, 2, 4]
               from source in In(
                   PetDebugTarget.SdkDirectory(directory),
                   Path.Join("Basic", $"Basic{version}.asm"),
                   Path.Join($"Basic{version}", $"Editor{version}.asm"),
                   Path.Join($"Basic{version}", $"Kernal{version}.asm"))
               select source
        ],
        new()
        {
            ["pet2001"] = "Pet1",
            ["pet2001-basic2"] = "Pet2",
            ["pet4032"] = "Pet4",
            ["pet4032-business"] = "Pet4Business"
        })
    {
        // The machines with the original chips or the business keyboard have the rest of their parts in the plain files.
        Nearness = static (other, variant) => other == variant[..4] ? 1 : other[..4] == variant[..4] ? 2 : 3
    };

    /// <summary>
    ///  Gets the 128's set, a variant for each year's ROMs.
    /// </summary>
    internal static RomSymbolSet C128 { get; } = new(
        Folder,
        ["C128Year1986", "C128Year1985"],
        static directory => In(
            C128DebugTarget.SdkDirectories(directory).C128,
            "Basic7.asm",
            "MachineLanguageMonitor.asm",
            "ScreenEditor.asm",
            "Kernal.asm",
            "Z80Bios.asm"),
        new() { ["c128"] = "C128Year1986" });

    /// <summary>
    ///  Gets the set of the serial bus's drives, a variant for the newest DOS of each.
    /// </summary>
    internal static RomSymbolSet SerialDrives { get; } = new(
        Folder,
        ["Cbm1541", "Cbm1540", "Cbm1571", "Cbm1581"],
        static directory => In(DriveDirectory(directory, "Serial"), "Dos1541.asm", "Dos1571.asm", "Dos1581.asm"),
        []);

    /// <summary>
    ///  Gets the set of the IEEE-488 bus's drives, a variant for the newest DOS of each.
    /// </summary>
    internal static RomSymbolSet Ieee488Drives { get; } = new(
        Folder,
        ["Cbm4040", "Cbm2040"],
        static directory => In(DriveDirectory(directory, "Ieee488"), "Dos4040.asm", "Dos2040.asm", "Controller.asm"),
        []);

    /// <summary>
    ///  Gets every set.
    /// </summary>
    internal static RomSymbolSet[] All { get; } = [C64, Vic20, Pet, C128, SerialDrives, Ieee488Drives];

    /// <summary>
    ///  Gets the assembly of the user's own source of a part.
    /// </summary>
    /// <param name="debug">The session's modules, whose notices say that the source is in use, or why it isn't.</param>
    /// <param name="set">The machine's symbol files.</param>
    /// <param name="directory">The folder of the machine's ROM sources.</param>
    /// <param name="path">The SDK's source of the part.</param>
    /// <param name="assemble">Assembles the part from the folder that its source is in.</param>
    /// <param name="area">The memory area the ROM is in.</param>
    /// <param name="rom">The installed ROM, which the notice compares the source with.</param>
    /// <param name="origin">The address of the ROM's first byte.</param>
    /// <returns>The assembly, or null when the user has no source that assembles.</returns>
    internal static AssemblyResult? Users(
        DebugInfo debug,
        RomSymbolSet set,
        string directory,
        string path,
        Func<string, AssemblyResult> assemble,
        Enum area,
        ReadOnlyMemory<byte> rom,
        int origin)
    {
        if (!SdkFiles.IsUsers(SdkFiles.Chosen(path))) { return null; }
        AssemblyResult? found = null;
        RomParts parts = new(debug, set, directory, area, Mos6502, (rom, origin), (default, 0));
        _ = parts.Build(path, source =>
        {
            AssemblyResult result = assemble(Path.GetDirectoryName(source) ?? "");
            if (SdkFiles.IsUsers(source)) { found = result; }
            return result;
        })();

        return found;
    }

    private static string[] In(string folder, params string[] names) => [.. names.Select(name => Path.Join(folder, name))];

    // The folder of the drives' sources of a bus, from the SDK's ROM sources or the Commodore ones.
    private static string DriveDirectory(string? directory, string bus)
    {
        string root = directory ?? SdkModules.RomDirectory;
        string commodore = Path.Join(root, "Commodore", bus);
        return SdkFiles.DirectoryExists(commodore) ? commodore : Path.Join(root, bus);
    }
}
