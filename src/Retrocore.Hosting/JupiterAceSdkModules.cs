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
    ///  Gets the symbol file of the ROM.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["Ace"],
        static directory => [Path.Join(SourceDirectory(directory), Source)],
        new() { ["jupiterace"] = "Ace" });

    /// <summary>
    ///  Gets the SDK's Jupiter Ace ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "JupiterAce");

    /// <summary>
    ///  Gets the directory that holds the source or its symbol file: the one given if it holds one, else its
    ///  <c>JupiterAce</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, Source)) || SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder))
            ? directory
            : Path.Join(directory, "JupiterAce");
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
            new(SdkFiles.ReadAllText(full), full),
            new("Z80", origin: 0, JupiterAceRoms.Size)
            {
                SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full))
            });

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
    ///  Makes the ROM's debug information, from the user's source, the SDK's or a listing (<see cref="SdkRomPart"/>).
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="machine">The machine.</param>
    /// <param name="debug">The session's modules, whose notices say how a source of the user's is used.</param>
    /// <returns>The module, or null when the machine has another ROM and there is no source of the user's.</returns>
    internal static SourceMapModule? Module(string? directory, JupiterAceMachine machine, DebugInfo debug) =>
        Find(directory, machine, debug, Symbols) is { } result ? new(result, JupiterAceMemoryArea.Rom) : null;

    /// <summary>
    ///  Gets the names that FORTH's view and its source files are found by. They are never from a source of the user's, which
    ///  can have others, or another ROM's addresses.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="machine">The machine.</param>
    /// <returns>
    ///  The module and its assembly, from the SDK's source or its symbol file, or null when the machine has another ROM.
    /// </returns>
    internal static (SourceMapModule Module, AssemblyResult Assembly)? Names(string? directory, JupiterAceMachine machine) =>
        Find(directory, machine, new(), Symbols with { Sources = static _ => [] }) is { } result
            ? (new(result, JupiterAceMemoryArea.Rom), result)
            : null;

    private static AssemblyResult? Find(string? directory, JupiterAceMachine machine, DebugInfo debug, RomSymbolSet symbols) =>
        SdkRomPart.Find(
            debug,
            symbols,
            SourceDirectory(directory),
            Source,
            Assemble,
            JupiterAceMemoryArea.Rom,
            machine.Bus.Rom);
}
