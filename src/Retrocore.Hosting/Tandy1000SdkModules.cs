// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the Tandy 1000's and the 1000 SX's ROMs, byte-identical to them: the BIOS, in its two
///  versions, and the video array's characters.
/// </summary>
internal static class Tandy1000SdkModules
{
    private const string FolderOfSymbols = "Symbols";

    /// <summary>
    ///  Gets the BIOS's source, which includes the others in its folder.
    /// </summary>
    internal static string BiosSource { get; } = Path.Join("Bios", "Tandy1000Bios.asm");

    /// <summary>
    ///  Gets the characters' source, which includes the others in its folder.
    /// </summary>
    internal static string CharacterSource { get; } = Path.Join("Characters", "Tandy1000Characters.asm");

    /// <summary>
    ///  The BIOS's size, the last quarter of its space.
    /// </summary>
    internal const int BiosSize = 0x4000;

    /// <summary>
    ///  The size of the characters' four sets.
    /// </summary>
    internal const int CharacterSize = 0x4000;

    /// <summary>
    ///  Gets the symbol files of the BIOS, which stand for its source where that is missing.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        FolderOfSymbols,
        ["Tandy1000Sx", "Tandy1000"],
        static directory => [Path.Join(SourceDirectory(directory), BiosSource)],
        new() { ["tandy1000"] = "Tandy1000", ["tandy1000sx"] = "Tandy1000Sx" });

    private const int BiosAddress = 0xF_C000;

    /// <summary>
    ///  Gets the SDK's Tandy 1000 ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Tandy1000");

    /// <summary>
    ///  Gets the directory that holds the sources' folders: the one given if it holds them, else its <c>Tandy1000</c>
    ///  folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, BiosSource))
            || SdkFiles.Exists(Path.Join(directory, FolderOfSymbols, "Tandy1000Bios.Tandy1000.asm"))
                ? directory
                : Path.Join(directory, "Tandy1000");
    }

    /// <summary>
    ///  Assembles the BIOS.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <param name="version">The version: 1, the Tandy 1000's 01.01.00, or 2, the 1000 SX's 01.02.00.</param>
    /// <returns>The 16K assembly at <c>$FC000</c>, byte-identical to the end of the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBios(string directory, int version) =>
        AssembleBiosAt(Path.Join(directory, BiosSource), version);

    private static AssemblyResult AssembleBiosAt(string path, int version) =>
        PcSdkModules.Assemble(path, BiosAddress, BiosSize, new() { ["VERSION"] = version });

    /// <summary>
    ///  Assembles the video array's characters.
    /// </summary>
    /// <param name="directory">The sources' directory, as <see cref="SourceDirectory"/> gives it.</param>
    /// <returns>The 16K assembly, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacters(string directory) =>
        PcSdkModules.Assemble(Path.Join(directory, CharacterSource), 0, CharacterSize, []);

    /// <summary>
    ///  Builds a model's ROMs from the SDK's sources.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The model.</param>
    /// <param name="hasCard">Whether the machine has the hard disk card.</param>
    /// <param name="hasVga">Whether the machine has a VGA.</param>
    /// <returns>The ROMs, whose BIOS has the bytes of the whole chip.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Tandy1000Roms Build(string? directory, Tandy1000Model model, bool hasCard, bool hasVga = false)
    {
        string sources = SourceDirectory(directory);
        bool isSx = model == Tandy1000Model.Tandy1000Sx;
        ReadOnlySpan<byte> bios = AssembleBios(sources, isSx ? 2 : 1).Sections[0].Bytes.Span;
        return new(
            isSx ? SxChip(bios) : Chip(bios),
            AssembleCharacters(sources).Sections[0].Bytes.Span,
            hasCard
                ? PcSdkModules.AssembleHardDisk(PcSdkModules.CardDirectory(directory, PcSdkModules.HardDiskSource)).Sections[0].Bytes.Span
                : [],
            hasVga
                ? PcSdkModules.AssembleVgaBios(PcSdkModules.CardDirectory(directory, PcSdkModules.VgaSource)).Sections[0].Bytes.Span
                : []);
    }

    /// <summary>
    ///  Adds the BIOS's source to a session's debug information when the machine runs a version that it assembles to, or its
    ///  symbol file's listing.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The last 16K of the machine's ROM.</param>
    internal static void Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        RomPart part = new(
            Symbols,
            SourceDirectory(directory),
            BiosSource,
            Path.GetFileNameWithoutExtension(BiosSource),
            bios.ToArray(),
            BiosAddress,
            "I8086");

        part.Add(debug, Tandy1000MemoryArea.Rom, path => AssembleBiosAt(path, 2), path => AssembleBiosAt(path, 1));
    }

    // The 1000's chip of 64K has the BIOS at the end of each half, and nothing before it.
    private static byte[] Chip(ReadOnlySpan<byte> bios)
    {
        byte[] chip = new byte[Tandy1000Roms.BiosSpace];
        chip.AsSpan().Fill(0xFF);
        bios.CopyTo(chip.AsSpan(BiosSize));
        bios.CopyTo(chip.AsSpan(3 * BiosSize));
        return chip;
    }

    // The SX's of 32K has it at its end. Nothing reads what fills the first half.
    private static byte[] SxChip(ReadOnlySpan<byte> bios)
    {
        byte[] chip = new byte[Tandy1000Roms.BiosSpace / 2];
        chip.AsSpan().Fill(0xC0);
        chip[0] = 0xD8;
        chip[1] = 0xD8;
        bios.CopyTo(chip.AsSpan(BiosSize));
        return chip;
    }
}
