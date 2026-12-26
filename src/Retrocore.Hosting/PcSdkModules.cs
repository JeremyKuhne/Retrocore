// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the IBM PC's ROMs, byte-identical to them: the BIOS, in its three versions, and the
///  display adapters' characters.
/// </summary>
internal static class PcSdkModules
{
    /// <summary>
    ///  Gets the BIOS's source, which includes the others in its folder.
    /// </summary>
    internal static string BiosSource { get; } = Path.Join("Bios", "PcBios.asm");

    /// <summary>
    ///  Gets the characters' source, which includes the others in its folder.
    /// </summary>
    internal static string CharacterSource { get; } = Path.Join("Characters", "CharacterRom.asm");

    /// <summary>
    ///  The newest version of the BIOS, of October 27, 1982, which a launch without dumps runs. Version 1 is the one of
    ///  April 24, 1981, and 2 that of October 19, 1981.
    /// </summary>
    internal const int NewestBios = 3;

    private const int BiosAddress = 0xF_E000;

    /// <summary>
    ///  Gets the SDK's IBM PC ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Pc");

    /// <summary>
    ///  Gets the directory that holds the sources' folders: the one given if it holds them, else its <c>Pc</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, BiosSource)) ? directory : Path.Join(directory, "Pc");
    }

    /// <summary>
    ///  Assembles the BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version, 1 to 3.</param>
    /// <returns>The 8K assembly at <c>$FE000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBios(string directory, int version = NewestBios) =>
        Assemble(Path.Join(directory, BiosSource), BiosAddress, PcRoms.BiosSize, new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the character generator of the color/graphics and the monochrome adapter.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 8K assembly, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacters(string directory) =>
        Assemble(Path.Join(directory, CharacterSource), 0, PcRoms.CharacterSize, []);

    /// <summary>
    ///  Builds the ROMs of an IBM PC without Cassette BASIC, with the characters of a color/graphics or a monochrome
    ///  adapter, from the SDK's sources.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static PcRoms Build(string? directory)
    {
        string sources = SourceDirectory(directory);
        return new(
            AssembleBios(sources).Sections[0].Bytes.Span,
            [],
            AssembleCharacters(sources).Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Adds the BIOS's source to a session's debug information when the machine runs a version that it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The BIOS the machine runs.</param>
    internal static void Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        if (!File.Exists(Path.Join(sources, BiosSource))) { return; }
        for (int version = NewestBios; version > 0; version--)
        {
            AssemblyResult result = AssembleBios(sources, version);
            if (!result.Sections[0].Bytes.Span.SequenceEqual(bios)) { continue; }
            debug.Add(new SourceMapModule(result, PcMemoryArea.Rom));
            return;
        }
    }

    private static AssemblyResult Assemble(string path, int origin, int size, Dictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("I8086", origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options, cacheImage: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
