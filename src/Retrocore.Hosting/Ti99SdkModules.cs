// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ROMs of the TI-99/4A's console, disk controller and RS232 card, and for the
///  console's three GROMs, byte-identical to the chips. The console's assemble to the TI-99/4's too.
/// </summary>
internal static class Ti99SdkModules
{
    /// <summary>
    ///  Gets how many bytes a GROM has, of the 8K it takes in the GROMs' address space.
    /// </summary>
    internal const int GromSize = 0x1800;

    /// <summary>
    ///  Gets the source file name of the second and third console GROMs, TI BASIC's.
    /// </summary>
    internal const string BasicSource = "Ti99Basic.asm";

    /// <summary>
    ///  Gets the first address of TI BASIC in the GROMs' address space.
    /// </summary>
    internal const int BasicStart = 0x2000;

    /// <summary>
    ///  Gets the first address of TI BASIC's second GROM.
    /// </summary>
    internal const int BasicSecondStart = 0x4000;

    /// <summary>
    ///  Gets the source file name of the first console GROM, the monitor's.
    /// </summary>
    internal const string MonitorSource = "Ti99Monitor.asm";

    /// <summary>
    ///  Gets the console ROM's source file name.
    /// </summary>
    internal const string ConsoleSource = "Ti99Console.asm";

    /// <summary>
    ///  Gets the disk controller's DSR ROM's source file name.
    /// </summary>
    internal const string DiskSource = "Ti99Disk.asm";

    /// <summary>
    ///  Gets the RS232 card's DSR ROM's source file name.
    /// </summary>
    internal const string Rs232Source = "Ti99Rs232.asm";

    /// <summary>
    ///  Gets the SDK's TI-99/4A ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Ti99");

    /// <summary>
    ///  Gets the directory that holds the TI-99/4A's sources: the one given if it holds the console's, else its
    ///  <c>Ti99</c> folder.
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
    /// <param name="model">The console. The 99/4QI has the 99/4A's.</param>
    /// <returns>The 8K assembly, each word's even byte first, byte-identical to the console's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleConsole(string path, Ti99Model model = Ti99Model.Ti994A) =>
        Assemble(path, 0, Ti99Bus.RomSize, symbols: Symbols(model));

    /// <summary>
    ///  Assembles the first of the console's three GROMs, the monitor's.
    /// </summary>
    /// <param name="path">The <c>Ti99Monitor.asm</c> source.</param>
    /// <param name="model">The console.</param>
    /// <returns>The 6K assembly, in GPL, byte-identical to the GROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMonitor(string path, Ti99Model model = Ti99Model.Ti994A) =>
        Assemble(path, 0, GromSize, GplIsa.Name, Symbols(model));

    /// <summary>
    ///  Assembles the second and third of the console's three GROMs, TI BASIC's.
    /// </summary>
    /// <param name="path">The <c>Ti99Basic.asm</c> source.</param>
    /// <param name="model">The console. The 99/4QI has the 99/4A's.</param>
    /// <returns>
    ///  The assembly, in GPL, from <see cref="BasicStart"/>: a GROM's 6K, the 2K of zeros up to
    ///  <see cref="BasicSecondStart"/>, and the other's 6K, each byte-identical to its GROM.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBasic(string path, Ti99Model model = Ti99Model.Ti994A) =>
        Assemble(path, BasicStart, BasicSecondStart - BasicStart + GromSize, GplIsa.Name, Symbols(model));

    /// <summary>
    ///  Builds the console's ROM and its three GROMs.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="model">The console. Of the 99/4QI's, only GROM 0 isn't the 99/4A's.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Ti99Roms BuildConsole(string? directory = null, Ti99Model model = Ti99Model.Ti994A)
    {
        string folder = SourceDirectory(directory);
        ReadOnlyMemory<byte> rom = AssembleConsole(Path.Join(folder, ConsoleSource), model).Sections[0].Bytes;
        ReadOnlyMemory<byte> monitor = AssembleMonitor(Path.Join(folder, MonitorSource), model).Sections[0].Bytes;
        ReadOnlyMemory<byte> basic = AssembleBasic(Path.Join(folder, BasicSource), model).Sections[0].Bytes;
        const int Second = BasicSecondStart - BasicStart;
        byte[] groms = [.. monitor.Span, .. basic.Span[..GromSize], .. basic.Span[Second..]];
        return new Ti99Roms(rom.Span, groms);
    }

