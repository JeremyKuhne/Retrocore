// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the Sol's SOLOS 1.3 personality module ROM (<c>$C000</c>–<c>$C7FF</c>).
/// </summary>
internal static class SolSdkModules
{
    /// <summary>
    ///  The root source file name of SOLOS 1.3.
    /// </summary>
    internal const string SolosSource = "Solos.asm";

    /// <summary>
    ///  Gets the symbol file of SOLOS.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["SolosRom"],
        static directory => [Path.Join(SourceDirectory(directory), SolosSource)],
        new() { ["sol20"] = "SolosRom", ["sol10"] = "SolosRom" });

    /// <summary>
    ///  Gets the SDK's Sol ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Sol");

    /// <summary>
    ///  Gets the directory that holds <see cref="SolosSource"/>: accepts <c>&lt;sdk&gt;</c>, <c>&lt;sdk&gt;/Roms</c>,
    ///  <c>&lt;sdk&gt;/Roms/Sol</c>, or a folder holding <see cref="SolosSource"/> directly.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <returns>The source directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        if (Holds(directory)) { return directory; }

        string sol = Path.Join(directory, "Sol");
        if (Holds(sol)) { return sol; }

        string romsSol = Path.Join(directory, "Roms", "Sol");
        return Holds(romsSol) ? romsSol : sol;

        static bool Holds(string folder) =>
            SdkFiles.Exists(Path.Join(folder, SolosSource)) || SdkFiles.DirectoryExists(Path.Join(folder, Symbols.Folder));
    }

    /// <summary>
    ///  Assembles <see cref="SolosSource"/> for the 2 KB personality module window at <c>$C000</c>.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <returns>The 2 KB SOLOS assembly result.</returns>
    /// <exception cref="InvalidDataException">The source has assembly errors.</exception>
    internal static AssemblyResult AssembleSolos(string? directory = null) =>
        Assemble(Path.Join(SourceDirectory(directory), SolosSource));

    private static AssemblyResult Assemble(string path)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(I8080Isa.Name, SolBus.PersonalityBase, SolBus.PersonalitySize)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full))
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(SdkFiles.ReadAllText(full), full),
            options);

        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Adds SOLOS symbols, source lines, and equates to <paramref name="debug"/> when <see cref="SolosSource"/>
    ///  exists and assembles byte-identically to <paramref name="personality"/>.
    /// </summary>
    /// <param name="debug">The debug info receiving the module.</param>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <param name="personality">The fitted personality module ROM bytes.</param>
    /// <returns><see langword="true"/> when the module matched and was added.</returns>
    internal static bool Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> personality)
    {
        if (personality.Length != SolBus.PersonalitySize) { return false; }
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            SourceDirectory(directory),
            SolosSource,
            Assemble,
            SolMemoryArea.PersonalityRom,
            personality,
            SolBus.PersonalityBase,
            I8080Isa.Name);

        if (result is null) { return false; }
        debug.Add(new SourceMapModule(result, SolMemoryArea.PersonalityRom, equates: I8080Isa.Description));
        return true;
    }

    /// <summary>
    ///  Adds North Star MDS-A boot PROM symbols and source lines to <paramref name="debug"/> when
    ///  <see cref="AltairSdkModules.NorthStarSource"/> exists and assembles byte-identically to the card's PROM.
    /// </summary>
    /// <param name="debug">The debug info receiving the module.</param>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <param name="card">The fitted North Star controller.</param>
    /// <returns><see langword="true"/> when the module matched and was added.</returns>
    internal static bool AddNorthStar(DebugInfo debug, string? directory, NorthStarController card) =>
        Add(debug, AltairSdkModules.FindNorthStar(debug, directory, card, SolMemoryArea.CardRom), NorthStarController.BootAddress);

    /// <summary>
    ///  Adds North Star MDS-A-D boot PROM symbols and source lines to <paramref name="debug"/> when
    ///  <see cref="AltairSdkModules.NorthStarDoubleDensitySource"/> exists and assembles byte-identically to the
    ///  card's PROM.
    /// </summary>
    /// <param name="debug">The debug info receiving the module.</param>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <param name="card">The fitted North Star double-density controller.</param>
    /// <returns><see langword="true"/> when the module matched and was added.</returns>
    internal static bool AddNorthStar(DebugInfo debug, string? directory, NorthStarDoubleDensityController card) => Add(
        debug,
        AltairSdkModules.FindNorthStar(debug, directory, card, SolMemoryArea.CardRom),
        NorthStarDoubleDensityController.BootAddress);

    private static bool Add(DebugInfo debug, AssemblyResult? prom, int start)
    {
        if (prom is null) { return false; }
        debug.Add(new SourceMapModule(
            prom,
            SolMemoryArea.CardRom,
            range: (start, start + prom.Sections[0].Bytes.Length - 1)));

        return true;
    }
}
