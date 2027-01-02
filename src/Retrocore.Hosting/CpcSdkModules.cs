// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Cpc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the Amstrad CPC's firmware and Locomotive BASIC, byte-identical to the ROMs of the 464,
///  the 664 and the 6128, and for the disk interface's ROM with AMSDOS, which is the same for all three.
/// </summary>
internal static class CpcSdkModules
{
    /// <summary>
    ///  Gets the file name of the firmware's source, which includes the others.
    /// </summary>
    internal const string Firmware = "Firmware.asm";

    /// <summary>
    ///  Gets the file name of Locomotive BASIC's source, which includes the others.
    /// </summary>
    internal const string Basic = "Basic.asm";

    /// <summary>
    ///  Gets the file name of the disk interface's source, which includes the others.
    /// </summary>
    internal const string Amsdos = "Amsdos.asm";

    // The sources from the folder of ROMs, whose parts are in folders of their own.
    private static readonly string s_firmware = Path.Join("Firmware", Firmware);
    private static readonly string s_basic = Path.Join("Basic", Basic);
    private static readonly string s_amsdos = Path.Join("Amsdos", Amsdos);

    /// <summary>
    ///  Gets the symbol files of the three computers' ROMs. The disk interface's ROM is the same for all, and has the first's
    ///  name.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["Cpc464", "Cpc664", "Cpc6128"],
        static directory =>
        [
            SourcePath(directory, s_firmware),
            SourcePath(directory, s_basic),
            SourcePath(directory, s_amsdos)
        ],
        new() { ["cpc464"] = "Cpc464", ["cpc664"] = "Cpc664", ["cpc6128"] = "Cpc6128" });

    // Where the upper ROMs are.
    private const int UpperOrigin = 0xC000;

    // The high kernel, which the firmware copies to the RAM, is assembled for the last of these addresses.
    private static readonly (int First, int Last) s_rom = (0, CpcRoms.RomSize - 1);
    private static readonly (int First, int Last) s_ram = (0xB900, 0xBAFF);

    /// <summary>
    ///  Gets the SDK's CPC ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Cpc");

    /// <summary>
    ///  Gets the path of the firmware's source.
    /// </summary>
    /// <param name="directory">
    ///  The directory with the CPC's <c>Firmware</c>, <c>Basic</c> and <c>Amsdos</c> folders, or with a <c>Cpc</c> folder
    ///  that has those the directory lacks, or null for the SDK's beside the host.
    /// </param>
    /// <returns>The path.</returns>
    internal static string FirmwarePath(string? directory) => SourcePath(directory, s_firmware);

    /// <summary>
    ///  Gets the path of Locomotive BASIC's source.
    /// </summary>
    /// <param name="directory">The directory, as for <see cref="FirmwarePath"/>.</param>
    /// <returns>The path.</returns>
    internal static string BasicPath(string? directory) => SourcePath(directory, s_basic);

    /// <summary>
    ///  Gets the path of the disk interface's source.
    /// </summary>
    /// <param name="directory">The directory, as for <see cref="FirmwarePath"/>.</param>
    /// <returns>The path.</returns>
    internal static string AmsdosPath(string? directory) => SourcePath(directory, s_amsdos);

    /// <summary>
    ///  Builds a computer's ROMs.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, as for <see cref="FirmwarePath"/>.</param>
    /// <param name="model">The computer.</param>
    /// <param name="disks">Whether it has a disk interface.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    /// <exception cref="IOException">A source is missing.</exception>
    internal static CpcRoms Build(string? directory, CpcModel model, bool disks) => new(
        [
            .. AssembleFirmware(FirmwarePath(directory), model).Sections[0].Bytes.Span,
            .. AssembleBasic(BasicPath(directory), model).Sections[0].Bytes.Span
        ],
        disks ? AssembleAmsdos(AmsdosPath(directory)).Sections[0].Bytes.Span : []);

    /// <summary>
    ///  Assembles the firmware.
    /// </summary>
    /// <param name="path">The <c>Firmware.asm</c> source.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 16K assembly at <c>$0000</c>, byte-identical to the computer's lower ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleFirmware(string path, CpcModel model) =>
        Assemble(path, origin: 0, ModelSymbol(model));

    /// <summary>
    ///  Assembles Locomotive BASIC: 1.0 for the 464, and the 664's and the 6128's builds of 1.1.
    /// </summary>
    /// <param name="path">The <c>Basic.asm</c> source.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 16K assembly at <c>$C000</c>, byte-identical to the computer's upper ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBasic(string path, CpcModel model) =>
        Assemble(path, UpperOrigin, ModelSymbol(model));

    /// <summary>
    ///  Assembles the disk interface's ROM: AMSDOS, the BIOS of CP/M 2.2 and Dr. LOGO's routines.
    /// </summary>
    /// <param name="path">The <c>Amsdos.asm</c> source.</param>
    /// <returns>The 16K assembly at <c>$C000</c>, byte-identical to the ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleAmsdos(string path) => Assemble(path, UpperOrigin, []);

    /// <summary>
    ///  Adds the ROMs' lines and names to a session's debug information, as <see cref="SdkRomPart.Find{T}"/> has them for the
    ///  ROMs the machine runs: the firmware, the part of it that it copies to the RAM and runs there, BASIC, and the disk
    ///  interface's.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, as for <see cref="FirmwarePath"/>.</param>
    /// <param name="model">The computer.</param>
    /// <param name="firmware">The lower ROM the machine runs.</param>
    /// <param name="basic">BASIC's ROM in the machine.</param>
    /// <param name="disk">The disk interface's ROM in the machine, or nothing.</param>
    internal static void Add(
        DebugInfo debug,
        string? directory,
        CpcModel model,
        ReadOnlySpan<byte> firmware,
        ReadOnlySpan<byte> basic,
        ReadOnlySpan<byte> disk)
    {
        if (Find(s_firmware, path => AssembleFirmware(path, model), CpcMemoryArea.Firmware, firmware, 0) is { } lower)
        {
            debug.Add(new SourceMapModule(lower, CpcMemoryArea.Firmware, range: s_rom));
            AddHighKernel(debug, lower);
        }

        if (Find(s_basic, path => AssembleBasic(path, model), CpcMemoryArea.Basic, basic, UpperOrigin) is { } upper)
        {
            debug.Add(new SourceMapModule(upper, CpcMemoryArea.Basic));
        }

        if (!disk.IsEmpty && Find(s_amsdos, AssembleAmsdos, CpcMemoryArea.DiskRom, disk, UpperOrigin) is { } amsdos)
        {
            debug.Add(new SourceMapModule(amsdos, CpcMemoryArea.DiskRom));
        }

        AssemblyResult? Find(string source, Func<string, AssemblyResult> assemble, CpcMemoryArea area, ReadOnlySpan<byte> rom, int origin) =>
            SdkRomPart.Find(debug, Symbols, SourceDirectory(directory, source), source, assemble, area, rom, origin);
    }

    /// <summary>
    ///  Adds the part of the firmware that it copies to the RAM, where it runs there.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="firmware">The assembled firmware.</param>
    internal static void AddHighKernel(DebugInfo debug, AssemblyResult firmware) =>
        debug.Add(new SourceMapModule(firmware, CpcMemoryArea.Ram, range: s_ram));

    // A part's source in the folder given, if that has it, else in its Cpc folder.
    private static string SourcePath(string? directory, string source) => Path.Join(SourceDirectory(directory, source), source);

    // The folder with the part's folder, or with the symbol files.
    private static string SourceDirectory(string? directory, string source)
    {
        if (directory is null) { return RomDirectory; }
        string within = Path.Join(directory, "Cpc");
        return SdkFiles.Exists(Path.Join(directory, source))
            || (!SdkFiles.Exists(Path.Join(within, source)) && SdkFiles.DirectoryExists(Path.Join(directory, Symbols.Folder)))
                ? directory
                : within;
    }

    private static AssemblyResult Assemble(string path, int origin, Dictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin, CpcRoms.RomSize)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    private static Dictionary<string, long> ModelSymbol(CpcModel model) => new() { ["MODEL"] = ModelNumber(model) };

    // The source's MODEL for a computer.
    private static long ModelNumber(CpcModel model) => model switch
    {
        CpcModel.Cpc464 => 464,
        CpcModel.Cpc664 => 664,
        CpcModel.Cpc6128 => 6128,
        _ => throw new ArgumentOutOfRangeException(nameof(model), model, "There is no such CPC.")
    };
}
