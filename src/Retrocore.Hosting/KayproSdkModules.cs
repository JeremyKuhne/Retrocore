// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Kaypro;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the Kaypro II's and Kaypro 4's ROMs, each byte-identical to the chips: the 81-149C and
///  81-232 monitor ROMs and the 81-146A character generator; for MBASIC 5.21, byte-identical to MBASIC.COM; and for CP/M 2.2, byte-identical to
///  the system on Kaypro's disk.
/// </summary>
internal static class KayproSdkModules
{
    /// <summary>
    ///  Gets the size of the character generator.
    /// </summary>
    internal const int CharacterGeneratorSize = 0x800;

    /// <summary>
    ///  Gets the monitor ROM's source file name.
    /// </summary>
    internal const string MonitorSource = "Kaypro2.asm";

    /// <summary>
    ///  Gets the character generator's source file name.
    /// </summary>
    internal const string CharacterGeneratorSource = "Kaypro2CharacterGenerator.asm";

    /// <summary>
    ///  Gets MBASIC's source: the root of its modules, in their own folder.
    /// </summary>
    internal static readonly string MbasicSource = Path.Join("Mbasic", "Mbasic.asm");

    /// <summary>
    ///  Gets where MBASIC loads, CP/M's transient program area.
    /// </summary>
    internal const int MbasicOrigin = 0x0100;

    /// <summary>
    ///  Gets MBASIC.COM's size.
    /// </summary>
    internal const int MbasicSize = 0x5F00;

    /// <summary>
    ///  Gets the folder of CP/M's sources.
    /// </summary>
    internal const string CpmFolder = "Cpm";

    /// <summary>
    ///  Gets the symbol files of the two models' monitor ROMs.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["KayproIIRom", "Kaypro4Rom"],
        static directory => [Path.Join(SourceDirectory(directory), MonitorSource)],
        new() { ["kaypro2"] = "KayproIIRom", ["kaypro4"] = "Kaypro4Rom" });

    /// <summary>
    ///  Gets the SDK's Kaypro ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Kaypro");

    /// <summary>
    ///  Gets the directory that holds the Kaypro sources: the one given if it holds them, else its <c>Kaypro</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, MonitorSource)) || SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder))
            ? directory
            : Path.Join(directory, "Kaypro");
    }

    /// <summary>
    ///  Assembles the monitor ROM.
    /// </summary>
    /// <param name="path">The <c>Kaypro2.asm</c> source.</param>
    /// <param name="model">The model, given to the source as <c>MODEL</c>: 2 or 4.</param>
    /// <returns>The assembly, byte-identical to the Kaypro II's 2K 81-149C or the Kaypro 4's 4K 81-232.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMonitor(string path, KayproModel model = KayproModel.KayproII) => Assemble(
        path,
        KayproRoms.MonitorSizeOf(model),
        symbols: new Dictionary<string, long> { ["MODEL"] = model == KayproModel.Kaypro4 ? 4 : 2 });

    /// <summary>
    ///  Assembles the character generator.
    /// </summary>
    /// <param name="path">The <c>Kaypro2CharacterGenerator.asm</c> source.</param>
    /// <returns>The 2K assembly, byte-identical to the 81-146A chip.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacterGenerator(string path) => Assemble(path, CharacterGeneratorSize);

    /// <summary>
    ///  Assembles MBASIC.
    /// </summary>
    /// <param name="path">The <c>Mbasic/Mbasic.asm</c> source, which includes its modules.</param>
    /// <returns>The assembly, byte-identical to MBASIC.COM from <c>$0100</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMbasic(string path) => Assemble(path, MbasicSize, MbasicOrigin);

    /// <summary>
    ///  Assembles a part of the Kaypro II's CP/M 2.2.
    /// </summary>
    /// <param name="part">The part.</param>
    /// <param name="folder">The <see cref="CpmFolder"/> folder.</param>
    /// <returns>The assembly, byte-identical to the part of the system on Kaypro's disk, where it runs.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCpm(KayproCpmPart part, string folder)
    {
        (string file, int origin, int size) = part switch
        {
            KayproCpmPart.BootRecord => ("KayproBootRecord.asm", 0xFA00, 0x0080),
            KayproCpmPart.CommandProcessor => ("Ccp.asm", 0xE400, 0x0800),
            KayproCpmPart.Bdos => ("Bdos.asm", 0xEC00, 0x0E00),
            KayproCpmPart.Bios => ("KayproBios.asm", 0xFA00, 0x0200),
            _ => throw new ArgumentOutOfRangeException(nameof(part), part, "Unknown part of the Kaypro II's CP/M.")
        };

        return Assemble(Path.Join(folder, file), size, origin);
    }

    private static AssemblyResult Assemble(
        string path,
        int size,
        int origin = 0,
        IReadOnlyDictionary<string, long>? symbols = null)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols ?? new Dictionary<string, long>()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
