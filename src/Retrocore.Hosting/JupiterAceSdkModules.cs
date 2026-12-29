// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the Jupiter Ace's ROM, byte-identical to it.
/// </summary>
internal static class JupiterAceSdkModules
{
    /// <summary>
    ///  Gets the ROM's source's file name.
    /// </summary>
    internal const string Source = "JupiterAce.asm";

    /// <summary>
    ///  Gets the SDK's Jupiter Ace ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "JupiterAce");

    /// <summary>
    ///  Gets the directory that holds the source: the one given if it holds it, else its <c>JupiterAce</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, Source)) ? directory : Path.Join(directory, "JupiterAce");
    }

    /// <summary>
    ///  Assembles the ROM.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <returns>The 8K assembly at <c>$0000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path)
    {
        string full = Path.GetFullPath(path);
        AssemblyResult result = SourceBuild.AssembleForMachine(
            new(File.ReadAllText(full), full),
            new("Z80", origin: 0, JupiterAceRoms.Size) { SourceResolver = new FileAssemblySourceResolver() },
            cacheImage: true);

        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds the ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static JupiterAceRoms Build(string? directory) =>
        new(Assemble(Path.Join(SourceDirectory(directory), Source)).Sections[0].Bytes.Span);

    /// <summary>
    ///  Makes the source's debug information, if the machine has the ROM that it builds.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="machine">The machine.</param>
    /// <returns>The module and its assembly, or null when the machine has another ROM or there is no source.</returns>
    internal static (SourceMapModule Module, AssemblyResult Assembly)? Module(
        string? directory,
        JupiterAceMachine machine)
    {
        string source = Path.Join(SourceDirectory(directory), Source);
        if (!File.Exists(source)) { return null; }
        AssemblyResult result = Assemble(source);
        if (!result.Sections[0].Bytes.Span.SequenceEqual(machine.Bus.Rom)) { return null; }
        return (new(result, JupiterAceMemoryArea.Rom), result);
    }
}
