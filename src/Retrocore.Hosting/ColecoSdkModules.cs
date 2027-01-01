// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Coleco;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for OS7, the ColecoVision's ROM (and the Adam's), byte-identical to the NTSC chip (or,
///  with PAL set, the PAL one), for the Adam's EOS, byte-identical to the first half of its chip, for SmartWriter,
///  byte-identical to its three ROMs and the second half of EOS's chip, for SmartBASIC, byte-identical to the
///  program its Data Pack loads, and for the firmware of the Adam's ADAMnet master, keyboard, printer, Digital Data
///  Pack and disk drive 6801s, each byte-identical to its ROM.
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
    ///  Gets SmartWriter's source file name.
    /// </summary>
    internal const string SmartWriterSource = "SmartWriter.asm";

    /// <summary>
    ///  Gets SmartBASIC's source file name.
    /// </summary>
    internal const string SmartBasicSource = "SmartBasic.asm";

    /// <summary>
    ///  Gets the ADAMnet master firmware's source file name.
    /// </summary>
    internal const string MasterSource = "Master.asm";

    /// <summary>
    ///  Gets the keyboard firmware's source file name.
    /// </summary>
    internal const string KeyboardSource = "Keyboard.asm";

    /// <summary>
    ///  Gets the printer firmware's source file name.
    /// </summary>
    internal const string PrinterSource = "Printer.asm";

    /// <summary>
    ///  Gets the Digital Data Pack firmware's source file name.
    /// </summary>
    internal const string DataPackSource = "DataPack.asm";

    /// <summary>
    ///  Gets the disk drive firmware's source file name.
    /// </summary>
    internal const string DiskSource = "Disk.asm";

    /// <summary>
    ///  Gets where a 2K 6801 firmware ROM is: the top of the 6801's memory.
    /// </summary>
    internal const int FirmwareOrigin = 0xF800;

    /// <summary>
    ///  Gets where the disk drive's 4K firmware ROM is: the top of the 6801's memory.
    /// </summary>
    internal const int DiskFirmwareOrigin = 0xF000;

    /// <summary>
    ///  Gets the size of SmartWriter: its three 8K ROMs and the second half of EOS's chip, the lower 32K at power-on.
    /// </summary>
    internal const int SmartWriterImageSize = 0x8000;

    /// <summary>
    ///  Gets where SmartBASIC runs: its Data Pack's boot block loads it there.
    /// </summary>
    internal const int SmartBasicOrigin = 0x0100;

    /// <summary>
    ///  Gets the size of SmartBASIC: the 28 1K blocks of its file, <c>BASICPGM</c>.
    /// </summary>
    internal const int SmartBasicSize = 0x7000;

    /// <summary>
    ///  Gets where EOS runs: SmartWriter copies it to RAM there.
    /// </summary>
    internal const int EosOrigin = 0xE000;

    /// <summary>
    ///  Gets the size of EOS: the first half of its 16K chip.
    /// </summary>
    internal const int EosSize = 0x2000;

    // The sources of ROMs.
    private static readonly string[] s_sources =
    [
        Os7Source, EosSource, SmartWriterSource, MasterSource, KeyboardSource, PrinterSource, DataPackSource, DiskSource
    ];

    /// <summary>
    ///  Gets the symbol files of OS7, of the Adam's EOS and SmartWriter, and of its 6801s' firmware. The NTSC and the PAL OS7
    ///  have the same names.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["ColecoRom", "AdamRom"],
        static directory => [.. s_sources.Select(source => Path.Join(SourceDirectory(directory), source))],
        new() { ["colecovision"] = "ColecoRom", ["adam"] = "AdamRom" });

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
        return SdkFiles.Exists(Path.Join(directory, Os7Source)) || SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder))
            ? directory
            : Path.Join(directory, "Coleco");
    }

    /// <summary>
    ///  Assembles OS7, the NTSC chip or, with <c>PAL</c> set to 1, the PAL one.
    /// </summary>
    /// <param name="path">The <c>Os7.asm</c> source.</param>
    /// <param name="pal">True for the PAL OS7.</param>
    /// <returns>The 8K assembly, byte-identical to the NTSC or PAL OS7 ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleOs7(string path, bool pal = false) =>
        Assemble(path, 0, ColecoRoms.Os7Size, symbols: new Dictionary<string, long> { ["PAL"] = pal ? 1 : 0 });

    /// <summary>
    ///  Builds the Adam's whole ROM set from the SDK's sources: OS7, SmartWriter's three ROMs, the EOS chip (EOS and
    ///  SmartWriter's last 8K) and the 6801s' firmware, each byte-identical to MAME's dump.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The ROMs, with the Digital Data Pack drive, the disk drives and the printer.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static AdamRoms BuildAdamRoms(string? directory)
    {
        string sources = SourceDirectory(directory);
        byte[] Build(string name, Func<string, AssemblyResult> assemble) =>
            assemble(Path.Join(sources, name)).Sections[0].Bytes.ToArray();

        byte[] smartWriter = Build(SmartWriterSource, AssembleSmartWriter);
        int low = AdamRoms.SmartWriterSize;
        return new(
            Build(Os7Source, path => AssembleOs7(path)),
            smartWriter.AsSpan(0, low),
            [.. Build(EosSource, AssembleEos), .. smartWriter.AsSpan(low)],
            Build(MasterSource, AssembleMaster),
            Build(KeyboardSource, AssembleKeyboard),
            Build(DataPackSource, AssembleDataPack),
            Build(DiskSource, AssembleDisk),
            Build(PrinterSource, AssemblePrinter));
    }

    /// <summary>
    ///  Assembles EOS.
    /// </summary>
    /// <param name="path">The <c>Eos.asm</c> source.</param>
    /// <returns>The 8K assembly at <see cref="EosOrigin"/>, byte-identical to the first half of EOS's chip.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleEos(string path) => Assemble(path, EosOrigin, EosSize);

    /// <summary>
    ///  Assembles SmartWriter.
    /// </summary>
    /// <param name="path">The <c>SmartWriter.asm</c> source.</param>
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to SmartWriter's ROMs.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleSmartWriter(string path) => Assemble(path, 0, SmartWriterImageSize);

    /// <summary>
    ///  Assembles SmartBASIC.
    /// </summary>
    /// <param name="path">The <c>SmartBasic.asm</c> source.</param>
    /// <returns>The 28K assembly at <see cref="SmartBasicOrigin"/>, byte-identical to the file BASICPGM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleSmartBasic(string path) => Assemble(path, SmartBasicOrigin, SmartBasicSize);

    /// <summary>
    ///  Assembles the ADAMnet master 6801's firmware.
    /// </summary>
    /// <param name="path">The <c>Master.asm</c> source.</param>
    /// <returns>The 2K assembly at <see cref="FirmwareOrigin"/>, byte-identical to the master's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMaster(string path) =>
        Assemble(path, FirmwareOrigin, AdamRoms.MicrocontrollerSize, "M6801");

    /// <summary>
    ///  Assembles the keyboard 6801's firmware.
    /// </summary>
    /// <param name="path">The <c>Keyboard.asm</c> source.</param>
    /// <returns>The 2K assembly at <see cref="FirmwareOrigin"/>, byte-identical to the keyboard's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKeyboard(string path) =>
        Assemble(path, FirmwareOrigin, AdamRoms.MicrocontrollerSize, "M6801");

    /// <summary>
    ///  Assembles the printer 6801's firmware.
    /// </summary>
    /// <param name="path">The <c>Printer.asm</c> source.</param>
    /// <returns>The 2K assembly at <see cref="FirmwareOrigin"/>, byte-identical to the printer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssemblePrinter(string path) =>
        Assemble(path, FirmwareOrigin, AdamRoms.MicrocontrollerSize, "M6801");

    /// <summary>
    ///  Assembles the Digital Data Pack drives' 6801 firmware.
    /// </summary>
    /// <param name="path">The <c>DataPack.asm</c> source.</param>
    /// <returns>The 2K assembly at <see cref="FirmwareOrigin"/>, byte-identical to the data drives' ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDataPack(string path) =>
        Assemble(path, FirmwareOrigin, AdamRoms.MicrocontrollerSize, "M6801");

    /// <summary>
    ///  Assembles the disk drive's 6801 firmware.
    /// </summary>
    /// <param name="path">The <c>Disk.asm</c> source.</param>
    /// <returns>The 4K assembly at <see cref="DiskFirmwareOrigin"/>, byte-identical to the disk drive's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDisk(string path) =>
        Assemble(path, DiskFirmwareOrigin, AdamRoms.DiskSize, "M6801");

    private static AssemblyResult Assemble(
        string path,
        int origin,
        int size,
        string cpu = "Z80",
        IReadOnlyDictionary<string, long>? symbols = null)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols ?? new Dictionary<string, long>()
        };

        AssemblySource source = new(SdkFiles.ReadAllText(full), full);
        AssemblyResult result = SourceBuild.AssembleForMachine(source, options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Adds OS7's lines and names to a session's debug information, as <see cref="SdkRomPart.Find{T}"/> has them for the
    ///  machine's.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="os7">The OS7 the machine runs.</param>
    /// <param name="area">The memory area OS7 is in.</param>
    internal static void AddOs7(DebugInfo debug, string? directory, ReadOnlySpan<byte> os7, Enum area)
    {
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            SourceDirectory(directory),
            Os7Source,
            [false, true],
            AssembleOs7,
            area,
            os7);

        if (result is not null) { debug.Add(new SourceMapModule(result, area)); }
    }

    /// <summary>
    ///  Adds a 6801's firmware's lines and names, as <see cref="SdkRomPart.Find{T}"/> has them for the ROM the 6801 has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="source">The source's file name, such as <see cref="KeyboardSource"/>.</param>
    /// <param name="assemble">Assembles the source.</param>
    /// <param name="memory">The 6801's memory, which holds the ROM.</param>
    /// <param name="origin">Where the ROM starts in the 6801's address space.</param>
    /// <param name="size">The ROM's size.</param>
    /// <param name="area">The area that names the 6801's memory.</param>
    internal static void AddFirmware(
        DebugInfo debug,
        string? directory,
        string source,
        Func<string, AssemblyResult> assemble,
        IDebugMemory memory,
        int origin,
        int size,
        Enum area)
    {
        byte[] rom = [.. Enumerable.Range(origin, size).Select(address => memory.Peek((uint)address))];
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            SourceDirectory(directory),
            source,
            assemble,
            area,
            rom,
            origin,
            "M6801");

        if (result is not null) { debug.Add(new SourceMapModule(result, area)); }
    }

    /// <summary>
    ///  Adds EOS's lines and names to a session's debug information, as <see cref="SdkRomPart.Find{T}"/> has them for the
    ///  Adam's. EOS runs from RAM, where SmartWriter copies it, so they apply wherever memory holds its bytes.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="eos">The EOS chip, 16K: EOS is its first half.</param>
    internal static void AddEos(DebugInfo debug, string? directory, ReadOnlySpan<byte> eos)
    {
        if (eos.Length < EosSize) { return; }
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            SourceDirectory(directory),
            EosSource,
            AssembleEos,
            AdamMemoryArea.Eos,
            eos[..EosSize],
            EosOrigin);

        if (result is not null) { debug.Add(new SourceMapModule(result, area: null)); }
    }

    /// <summary>
    ///  Adds SmartWriter's lines and names to a session's debug information, as <see cref="SdkRomPart.Find{T}"/> has them
    ///  for the Adam's. They apply wherever memory holds its bytes, which covers the code it copies to RAM.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="smartWriter">SmartWriter's three 8K ROMs.</param>
    /// <param name="eos">The EOS chip, 16K: its second half is SmartWriter's last 8K.</param>
    internal static void AddSmartWriter(
        DebugInfo debug,
        string? directory,
        ReadOnlySpan<byte> smartWriter,
        ReadOnlySpan<byte> eos)
    {
        int low = AdamRoms.SmartWriterSize;
        if (smartWriter.Length != low || eos.Length < EosSize + SmartWriterImageSize - low) { return; }
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            Symbols,
            SourceDirectory(directory),
            SmartWriterSource,
            AssembleSmartWriter,
            AdamMemoryArea.SmartWriter,
            [.. smartWriter, .. eos[EosSize..(EosSize + SmartWriterImageSize - low)]]);

        if (result is not null) { debug.Add(new SourceMapModule(result, area: null)); }
    }
}
