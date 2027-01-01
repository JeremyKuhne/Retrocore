// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ZX Spectrums' ROMs and the ZX Interface 1's, byte-identical to them.
/// </summary>
/// <remarks>
///  <para>
///   Each model's ROMs are assembled from their own source file each, and most of the files it includes are shared: the
///   <c>MODEL</c> number says which machine's bytes they make. The interface's source makes both versions of its ROM, by
///   its <c>VERSION</c>.
///  </para>
/// </remarks>
internal static class SpectrumSdkModules
{
    /// <summary>
    ///  Gets the 48K's source file name, which is also that of the later machines' last ROM.
    /// </summary>
    internal const string Source = "Spectrum.asm";

    /// <summary>
    ///  Gets the path of the ZX Interface 1's source in the Spectrum's directory.
    /// </summary>
    internal static readonly string Interface1Source = Path.Join("Interface1", "Interface1.asm");

    /// <summary>
    ///  Gets the count of the versions of the ZX Interface 1's ROM, which its source numbers from 1.
    /// </summary>
    internal const int Interface1Versions = 2;

    private const string EditorSource = "Spectrum128.asm";

    // A model's ROMs' sources, in the order the machine numbers them.
    private static readonly string[] s_oneRom = [Source];
    private static readonly string[] s_twoRoms = [EditorSource, Source];
    private static readonly string[] s_fourRoms = ["Plus3Editor.asm", "Plus3Syntax.asm", "Plus3Dos.asm", Source];

    private static readonly SpectrumModel[] s_symbolModels =
        [SpectrumModel.Spectrum48K, SpectrumModel.Spectrum128, SpectrumModel.Plus2, SpectrumModel.Plus3];

    // Where each is in memory.
    private static readonly SpectrumMemoryArea[] s_areas =
        [SpectrumMemoryArea.Rom, SpectrumMemoryArea.Rom1, SpectrumMemoryArea.Rom2, SpectrumMemoryArea.Rom3];

