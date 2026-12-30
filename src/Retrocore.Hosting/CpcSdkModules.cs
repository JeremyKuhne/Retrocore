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
    ///  that has them, or null for the SDK's beside the host.
    /// </param>
    /// <returns>The path.</returns>
    internal static string FirmwarePath(string? directory) => SourcePath(directory, "Firmware", Firmware);

    /// <summary>
    ///  Gets the path of Locomotive BASIC's source.
    /// </summary>
    /// <param name="directory">The directory, as for <see cref="FirmwarePath"/>.</param>
    /// <returns>The path.</returns>
    internal static string BasicPath(string? directory) => SourcePath(directory, "Basic", Basic);

    /// <summary>
    ///  Gets the path of the disk interface's source.
    /// </summary>
    /// <param name="directory">The directory, as for <see cref="FirmwarePath"/>.</param>
    /// <returns>The path.</returns>
    internal static string AmsdosPath(string? directory) => SourcePath(directory, "Amsdos", Amsdos);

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
    ///  Adds the sources to a session's debug information when the machine runs the ROMs they assemble to: the
    ///  firmware, the part of it that it copies to the RAM and runs there, BASIC, and the disk interface's.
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
        string source = FirmwarePath(directory);
        if (SdkFiles.Exists(source))
        {
            AssemblyResult result = AssembleFirmware(source, model);
            if (result.Sections[0].Bytes.Span.SequenceEqual(firmware))
            {
                debug.Add(new SourceMapModule(result, CpcMemoryArea.Firmware, range: s_rom));
                debug.Add(new SourceMapModule(result, CpcMemoryArea.Ram, range: s_ram));
            }
        }

        source = BasicPath(directory);
        if (SdkFiles.Exists(source))
        {
            AssemblyResult result = AssembleBasic(source, model);
            if (result.Sections[0].Bytes.Span.SequenceEqual(basic))
            {
                debug.Add(new SourceMapModule(result, CpcMemoryArea.Basic));
            }
        }

        source = AmsdosPath(directory);
        if (!disk.IsEmpty && SdkFiles.Exists(source))
        {
            AssemblyResult result = AssembleAmsdos(source);
            if (result.Sections[0].Bytes.Span.SequenceEqual(disk))
            {
                debug.Add(new SourceMapModule(result, CpcMemoryArea.DiskRom));
            }
        }
    }

    private static string SourcePath(string? directory, string folder, string name)
    {
        string own = Path.Join(directory ?? RomDirectory, folder, name);
        return directory is null || SdkFiles.Exists(own) ? own : Path.Join(directory, "Cpc", folder, name);
    }

    private static AssemblyResult Assemble(string path, int origin, Dictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin, CpcRoms.RomSize)
        {
            SourceResolver = new SdkSourceResolver(),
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
