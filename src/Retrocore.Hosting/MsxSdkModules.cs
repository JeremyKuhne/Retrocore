// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the MSX BIOS and MSX BASIC 1.0, byte-identical to the ROMs of the Spectravideo SVI-728 and
///  the Yamaha CX5M and CX5MU, and for the program of the CX5M's FM unit, the SFG-05's.
/// </summary>
internal static class MsxSdkModules
{
    /// <summary>
    ///  Gets the source file name, which includes the others.
    /// </summary>
    internal const string Source = "Msx.asm";

    /// <summary>
    ///  Gets the FM unit's source file name, which includes the others.
    /// </summary>
    internal const string FmUnitSource = "FmUnit.asm";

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
        Dictionary<string, long> symbols = new() { ["MODEL"] = ModelNumber(model, pal) };
        return AssembleRom(path, MsxRoms.BiosSize, symbols);
    }

    /// <summary>
    ///  Assembles the FM unit's program.
    /// </summary>
    /// <param name="path">The <c>FmUnit.asm</c> source.</param>
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to the SFG-05's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleFmUnit(string path) =>
        AssembleRom(path, MsxFmUnit.LargeRomSize, symbols: []);

    private static AssemblyResult AssembleRom(string path, int size, Dictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: 0, size)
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
    ///  Builds the CX5M's FM unit with the ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The unit.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static MsxFmUnit BuildFmUnit(string? directory) =>
        new(AssembleFmUnit(Path.Join(SourceDirectory(directory), FmUnitSource)).Sections[0].Bytes.Span);

    /// <summary>
    ///  Adds the source to a session's debug information when the machine runs the ROM it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer.</param>
    /// <param name="bios">The ROM the machine runs.</param>
    internal static void Add(DebugInfo debug, string? directory, MsxModel model, ReadOnlySpan<byte> bios)
    {
        if (!HasBios(model)) { return; }
        string source = Path.Join(SourceDirectory(directory), Source);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = Assemble(source, model, pal: (bios[VersionByte] & 0x80) != 0);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, MsxMemoryArea.Rom));
        }
    }

    /// <summary>
    ///  Adds the FM unit's source to a session's debug information when the unit has the ROM it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="unit">The machine's FM unit.</param>
    internal static void AddFmUnit(DebugInfo debug, string? directory, MsxFmUnit unit)
    {
        string source = Path.Join(SourceDirectory(directory), FmUnitSource);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = AssembleFmUnit(source);
        if (result.Sections[0].Bytes.Span.SequenceEqual(unit.Rom))
        {
            debug.Add(new SourceMapModule(result, MsxMemoryArea.FmRom));
        }
    }

    // The source's MODEL for a computer.
    private static long ModelNumber(MsxModel model, bool pal) => model switch
    {
        MsxModel.Svi728 => 0,
        MsxModel.Cx5m => pal ? 2 : 1,
        _ => throw new ArgumentOutOfRangeException(nameof(model), model, "The SDK has no source for that model's BIOS.")
    };
}
