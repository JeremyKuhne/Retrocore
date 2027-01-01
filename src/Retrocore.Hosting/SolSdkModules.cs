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
        if (SdkFiles.Exists(Path.Join(directory, SolosSource))) { return directory; }

        string sol = Path.Join(directory, "Sol");
        if (SdkFiles.Exists(Path.Join(sol, SolosSource))) { return sol; }

        string romsSol = Path.Join(directory, "Roms", "Sol");
        return SdkFiles.Exists(Path.Join(romsSol, SolosSource)) ? romsSol : sol;
    }

    /// <summary>
    ///  Assembles <see cref="SolosSource"/> for the 2 KB personality module window at <c>$C000</c>.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <returns>The 2 KB SOLOS assembly result.</returns>
    /// <exception cref="InvalidDataException">The source has assembly errors.</exception>
    internal static AssemblyResult AssembleSolos(string? directory = null)
    {
        string full = Path.GetFullPath(Path.Join(SourceDirectory(directory), SolosSource));
        AssemblyOptions options = new(I8080Isa.Name, SolBus.PersonalityBase, SolBus.PersonalitySize)
        {
            SourceResolver = new SdkSourceResolver()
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
        string source = Path.Join(SourceDirectory(directory), SolosSource);
        if (personality.Length != SolBus.PersonalitySize || !SdkFiles.Exists(source))
        {
            return false;
        }

        AssemblyResult result = AssembleSolos(directory);
        if (!result.Sections[0].Bytes.Span.SequenceEqual(personality))
        {
            return false;
        }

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
        AddNorthStar(
            debug,
            directory,
            card,
            AltairSdkModules.NorthStarSource,
            NorthStarController.BootAddress,
            AltairSdkModules.AssembleNorthStar);

    /// <summary>
    ///  Adds North Star MDS-A-D boot PROM symbols and source lines to <paramref name="debug"/> when
    ///  <see cref="AltairSdkModules.NorthStarDoubleDensitySource"/> exists and assembles byte-identically to the
    ///  card's PROM.
    /// </summary>
    /// <param name="debug">The debug info receiving the module.</param>
    /// <param name="directory">The SDK ROM directory, or <see langword="null"/> for the one beside the host.</param>
    /// <param name="card">The fitted North Star double-density controller.</param>
    /// <returns><see langword="true"/> when the module matched and was added.</returns>
    internal static bool AddNorthStar(DebugInfo debug, string? directory, NorthStarDoubleDensityController card) =>
        AddNorthStar(
            debug,
            directory,
            card,
            AltairSdkModules.NorthStarDoubleDensitySource,
            NorthStarDoubleDensityController.BootAddress,
            AltairSdkModules.AssembleNorthStarDoubleDensity);

    private static bool AddNorthStar(
        DebugInfo debug,
        string? directory,
        IS100Card card,
        string source,
        int start,
        Func<string?, AssemblyResult> assemble)
    {
        if (!SdkFiles.Exists(AltairSdkModules.SourceIn(directory, source)))
        {
            return false;
        }

        AssemblyResult assembly = assemble(directory);
        ReadOnlySpan<byte> bytes = assembly.Sections[0].Bytes.Span;
        for (int offset = 0; offset < bytes.Length; offset++)
        {
            if (card.Peek((ushort)(start + offset)) != bytes[offset])
            {
                return false;
            }
        }

        debug.Add(new SourceMapModule(assembly, SolMemoryArea.CardRom, range: (start, start + bytes.Length - 1)));
        return true;
    }
}