    /// <summary>
    ///  Gets the symbol files of the models' ROMs and of the ZX Interface 1's two versions.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        [
            .. s_symbolModels.Select(SymbolVariant),
            .. Enumerable.Range(1, Interface1Versions).Select(Interface1Variant)
        ],
        static directory =>
        [
            .. s_symbolModels.SelectMany(Sources).Append(Interface1Source).Distinct()
                .Select(source => Path.Join(SourceDirectory(directory), source))
        ],
        new()
        {
            ["spectrum"] = "Spectrum48K",
            ["spectrum16"] = "Spectrum48K",
            ["spectrum128"] = "Spectrum128K",
            ["spectrumplus2"] = "SpectrumPlus2",
            ["spectrumplus2a"] = "SpectrumPlus3",
            ["spectrumplus3"] = "SpectrumPlus3"
        })
    {
        // The +2's 48 BASIC has the 128's names, and its file, and a ZX Interface 1 has version 2 of its ROM by default.
        Nearness = static (other, variant) => other switch
        {
            "Spectrum128K" when variant is "SpectrumPlus2" => 1,
            "Interface1V1" => 3,
            _ => 2
        }
    };

    /// <summary>
    ///  Gets the models whose ROMs differ from each other's.
    /// </summary>
    internal static IReadOnlyList<SpectrumModel> SymbolModels => s_symbolModels;

    /// <summary>
    ///  Gets the name that a model's ROMs' symbol files have for it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The name.</returns>
    internal static string SymbolVariant(SpectrumModel model) => ModelNumber(model) switch
    {
        0 => "Spectrum48K",
        1 => "Spectrum128K",
        2 => "SpectrumPlus2",
        _ => "SpectrumPlus3"
    };

    /// <summary>
    ///  Gets the name that the symbol file of a version of the ZX Interface 1's ROM has for it.
    /// </summary>
    /// <param name="version">The source's <c>VERSION</c>.</param>
    /// <returns>The name.</returns>
    internal static string Interface1Variant(int version) => FormattableString.Invariant($"Interface1V{version}");

    /// <summary>
    ///  Gets the SDK's Spectrum ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Spectrum");

    /// <summary>
    ///  Gets the source files of a model's ROMs, in the order the machine numbers them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The file names.</returns>
    internal static IReadOnlyList<string> Sources(SpectrumModel model) => model switch
    {
        SpectrumModel.Spectrum16K or SpectrumModel.Spectrum48K => s_oneRom,
        SpectrumModel.Spectrum128 or SpectrumModel.Plus2 => s_twoRoms,
        _ => s_fourRoms
    };

    /// <summary>
    ///  Gets the directory that holds the Spectrum's sources: the one given if it holds them or their symbol files,
    ///  else its <c>Spectrum</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, Source)) || SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder))
            ? directory
            : Path.Join(directory, "Spectrum");
    }

    /// <summary>
    ///  Assembles a ROM.
    /// </summary>
    /// <param name="path">Its source, one of <see cref="Sources"/>.</param>
    /// <param name="model">The model whose ROM it is.</param>
    /// <returns>The 16K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, SpectrumModel model = SpectrumModel.Spectrum48K) =>
        Assemble(path, SpectrumRoms.RomSize, "MODEL", ModelNumber(model));

    /// <summary>
    ///  Assembles a version of the ZX Interface 1's ROM.
    /// </summary>
    /// <param name="path">Its source.</param>
    /// <param name="version">The version, from 1 to <see cref="Interface1Versions"/>.</param>
    /// <returns>The 8K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleInterface1(string path, int version) =>
        Assemble(path, SpectrumInterface1.RomSize, "VERSION", version);

    /// <summary>
    ///  Builds a model's ROMs from the SDK's sources.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static SpectrumRoms Build(string? directory, SpectrumModel model = SpectrumModel.Spectrum48K)
    {
        string folder = SourceDirectory(directory);
        ReadOnlyMemory<byte>[] roms =
            [.. Sources(model).Select(source => Assemble(Path.Join(folder, source), model).Sections[0].Bytes)];

        return roms.Length switch
        {
            1 => new(roms[0].Span),
            2 => new(roms[0].Span, roms[1].Span),
            _ => new(roms[0].Span, roms[1].Span, roms[2].Span, roms[3].Span)
        };
    }

    /// <summary>
    ///  Builds a version of the ZX Interface 1's ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The version, from 1 to <see cref="Interface1Versions"/>.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildInterface1(string? directory, int version) =>
        AssembleInterface1(Path.Join(SourceDirectory(directory), Interface1Source), version).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Adds the names and lines of the machine's ROMs to a session's debug information, each from the user's source, the
    ///  SDK's or a listing (<see cref="SdkRomPart"/>).
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="machine">The machine.</param>
    internal static void Add(DebugInfo debug, string? directory, SpectrumMachine machine)
    {
        string folder = SourceDirectory(directory);
        IReadOnlyList<string> sources = Sources(machine.Model);
        for (int index = 0; index < sources.Count; index++)
        {
            AssemblyResult? result = SdkRomPart.Find(
                debug,
                Symbols,
                folder,
                sources[index],
                path => Assemble(path, machine.Model),
                s_areas[index],
                machine.Bus.RomImage(index));

            if (result is not null)
            {
                // +3DOS's test of the disk drive has the addresses in RAM that it is copied to.
                debug.Add(new SourceMapModule(result, s_areas[index], range: (0, SpectrumRoms.RomSize - 1)));
            }
        }

        if (machine.Bus.Interface1 is not { } interface1) { return; }
        AssemblyResult? built = SdkRomPart.Find(
            debug,
            Symbols,
            folder,
            Interface1Source,
            [.. Enumerable.Range(1, Interface1Versions)],
            AssembleInterface1,
            SpectrumMemoryArea.Interface1,
            interface1.Rom);

        if (built is not null)
        {
            // A few instructions have the addresses in RAM that they are copied to.
            debug.Add(new SourceMapModule(
                built,
                SpectrumMemoryArea.Interface1,
                range: (0, SpectrumInterface1.RomSize - 1)));
        }
    }

    private static AssemblyResult Assemble(string path, int size, string symbol, long value)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: 0, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = new Dictionary<string, long> { [symbol] = value }
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(SdkFiles.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    // Models.asm's number of a model's ROMs.
    private static long ModelNumber(SpectrumModel model) => model switch
    {
        SpectrumModel.Spectrum16K or SpectrumModel.Spectrum48K => 0,
        SpectrumModel.Spectrum128 => 1,
        SpectrumModel.Plus2 => 2,
        _ => 3
    };
}
