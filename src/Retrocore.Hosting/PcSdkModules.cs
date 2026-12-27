// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the IBM PC's ROMs, byte-identical to them: the BIOS, in its three versions, the display
///  adapters' characters, and the Enhanced Graphics Adapter's BIOS.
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
    ///  Gets the source of the Enhanced Graphics Adapter's BIOS, which includes the others in its folder, and
    ///  the shapes that it shares with the PC's BIOS and the characters' ROM.
    /// </summary>
    internal static string EgaSource { get; } = Path.Join("Ega", "EgaBios.asm");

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
    ///  Assembles the Enhanced Graphics Adapter's BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>
    ///  The 16K assembly at <c>$C0000</c>, byte-identical to the ROM in the order that the processor sees, where a dump
    ///  of the chip has the bytes backwards.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleEgaBios(string directory) =>
        Assemble(Path.Join(directory, EgaSource), (int)Ega.BiosAddress, PcRoms.EgaBiosSize, []);

    /// <summary>
    ///  Builds the ROMs of an IBM PC without Cassette BASIC from the SDK's sources, with those of its display adapter.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="adapter">
    ///  The display adapter: an enhanced graphics adapter has its BIOS, and the others have the characters.
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static PcRoms Build(string? directory, PcAdapter adapter = PcAdapter.Cga)
    {
        string sources = SourceDirectory(directory);
        ReadOnlySpan<byte> bios = AssembleBios(sources).Sections[0].Bytes.Span;
        return adapter == PcAdapter.Ega
            ? new(bios, [], [], AssembleEgaBios(sources).Sections[0].Bytes.Span)
            : new(bios, [], AssembleCharacters(sources).Sections[0].Bytes.Span);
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

    /// <summary>
    ///  Adds the source of the Enhanced Graphics Adapter's BIOS to a session's debug information when the adapter has it.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The adapter's BIOS, in the order that the processor sees.</param>
    internal static void AddEga(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string sources = SourceDirectory(directory);
        if (!File.Exists(Path.Join(sources, EgaSource))) { return; }
        AssemblyResult result = AssembleEgaBios(sources);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, PcMemoryArea.AdapterRom));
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
