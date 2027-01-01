// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Zx81;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ZX80's ROM and for the ZX81's and the Timex Sinclair 1000's and 1500's, byte-identical
///  to them.
/// </summary>
internal static class Zx81SdkModules
{
    /// <summary>
    ///  Gets the 8K ROM's source's file name.
    /// </summary>
    internal const string Source = "Zx81.asm";

    /// <summary>
    ///  Gets the file name of the source of the ZX80's 4K ROM, in its folder in the ZX81's.
    /// </summary>
    internal const string Zx80Source = "Zx80/Zx80.asm";

    /// <summary>
    ///  Gets the count of the 8K ROM's versions, which the source numbers from 1.
    /// </summary>
    internal const int Versions = 4;

    /// <summary>
    ///  Gets the symbol files of the ZX81's ROM, by version, and the ZX80's.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        [.. Enumerable.Range(1, Versions).Select(SymbolVariant), Zx80Variant],
        static directory =>
        [
            Path.Join(SourceDirectory(directory), Source),
            Path.Join(SourceDirectory(directory), Zx80Source)
        ],
        new()
        {
            // The ZX81's version 3 has version 2's names, and its file.
            ["zx81"] = SymbolVariant(2),
            ["ts1000"] = SymbolVariant(2),
            ["ts1500"] = SymbolVariant(4),
            ["zx80"] = Zx80Variant
        });

    /// <summary>
    ///  Gets the name that the ZX80's ROM's symbol file has for its variant.
    /// </summary>
    internal const string Zx80Variant = "Zx80Rom";

    /// <summary>
    ///  Gets the name that the symbol file of a version of the ZX81's ROM has for it.
    /// </summary>
    /// <param name="version">The source's <c>VERSION</c>.</param>
    /// <returns>The name.</returns>
    internal static string SymbolVariant(int version) => FormattableString.Invariant($"Zx81V{version}");

    /// <summary>
    ///  Gets the SDK's ZX81 ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Zx81");

    /// <summary>
    ///  Gets the version of the 8K ROM that a model has, as the source numbers them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The version, or null for a ZX80, whose ROM is another.</returns>
    internal static int? Version(Zx81Model model) => model switch
    {
        Zx81Model.Zx81 => 3,
        Zx81Model.Ts1000 => 2,
        Zx81Model.Ts1500 => 4,
        _ => null
    };

    /// <summary>
    ///  Gets the directory that holds the ZX81's sources: the one given if it holds them or their symbol
    ///  files, else its <c>Zx81</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, Source)) || SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder))
            ? directory
            : Path.Join(directory, "Zx81");
    }

    /// <summary>
    ///  Assembles a version of the 8K ROM.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="version">The version, from 1 to <see cref="Versions"/>.</param>
    /// <returns>The 8K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, int version)
    {
        string full = Path.GetFullPath(path);
        return AssembleFile(full, new("Z80", origin: 0, Zx81Roms.Zx81Size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = new Dictionary<string, long> { ["VERSION"] = version }
        });
    }

    /// <summary>
    ///  Assembles the ZX80's ROM.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <returns>The 4K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleZx80(string path) =>
        AssembleFile(
            Path.GetFullPath(path),
            new("Z80", origin: 0, Zx81Roms.Zx80Size)
            {
                SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(path))
            });

    private static AssemblyResult AssembleFile(string full, AssemblyOptions options)
    {
        AssemblyResult result = SourceBuild.AssembleForMachine(new(SdkFiles.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds a version of the 8K ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The version.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static Zx81Roms Build(string? directory, int version) =>
        new(Assemble(Path.Join(SourceDirectory(directory), Source), version).Sections[0].Bytes.Span);

    /// <summary>
    ///  Builds a model's ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The model.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static Zx81Roms Build(string? directory, Zx81Model model) => Version(model) is { } version
        ? Build(directory, version)
        : new(AssembleZx80(Path.Join(SourceDirectory(directory), Zx80Source)).Sections[0].Bytes.Span);

    /// <summary>
    ///  Adds the names and lines of the machine's ROM to a session's debug information, from the user's source, the SDK's or
    ///  a listing (<see cref="SdkRomPart"/>).
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="machine">The machine.</param>
    internal static void Add(DebugInfo debug, string? directory, Zx81Machine machine)
    {
        string folder = SourceDirectory(directory);
        ReadOnlySpan<byte> rom = machine.Bus.Rom;

        // The model's own first, then the others: a ZX81's dump can be any of them.
        int own = Version(machine.Model) ?? Versions;
        int[] versions = [.. Enumerable.Range(1, Versions).OrderBy(version => version != own)];
        AssemblyResult? result = rom.Length == Zx81Roms.Zx80Size
            ? SdkRomPart.Find(debug, Symbols, folder, Zx80Source, AssembleZx80, Zx81MemoryArea.Rom, rom)
            : SdkRomPart.Find(debug, Symbols, folder, Source, versions, Assemble, Zx81MemoryArea.Rom, rom);

        if (result is not null) { debug.Add(new SourceMapModule(result, Zx81MemoryArea.Rom)); }
    }
}
