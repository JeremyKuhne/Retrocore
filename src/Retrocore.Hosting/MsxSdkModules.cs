// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the Spectravideo SVI-728's ROM, the MSX BIOS and MSX BASIC 1.0, byte-identical to it.
/// </summary>
internal static class MsxSdkModules
{
    /// <summary>
    ///  Gets the source file name, which includes the others.
    /// </summary>
    internal const string Source = "Msx.asm";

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
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to the SVI-728's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin: 0, MsxRoms.BiosSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds the SVI-728's ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static MsxRoms Build(string? directory) =>
        new(Assemble(Path.Join(SourceDirectory(directory), Source)).Sections[0].Bytes.Span);

    /// <summary>
    ///  Adds the source to a session's debug information when the machine runs the ROM it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bios">The ROM the machine runs.</param>
    internal static void Add(DebugInfo debug, string? directory, ReadOnlySpan<byte> bios)
    {
        string source = Path.Join(SourceDirectory(directory), Source);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = Assemble(source);
        if (result.Sections[0].Bytes.Span.SequenceEqual(bios))
        {
            debug.Add(new SourceMapModule(result, MsxMemoryArea.Rom));
        }
    }
}
