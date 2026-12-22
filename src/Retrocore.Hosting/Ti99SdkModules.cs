// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the TI-99/4A's console ROM, byte-identical to the console's two chips.
/// </summary>
internal static class Ti99SdkModules
{
    /// <summary>
    ///  Gets the console ROM's source file name.
    /// </summary>
    internal const string ConsoleSource = "Ti99Console.asm";

    /// <summary>
    ///  Gets the SDK's TI-99/4A ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Ti99");

    /// <summary>
    ///  Gets the directory that holds the TI-99/4A's source: the one given if it holds it, else its <c>Ti99</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return File.Exists(Path.Join(directory, ConsoleSource)) ? directory : Path.Join(directory, "Ti99");
    }

    /// <summary>
    ///  Assembles the console ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99Console.asm</c> source.</param>
    /// <returns>The 8K assembly, each word's even byte first, byte-identical to the console's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleConsole(string path)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(Tms9900Isa.Name, 0, Ti99Bus.RomSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Adds the console ROM's source when the SDK's build of it is the ROM the console has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="rom">The console's ROM.</param>
    internal static void AddConsole(DebugInfo debug, string? directory, ReadOnlySpan<byte> rom)
    {
        string source = Path.Join(SourceDirectory(directory), ConsoleSource);
        if (!File.Exists(source)) { return; }
        AssemblyResult result = AssembleConsole(source);
        if (!result.Sections[0].Bytes.Span.SequenceEqual(rom)) { return; }
        debug.Add(new SourceMapModule(result, Ti99MemoryArea.Rom));
    }
}
