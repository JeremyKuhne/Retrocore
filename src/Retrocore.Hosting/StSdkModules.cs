// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the first Atari STs' boot ROM, for TOS 1.04 and for the program of the HD6301 in the
///  keyboard, byte-identical to their ROMs.
/// </summary>
internal static class StSdkModules
{
    /// <summary>
    ///  Gets the boot ROM's source file name.
    /// </summary>
    internal const string BootRomSource = "BootRom.asm";

    /// <summary>
    ///  Gets where the boot ROM is.
    /// </summary>
    internal const int BootRomOrigin = 0xFC_0000;

    /// <summary>
    ///  Gets the boot ROM's size: 16K.
    /// </summary>
    internal const int BootRomSize = 0x4000;

    /// <summary>
    ///  Gets TOS 1.04's source file name.
    /// </summary>
    internal const string TosSource = "Tos.asm";

    /// <summary>
    ///  Gets where TOS 1.04 is.
    /// </summary>
    internal const int TosOrigin = 0xFC_0000;

    /// <summary>
    ///  Gets TOS 1.04's size: 192K.
    /// </summary>
    internal const int TosSize = 0x3_0000;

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
    ///  Assembles the boot ROM.
    /// </summary>
    /// <param name="path">The <c>BootRom.asm</c> source.</param>
    /// <returns>The 16K assembly at <see cref="BootRomOrigin"/>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBootRom(string path) =>
        Assemble(path, M68000Isa.Name, BootRomOrigin, BootRomSize);

    /// <summary>
    ///  Assembles TOS 1.04.
    /// </summary>
    /// <param name="path">The <c>Tos.asm</c> source.</param>
    /// <returns>The 192K assembly at <see cref="TosOrigin"/>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleTos(string path) => Assemble(path, M68000Isa.Name, TosOrigin, TosSize);

    /// <summary>
    ///  Assembles the keyboard's program.
    /// </summary>
    /// <param name="path">The <c>IntelligentKeyboard.asm</c> source.</param>
    /// <returns>The 4K assembly at <see cref="KeyboardOrigin"/>, byte-identical to the keyboard's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKeyboard(string path) =>
        Assemble(path, M6800Isa.HD6301Name, KeyboardOrigin, StKeyboard.RomSize);

    private static AssemblyResult Assemble(string path, string isa, int origin, int size)
    {
        string full = Path.GetFullPath(path);
        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(full), full),
            new AssemblyOptions(isa, origin, size) { SourceResolver = new FileAssemblySourceResolver() });

        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds the boot ROM from its source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentException">There is no source.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildBootRom(string? directory) =>
        Build(SourcePath(directory, BootRomSource), AssembleBootRom, "the boot ROM");

    /// <summary>
    ///  Builds TOS 1.04 from its source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentException">There is no source.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildTos(string? directory) =>
        Build(SourcePath(directory, TosSource), AssembleTos, "TOS 1.04");

    /// <summary>
    ///  Builds the keyboard's ROM from its source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentException">There is no source.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildKeyboard(string? directory) =>
        Build(SourcePath(directory, KeyboardSource), AssembleKeyboard, "the keyboard's ROM");

    private static byte[] Build(string path, Func<string, AssemblyResult> assemble, string rom) =>
        File.Exists(path)
            ? assemble(path).Sections[0].Bytes.ToArray()
            : throw new ArgumentException($"There is no {path} to build {rom} from.");

    /// <summary>
    ///  Adds the boot ROM's source to a session's debug information when the machine has the ROM that it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <param name="peek">Reads a byte of the machine's memory.</param>
    /// <returns>Whether the machine has the boot ROM, and its source is there.</returns>
    internal static bool AddBootRom(DebugInfo debug, string? directory, Func<uint, byte> peek) =>
        Add(debug, SourcePath(directory, BootRomSource), AssembleBootRom, BootRomOrigin, peek);

    /// <summary>
    ///  Adds TOS 1.04's source to a session's debug information when the machine has the ROM that it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <param name="peek">Reads a byte of the machine's memory.</param>
    /// <returns>Whether the machine has this TOS, and its source is there.</returns>
    internal static bool AddTos(DebugInfo debug, string? directory, Func<uint, byte> peek) =>
        Add(debug, SourcePath(directory, TosSource), AssembleTos, TosOrigin, peek);

    private static bool Add(
        DebugInfo debug,
        string path,
        Func<string, AssemblyResult> assemble,
        int origin,
        Func<uint, byte> peek)
    {
        if (!File.Exists(path)) { return false; }
        AssemblyResult result = assemble(path);
        if (!Matches(result, origin, peek)) { return false; }
        debug.Add(new SourceMapModule(result, area: null, equates: M68000Isa.Description));
        return true;
    }

    private static bool Matches(AssemblyResult result, int origin, Func<uint, byte> peek)
    {
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        for (int i = 0; i < built.Length; i++)
        {
            if (peek((uint)(origin + i)) != built[i]) { return false; }
        }

        return true;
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
        if (Matches(result, KeyboardOrigin, keyboard.Peek))
        {
            debug.Add(new SourceMapModule(result, keyboard.Area));
        }
    }
}
