// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6800;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the first Atari STs' boot ROM, for every version of TOS that an ST has in ROM and
///  for the program of the HD6301 in the keyboard, byte-identical to their ROMs.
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
    ///  Gets the source file name of TOS, one source for every version the SDK has.
    /// </summary>
    internal const string TosSource = "Tos.asm";

    // The family's folder in the SDK's directory of ROM sources.
    private const string Folder = "AtariST";

    // The symbol that tells the source which version it builds.
    private const string VersionSymbol = "TOS_VERSION";

    // The versions of TOS that the source builds: the symbol's value, and where the ROM is.
    private static readonly Dictionary<string, (int Number, int Origin, int Size)> s_tosVersions = new()
    {
        ["1.00"] = (0x100, 0xFC_0000, 0x3_0000),
        ["1.02"] = (0x102, 0xFC_0000, 0x3_0000),
        ["1.04"] = (0x104, 0xFC_0000, 0x3_0000),
        ["1.06"] = (0x106, 0xE0_0000, 0x4_0000),
        ["1.62"] = (0x162, 0xE0_0000, 0x4_0000),
        ["2.05"] = (0x205, 0xE0_0000, 0x4_0000),
        ["2.06"] = (0x206, 0xE0_0000, 0x4_0000)
    };

    // Their names in those of the symbol files.
    private static readonly string[] s_tosVariants = [.. s_tosVersions.Keys.Select(TosVariant)];

    /// <summary>
    ///  Gets the versions of TOS that the SDK has, such as <c>1.04</c>.
    /// </summary>
    internal static IReadOnlyCollection<string> TosVersions => s_tosVersions.Keys;

    /// <summary>
    ///  Gets the name that the boot ROM's symbol file has for it.
    /// </summary>
    internal const string BootRomVariant = "StBootRom";

    /// <summary>
    ///  Gets the name that the symbol file of the keyboard's ROM has for it.
    /// </summary>
    internal const string KeyboardVariant = "StKeyboard";

    /// <summary>
    ///  Gets the symbol files of every TOS, the boot ROM and the keyboard's ROM.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        [.. s_tosVariants, BootRomVariant, KeyboardVariant],
        static directory =>
        [
            SourcePath(directory, TosSource),
            SourcePath(directory, BootRomSource),
            SourcePath(directory, KeyboardSource)
        ],
        new()
        {
            ["atarist"] = TosVariant(StDebugTarget.DefaultTos),
            ["megast"] = TosVariant(StDebugTarget.DefaultTos),
            ["stacy"] = TosVariant(StDebugTarget.DefaultTos),
            ["atariste"] = TosVariant(StDebugTarget.DefaultSteTos),
            ["megaste"] = TosVariant(StDebugTarget.DefaultMegaSteTos)
        })
    {
        // The nearest version of TOS has the most of the same names. The other two ROMs have names of their own.
        Nearness = static (other, variant) =>
        {
            int place = Array.IndexOf(s_tosVariants, other), own = Array.IndexOf(s_tosVariants, variant);
            return place < 0 || own < 0 ? s_tosVariants.Length : Math.Abs(place - own);
        }
    };

    /// <summary>
    ///  Gets the name that the symbol file of a version of TOS has for it.
    /// </summary>
    /// <param name="version">One of <see cref="TosVersions"/>.</param>
    /// <returns>The name, such as <c>Tos104</c>.</returns>
    internal static string TosVariant(string version) => $"Tos{version.Replace(".", "", StringComparison.Ordinal)}";

    /// <summary>
    ///  Gets the SDK's Atari ST ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, Folder);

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
    ///  The directory given for the SDK's ROM sources, which holds the source, the symbol files or an
    ///  <c>AtariST</c> folder with them, or null for the one beside the host.
    /// </param>
    /// <param name="name">The source's file name.</param>
    /// <returns>The path, where there may be no file.</returns>
    internal static string SourcePath(string? directory, string name)
    {
        if (directory is null) { return Path.Join(RomDirectory, name); }
        string direct = Path.Join(directory, name);
        return SdkFiles.Exists(direct) || SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder))
            ? direct
            : Path.Join(directory, Folder, name);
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
    ///  Assembles TOS.
    /// </summary>
    /// <param name="path">The <c>Tos.asm</c> source.</param>
    /// <param name="version">One of <see cref="TosVersions"/>.</param>
    /// <returns>The assembly, where the ROM is and as large, byte-identical to it.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleTos(string path, string version)
    {
        (int number, int origin, int size) = s_tosVersions[version];
        Dictionary<string, long> symbols = new() { [VersionSymbol] = number };
        return Assemble(path, M68000Isa.Name, origin, size, symbols);
    }

    /// <summary>
    ///  Assembles the keyboard's program.
    /// </summary>
    /// <param name="path">The <c>IntelligentKeyboard.asm</c> source.</param>
    /// <returns>The 4K assembly at <see cref="KeyboardOrigin"/>, byte-identical to the keyboard's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKeyboard(string path) =>
        Assemble(path, M6800Isa.HD6301Name, KeyboardOrigin, StKeyboard.RomSize);

    private static AssemblyResult Assemble(
        string path,
        string isa,
        int origin,
        int size,
        IReadOnlyDictionary<string, long>? symbols = null)
    {
        string full = Path.GetFullPath(path);
        AssemblyResult result = SourceBuild.AssembleForMachine(
            new AssemblySource(SdkFiles.ReadAllText(full), full),
            new AssemblyOptions(isa, origin, size)
            {
                SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
                PredefinedSymbols = symbols ?? new Dictionary<string, long>()
            });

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
    /// <exception cref="MissingSourceException">The SDK has no source.</exception>
    /// <exception cref="ArgumentException">The folder that <paramref name="directory"/> names has none.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildBootRom(string? directory) =>
        Build(SourcePath(directory, BootRomSource), AssembleBootRom, "the boot ROM");

    /// <summary>
    ///  Builds TOS from its source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <param name="version">One of <see cref="TosVersions"/>.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="MissingSourceException">The SDK has no source.</exception>
    /// <exception cref="ArgumentException">The folder that <paramref name="directory"/> names has none.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildTos(string? directory, string version) =>
        Build(SourcePath(directory, TosSource), path => AssembleTos(path, version), $"TOS {version}");

    /// <summary>
    ///  Builds the keyboard's ROM from its source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="MissingSourceException">The SDK has no source.</exception>
    /// <exception cref="ArgumentException">The folder that <paramref name="directory"/> names has none.</exception>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildKeyboard(string? directory) =>
        Build(SourcePath(directory, KeyboardSource), AssembleKeyboard, "the keyboard's ROM");

    private static byte[] Build(string path, Func<string, AssemblyResult> assemble, string rom) =>
        SdkFiles.Exists(path)
            ? assemble(path).Sections[0].Bytes.ToArray()
            : throw SdkFiles.NoSource(path, $"There is no {path} to build {rom} from.");

    /// <summary>
    ///  Adds the names and lines of the machine's system ROM to a session's debug information, from the user's source, the
    ///  SDK's or a listing (<see cref="SdkRomPart"/>).
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <param name="version">One of <see cref="TosVersions"/>, or null for the boot ROM.</param>
    /// <param name="bus">The machine's memory.</param>
    /// <returns>Whether a source or a listing that is for this ROM was added.</returns>
    internal static bool AddSystem(DebugInfo debug, string? directory, string? version, StBus bus)
    {
        string path = SourcePath(directory, version is null ? BootRomSource : TosSource);
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            Path.GetDirectoryName(path) ?? "",
            Path.GetFileName(path),
            source => version is null ? AssembleBootRom(source) : AssembleTos(source, version),
            StMemoryArea.Rom,
            bus.Rom,
            version is null ? BootRomOrigin : s_tosVersions[version].Origin,
            M68000Isa.Name);

        if (result is null) { return false; }
        debug.Add(new SourceMapModule(result, area: null, equates: M68000Isa.Description));
        return true;
    }

    /// <summary>
    ///  Adds the names and lines of the keyboard's ROM to a session's debug information, from the user's source, the SDK's
    ///  or a listing (<see cref="SdkRomPart"/>).
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <param name="keyboard">The keyboard's processor, which always sees its ROM.</param>
    internal static void AddKeyboard(DebugInfo debug, string? directory, M6801DebugProcessor keyboard)
    {
        byte[] rom = new byte[StKeyboard.RomSize];
        for (int i = 0; i < rom.Length; i++) { rom[i] = keyboard.Peek((uint)(KeyboardOrigin + i)); }
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            Path.GetDirectoryName(SourcePath(directory, KeyboardSource)) ?? "",
            KeyboardSource,
            AssembleKeyboard,
            keyboard.Area,
            rom,
            KeyboardOrigin,
            M6800Isa.HD6301Name);

        if (result is not null) { debug.Add(new SourceMapModule(result, keyboard.Area)); }
    }
}
