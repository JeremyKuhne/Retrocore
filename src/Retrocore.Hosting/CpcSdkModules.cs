// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Cpc;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the Amstrad CPC's firmware and Locomotive BASIC, byte-identical to the ROMs of the 464,
///  the 664 and the 6128.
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

    // Where the upper ROM is.
    private const int BasicOrigin = 0xC000;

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
    ///  The directory with the CPC's <c>Firmware</c> and <c>Basic</c> folders, or with a <c>Cpc</c> folder that has them,
    ///  or null for the SDK's beside the host.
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
    ///  Assembles the firmware.
    /// </summary>
    /// <param name="path">The <c>Firmware.asm</c> source.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 16K assembly at <c>$0000</c>, byte-identical to the computer's lower ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleFirmware(string path, CpcModel model) => Assemble(path, model, origin: 0);

    /// <summary>
    ///  Assembles Locomotive BASIC: 1.0 for the 464, and the 664's and the 6128's builds of 1.1.
    /// </summary>
    /// <param name="path">The <c>Basic.asm</c> source.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 16K assembly at <c>$C000</c>, byte-identical to the computer's upper ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBasic(string path, CpcModel model) => Assemble(path, model, BasicOrigin);

    /// <summary>
    ///  Adds the sources to a session's debug information when the machine runs the ROMs they assemble to: BASIC, the
    ///  firmware, and the part of it that the firmware copies to the RAM and runs there.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, as for <see cref="FirmwarePath"/>.</param>
    /// <param name="model">The computer.</param>
    /// <param name="firmware">The lower ROM the machine runs.</param>
    /// <param name="basic">The upper ROM the machine runs.</param>
    internal static void Add(
        DebugInfo debug,
        string? directory,
        CpcModel model,
        ReadOnlySpan<byte> firmware,
        ReadOnlySpan<byte> basic)
    {
        string source = FirmwarePath(directory);
        if (File.Exists(source))
        {
            AssemblyResult result = AssembleFirmware(source, model);
            if (result.Sections[0].Bytes.Span.SequenceEqual(firmware))
            {
                debug.Add(new SourceMapModule(result, CpcMemoryArea.Firmware, range: s_rom));
                debug.Add(new SourceMapModule(result, CpcMemoryArea.Ram, range: s_ram));
            }
        }

        source = BasicPath(directory);
        if (File.Exists(source))
        {
            AssemblyResult result = AssembleBasic(source, model);
            if (result.Sections[0].Bytes.Span.SequenceEqual(basic))
            {
                debug.Add(new SourceMapModule(result, CpcMemoryArea.Basic));
            }
        }
    }

    private static string SourcePath(string? directory, string folder, string name)
    {
        string own = Path.Join(directory ?? RomDirectory, folder, name);
        return directory is null || File.Exists(own) ? own : Path.Join(directory, "Cpc", folder, name);
    }

    private static AssemblyResult Assemble(string path, CpcModel model, int origin)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new("Z80", origin, CpcRoms.RomSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long> { ["MODEL"] = ModelNumber(model) }
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    // The source's MODEL for a computer.
    private static long ModelNumber(CpcModel model) => model switch
    {
        CpcModel.Cpc464 => 464,
        CpcModel.Cpc664 => 664,
        CpcModel.Cpc6128 => 6128,
        _ => throw new ArgumentOutOfRangeException(nameof(model), model, "There is no such CPC.")
    };
}