    /// <summary>
    ///  Assembles the disk controller's DSR ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99Disk.asm</c> source.</param>
    /// <returns>The 8K assembly, from <c>&gt;4000</c>, byte-identical to the card's two chips.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDisk(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, Ti99PeripheralCard.DsrSpace);

    /// <summary>
    ///  Builds the disk controller's DSR ROM.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM's 8 KB from <c>&gt;4000</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildDisk(string? directory = null) =>
        AssembleDisk(Path.Join(SourceDirectory(directory), DiskSource)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the RS232 card's DSR ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99Rs232.asm</c> source.</param>
    /// <returns>The 4K assembly, from <c>&gt;4000</c>, byte-identical to the card's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleRs232(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, Ti99Rs232Card.DsrRomSize);

    /// <summary>
    ///  Builds the RS232 card's DSR ROM.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM's 4 KB from <c>&gt;4000</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildRs232(string? directory = null) =>
        AssembleRs232(Path.Join(SourceDirectory(directory), Rs232Source)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Adds the console ROM's source when the SDK's build of it is the ROM the console has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="rom">The console's ROM.</param>
    /// <param name="model">The console.</param>
    /// <returns>The ROM's assembly, or null when its source isn't there or isn't that ROM's.</returns>
    internal static AssemblyResult? AddConsole(
        DebugInfo debug,
        string? directory,
        ReadOnlySpan<byte> rom,
        Ti99Model model = Ti99Model.Ti994A) => Add(
            debug,
            Path.Join(SourceDirectory(directory), ConsoleSource),
            path => AssembleConsole(path, model),
            Ti99MemoryArea.Rom,
            rom);

    /// <summary>
    ///  Adds the source of the first of the console's GROMs, the monitor's, when the SDK's build of it is the GROM the
    ///  console has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="grom">The console's GROM 0.</param>
    /// <param name="model">The console. A 99/4A may have the 99/4QI's GROM, and the other way round.</param>
    internal static void AddMonitor(
        DebugInfo debug,
        string? directory,
        ReadOnlySpan<byte> grom,
        Ti99Model model = Ti99Model.Ti994A)
    {
        string source = Path.Join(SourceDirectory(directory), MonitorSource);
        ReadOnlySpan<Ti99Model> models = model == Ti99Model.Ti994
            ? [Ti99Model.Ti994]
            : [Ti99Model.Ti994A, Ti99Model.Ti994QI];

        foreach (Ti99Model candidate in models)
        {
            if (Add(debug, source, path => AssembleMonitor(path, candidate), Ti99GromArea.Grom, grom) is not null)
            {
                return;
            }
        }
    }

    /// <summary>
    ///  Adds the disk controller's source when the SDK's build of it is the ROM the card has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="rom">The card's DSR ROM.</param>
    internal static void AddDisk(DebugInfo debug, string? directory, ReadOnlySpan<byte> rom) =>
        Add(debug, Path.Join(SourceDirectory(directory), DiskSource), AssembleDisk, Ti99MemoryArea.DiskDsr, rom);

    /// <summary>
    ///  Adds the RS232 card's source when the SDK's build of it is the ROM the card has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="rom">The card's DSR ROM.</param>
    internal static void AddRs232(DebugInfo debug, string? directory, ReadOnlySpan<byte> rom) =>
        Add(debug, Path.Join(SourceDirectory(directory), Rs232Source), AssembleRs232, Ti99MemoryArea.Rs232Dsr, rom);

    private static AssemblyResult? Add(
        DebugInfo debug,
        string source,
        Func<string, AssemblyResult> assemble,
        Enum area,
        ReadOnlySpan<byte> rom)
    {
        if (!File.Exists(source)) { return null; }
        AssemblyResult result = assemble(source);
        if (!result.Sections[0].Bytes.Span.SequenceEqual(rom)) { return null; }
        debug.Add(new SourceMapModule(result, area));
        return result;
    }

    private static Dictionary<string, long> Symbols(Ti99Model model) => model switch
    {
        Ti99Model.Ti994 => new() { ["TI99_4"] = 1 },
        Ti99Model.Ti994QI => new() { ["QI"] = 1 },
        _ => []
    };

    private static AssemblyResult Assemble(
        string path,
        ushort origin,
        int size,
        string cpu = Tms9900Isa.Name,
        IReadOnlyDictionary<string, long>? symbols = null)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols ?? new Dictionary<string, long>()
        };

        AssemblySource source = new(File.ReadAllText(full), full);
        AssemblyResult result = SourceBuild.AssembleForMachine(source, options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(
                Environment.NewLine,
                result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
