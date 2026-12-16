// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Coleco;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for OS7, the ColecoVision's ROM (and the Adam's), byte-identical to the NTSC chip, and
///  for the Adam's EOS, byte-identical to the first half of its chip.
/// </summary>
internal static class ColecoSdkModules
{
    /// <summary>
    ///  Gets OS7's source file name.
    /// </summary>
    internal const string Os7Source = "Os7.asm";

    /// <summary>
    ///  Gets EOS's source file name.
    /// </summary>
    internal const string EosSource = "Eos.asm";

    /// <summary>
    ///  Gets where EOS runs: SmartWriter copies it to RAM there.
    /// </summary>
    internal const int EosOrigin = 0xE000;

    /// <summary>
    ///  Gets the size of EOS: the first half of its 16K chip.
    /// </summary>
    internal const int EosSize = 0x2000;

    /// <summary>
    ///  Gets the SDK's Coleco ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Coleco");

    /// <summary>
    ///  Gets the directory that holds the Coleco sources: the one given if it holds them, else its <c>Coleco</c>
    ///  folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, Os7Source)) ? directory : Path.Join(directory, "Coleco");
    }

    /// <summary>
    ///  Assembles OS7.
    /// </summary>
    /// <param name="path">The <c>Os7.asm</c> source.</param>
    /// <returns>The 8K assembly, byte-identical to the NTSC OS7 ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleOs7(string path) => Assemble(path, 0, ColecoRoms.Os7Size);

    /// <summary>
    ///  Assembles EOS.
    /// </summary>
    /// <param name="path">The <c>Eos.asm</c> source.</param>
    /// <returns>The 8K assembly at <see cref="EosOrigin"/>, byte-identical to the first half of EOS's chip.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleEos(string path) => Assemble(path, EosOrigin, EosSize);

    private static AssemblyResult Assemble(string path, int origin, int size)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblySource source = new(File.ReadAllText(full), full);
        AssemblyResult result = new Assembler.Assembler().Assemble(source, options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Adds OS7's source to a session's debug information when the machine runs the OS7 it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="os7">The OS7 the machine runs.</param>
    /// <param name="area">The memory area OS7 is in.</param>
    internal static void AddOs7(DebugInfo debug, string? directory, ReadOnlySpan<byte> os7, Enum area)
    {
        string source = Path.Join(SourceDirectory(directory), Os7Source);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = AssembleOs7(source);
        if (!result.Sections[0].Bytes.Span.SequenceEqual(os7)) { return; }
        debug.Add(new SourceMapModule(result, area));
    }

    /// <summary>
    ///  Adds EOS's source to a session's debug information when the Adam's EOS chip holds the EOS it assembles to. EOS
    ///  runs from RAM, where SmartWriter copies it, so the source applies wherever memory holds its bytes.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="eos">The EOS chip, 16K: EOS is its first half.</param>
    internal static void AddEos(DebugInfo debug, string? directory, ReadOnlySpan<byte> eos)
    {
        string source = Path.Join(SourceDirectory(directory), EosSource);
        if (!File.Exists(source) || eos.Length < EosSize) { return; }
        AssemblyResult result = AssembleEos(source);
        if (!result.Sections[0].Bytes.Span.SequenceEqual(eos[..EosSize])) { return; }
        debug.Add(new SourceMapModule(result, area: null));
    }
}
