// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.AtariST;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native source for the program of the HD6301 in the Atari ST's keyboard, byte-identical to its ROM.
/// </summary>
internal static class StSdkModules
{
    /// <summary>
    ///  Gets the keyboard's program's source file name.
    /// </summary>
    internal const string KeyboardSource = "IntelligentKeyboard.asm";

    /// <summary>
    ///  Gets where the keyboard's 4K ROM is: the top of the HD6301's memory.
    /// </summary>
    internal const int KeyboardOrigin = 0xF000;

    /// <summary>
    ///  Finds one of the SDK's Atari ST sources.
    /// </summary>
    /// <param name="directory">
    ///  The directory given for the SDK's ROM sources, which holds the source or an <c>AtariST</c> folder with it, or
    ///  null for the one beside the host.
    /// </param>
    /// <param name="name">The source's file name.</param>
    /// <returns>The path, where there may be no file.</returns>
    internal static string SourcePath(string? directory, string name)
    {
        string root = directory ?? SdkModules.RomDirectory;
        string direct = Path.Join(root, name);
        return File.Exists(direct) ? direct : Path.Join(root, "AtariST", name);
    }

    /// <summary>
    ///  Assembles the keyboard's program.
    /// </summary>
    /// <param name="path">The <c>IntelligentKeyboard.asm</c> source.</param>
    /// <returns>The 4K assembly at <see cref="KeyboardOrigin"/>, byte-identical to the keyboard's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKeyboard(string path)
    {
        string full = Path.GetFullPath(path);
        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(full), full),
            new AssemblyOptions(M6800Isa.HD6301Name, KeyboardOrigin, StKeyboard.RomSize)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });

        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds the keyboard's ROM from its source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentException">There is no source.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildKeyboard(string? directory)
    {
        string path = SourcePath(directory, KeyboardSource);
        return File.Exists(path)
            ? AssembleKeyboard(path).Sections[0].Bytes.ToArray()
            : throw new ArgumentException($"There is no {path} to build the keyboard's ROM from.");
    }

    /// <summary>
    ///  Adds the keyboard's program's source to a session's debug information when the keyboard has the ROM that it
    ///  assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <param name="keyboard">The keyboard's processor.</param>
    internal static void AddKeyboard(DebugInfo debug, string? directory, M6801DebugProcessor keyboard)
    {
        string path = SourcePath(directory, KeyboardSource);
        if (!File.Exists(path)) { return; }
        AssemblyResult result = AssembleKeyboard(path);
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        for (int i = 0; i < built.Length; i++)
        {
            if (keyboard.Peek((uint)(KeyboardOrigin + i)) != built[i]) { return; }
        }

        debug.Add(new SourceMapModule(result, keyboard.Area));
    }
}
