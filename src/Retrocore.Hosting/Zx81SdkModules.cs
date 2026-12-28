// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Zx81;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the ZX81's and the Timex Sinclair 1000's and 1500's ROMs, byte-identical to them.
/// </summary>
internal static class Zx81SdkModules
{
    /// <summary>
    ///  Gets the source's file name.
    /// </summary>
    internal const string Source = "Zx81.asm";

    /// <summary>
    ///  Gets the count of the ROM's versions, which the source numbers from 1.
    /// </summary>
    internal const int Versions = 4;

    /// <summary>
    ///  Gets the SDK's ZX81 ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Zx81");

    /// <summary>
    ///  Gets the version of the ROM that a model has, as the source numbers them.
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
    ///  Gets the directory that holds the ZX81's sources: the one given if it holds them, else its <c>Zx81</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, Source)) ? directory : Path.Join(directory, "Zx81");
    }

    /// <summary>
    ///  Assembles a version of the ROM.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="version">The version, from 1 to <see cref="Versions"/>.</param>
    /// <returns>The 8K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, int version)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: 0, Zx81Roms.Zx81Size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["VERSION"] = version }
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options, cacheImage: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds a version of the ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="version">The version.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static Zx81Roms Build(string? directory, int version) =>
        new(Assemble(Path.Join(SourceDirectory(directory), Source), version).Sections[0].Bytes.Span);

    /// <summary>
    ///  Adds the source to a session's debug information, as the version of the ROM that the machine has, if it has one.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="machine">The machine.</param>
    internal static void Add(DebugInfo debug, string? directory, Zx81Machine machine)
    {
        string source = Path.Join(SourceDirectory(directory), Source);
        if (machine.Bus.Rom.Length != Zx81Roms.Zx81Size || !File.Exists(source)) { return; }

        // The model's own first, then the others: a ZX81's dump can be any of them.
        int own = Version(machine.Model) ?? Versions;
        foreach (int version in Enumerable.Range(1, Versions).OrderBy(version => version != own))
        {
            AssemblyResult result = Assemble(source, version);
            if (result.Sections[0].Bytes.Span.SequenceEqual(machine.Bus.Rom))
            {
                debug.Add(new SourceMapModule(result, Zx81MemoryArea.Rom));
                return;
            }
        }
    }
}
