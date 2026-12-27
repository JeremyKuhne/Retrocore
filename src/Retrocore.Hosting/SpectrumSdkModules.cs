// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ZX Spectrums' ROMs, byte-identical to them.
/// </summary>
/// <remarks>
///  <para>
///   Each model's ROMs are assembled from their own source file each, and most of the files it includes are shared: the
///   <c>MODEL</c> number says which machine's bytes they make.
///  </para>
/// </remarks>
internal static class SpectrumSdkModules
{
    /// <summary>
    ///  Gets the 48K's source file name, which is also that of the later machines' last ROM.
    /// </summary>
    internal const string Source = "Spectrum.asm";

    private const string EditorSource = "Spectrum128.asm";

    // A model's ROMs' sources, in the order the machine numbers them.
    private static readonly string[] s_oneRom = [Source];
    private static readonly string[] s_twoRoms = [EditorSource, Source];
    private static readonly string[] s_fourRoms = ["Plus3Editor.asm", "Plus3Syntax.asm", "Plus3Dos.asm", Source];

    // Where each is in memory.
    private static readonly SpectrumMemoryArea[] s_areas =
        [SpectrumMemoryArea.Rom, SpectrumMemoryArea.Rom1, SpectrumMemoryArea.Rom2, SpectrumMemoryArea.Rom3];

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
    ///  Gets the directory that holds the Spectrum's sources: the one given if it holds them, else its <c>Spectrum</c>
    ///  folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, Source)) ? directory : Path.Join(directory, "Spectrum");
    }

    /// <summary>
    ///  Assembles a ROM.
    /// </summary>
    /// <param name="path">Its source, one of <see cref="Sources"/>.</param>
    /// <param name="model">The model whose ROM it is.</param>
    /// <returns>The 16K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, SpectrumModel model = SpectrumModel.Spectrum48K)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: 0, SpectrumRoms.RomSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["MODEL"] = ModelNumber(model) }
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options, cacheImage: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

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
    ///  Adds the sources to a session's debug information, each when the machine has the ROM it assembles to.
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
            string source = Path.Join(folder, sources[index]);
            if (!File.Exists(source)) { continue; }
            AssemblyResult result = Assemble(source, machine.Model);
            if (result.Sections[0].Bytes.Span.SequenceEqual(machine.Bus.RomImage(index)))
            {
                // +3DOS's test of the disk drive has the addresses in RAM that it is copied to.
                debug.Add(new SourceMapModule(result, s_areas[index], range: (0, SpectrumRoms.RomSize - 1)));
            }
        }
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
