// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the MSX's ROMs, byte-identical to them: the BIOS and MSX BASIC 1.0 of the Spectravideo
///  SVI-728 and the Yamaha CX5M and CX5MU, and the Kanji driver, FM music and characters of the Panasonic FS-A1WX and
///  FS-A1ST.
/// </summary>
internal static class MsxSdkModules
{
    /// <summary>
    ///  Gets the file name of the source of the BIOS and BASIC, which includes the others.
    /// </summary>
    internal const string Source = "Msx.asm";

    /// <summary>
    ///  Gets the file name of the source of the Panasonics' Kanji driver.
    /// </summary>
    internal const string KanjiDriverSource = "KanjiDriver.asm";

    /// <summary>
    ///  Gets the file name of the source of the Panasonics' FM music.
    /// </summary>
    internal const string MusicSource = "FmMusic.asm";

    /// <summary>
    ///  Gets the file name of the source of the Panasonics' Kanji characters.
    /// </summary>
    internal const string KanjiCharactersSource = "KanjiCharacters.asm";

    // The BIOS's byte whose bit 7 is set for 50 Hz.
    private const int VersionByte = 0x2B;

    /// <summary>
    ///  Gets the SDK's MSX ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Msx");

    /// <summary>
    ///  Gets the directory that holds the MSX's source: the one given if it holds it, else its <c>Msx</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, Source)) ? directory : Path.Join(directory, "Msx");
    }

    /// <summary>
    ///  Assembles the BIOS and BASIC.
    /// </summary>
    /// <param name="path">The <c>Msx.asm</c> source.</param>
    /// <param name="model">The computer: <see cref="HasBios"/> tells which there is a source for.</param>
    /// <param name="pal">Whether a CX5M is the PAL one, not the CX5MU; another model has one ROM for both.</param>
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, MsxModel model = MsxModel.Svi728, bool pal = false)
    {
        if (!HasBios(model))
        {
            throw new ArgumentOutOfRangeException(nameof(model), model, "The SDK has no source for that model's BIOS.");
        }

        return AssembleSource(path, "Z80", origin: 0, MsxRoms.BiosSize, ModelNumber(model, pal));
    }

    /// <summary>
    ///  Assembles the FS-A1WX's or the FS-A1ST's Kanji driver.
    /// </summary>
    /// <param name="path">The <see cref="KanjiDriverSource"/>.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 32K assembly at <c>$4000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKanjiDriver(string path, MsxModel model) =>
        AssembleSource(path, "Z80", origin: 0x4000, MsxRoms.KanjiDriverSize, ModelNumber(model, pal: false));

    /// <summary>
    ///  Assembles the FS-A1WX's or the FS-A1ST's MSX-MUSIC ROM.
    /// </summary>
    /// <param name="path">The <see cref="MusicSource"/>.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 16K assembly at <c>$4000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMusic(string path, MsxModel model) =>
        AssembleSource(path, "Z80", origin: 0x4000, MsxRoms.MusicSize, ModelNumber(model, pal: false));

    /// <summary>
    ///  Assembles the Kanji ROM, which the FS-A1WX and the FS-A1ST have in common.
    /// </summary>
    /// <param name="path">The <see cref="KanjiCharactersSource"/>.</param>
    /// <returns>The 256K assembly, byte-identical to the ROM. It is data alone.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKanjiCharacters(string path) =>
        AssembleSource(path, "I8086", origin: 0, MsxKanjiRom.Size, model: null);

    /// <summary>
    ///  Gets whether the SDK has a source for a computer's BIOS and BASIC.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <returns>Whether it has.</returns>
    internal static bool HasBios(MsxModel model) => model is MsxModel.Svi728 or MsxModel.Cx5m;

    /// <summary>
    ///  Builds the ROM of an MSX from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer, as for <see cref="Assemble"/>.</param>
    /// <param name="pal">Whether a CX5M is the PAL one.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static MsxRoms Build(string? directory, MsxModel model = MsxModel.Svi728, bool pal = false) =>
        new(Assemble(Path.Join(SourceDirectory(directory), Source), model, pal).Sections[0].Bytes.Span);

    /// <summary>
    ///  Adds the source to a session's debug information when the machine runs the ROM it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bus">The machine's bus, with the ROMs it runs.</param>
    internal static void Add(DebugInfo debug, string? directory, MsxBus bus)
    {
        string folder = SourceDirectory(directory);
        MsxModel model = bus.Model;
        if (HasBios(model))
        {
            bool pal = (bus.Bios[VersionByte] & 0x80) != 0;
            Add(debug, folder, Source, source => Assemble(source, model, pal), bus.Bios, MsxMemoryArea.Rom);
        }

        if (model is MsxModel.FsA1wx or MsxModel.FsA1st)
        {
            Add(
                debug,
                folder,
                KanjiDriverSource,
                source => AssembleKanjiDriver(source, model),
                bus.KanjiDriver,
                MsxMemoryArea.KanjiDriver);

            Add(debug, folder, MusicSource, source => AssembleMusic(source, model), bus.Music, MsxMemoryArea.Music);
        }
    }

    // Adds one source when the machine runs what it assembles to.
    private static void Add(
        DebugInfo debug,
        string folder,
        string name,
        Func<string, AssemblyResult> assemble,
        ReadOnlySpan<byte> rom,
        MsxMemoryArea area)
    {
        string source = Path.Join(folder, name);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = assemble(source);
        if (result.Sections[0].Bytes.Span.SequenceEqual(rom)) { debug.Add(new SourceMapModule(result, area)); }
    }

    private static AssemblyResult AssembleSource(string path, string cpu, int origin, int size, long? model)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> symbols = [];
        if (model is { } number) { symbols["MODEL"] = number; }
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    // The sources' MODEL for a computer.
    private static long ModelNumber(MsxModel model, bool pal) => model switch
    {
        MsxModel.Svi728 => 0,
        MsxModel.Cx5m => pal ? 2 : 1,
        MsxModel.FsA1wx => 4,
        MsxModel.FsA1st => 5,
        _ => throw new ArgumentOutOfRangeException(nameof(model), model, "The SDK has no source for that model.")
    };
}
