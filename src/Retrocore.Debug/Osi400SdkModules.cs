// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Debug;

/// <summary>
///  Builds Retrocore's replacement Model 400 serial monitor.
/// </summary>
internal static class Osi400SdkModules
{
    /// <summary>
    ///  The independently written monitor's source file.
    /// </summary>
    internal const string MonitorSource = "Model400Monitor.asm";

    /// <summary>
    ///  The OSI 65A monitor's source file.
    /// </summary>
    internal const string Monitor65ASource = "Monitor65A.asm";

    /// <summary>
    ///  The OSI 68A monitor's source file.
    /// </summary>
    internal const string Monitor68ASource = "Monitor68A2.asm";

    /// <summary>
    ///  Gets the replacement monitor's source directory beside the debug host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "OhioScientific");

    /// <summary>
    ///  Gets the OSI PROM sources' directory beside the debug host.
    /// </summary>
    internal static string OsiRomDirectory => Path.Join(SdkModules.RomDirectory, "Osi");

    /// <summary>
    ///  Assembles the replacement monitor into its 256-byte PROM.
    /// </summary>
    /// <param name="path">The monitor source.</param>
    /// <returns>The assembly.</returns>
    internal static AssemblyResult AssembleMonitor(string path) =>
        AssembleMonitor(path, "Mos6502", 0xFE00, new Dictionary<string, long>());

    /// <summary>
    ///  Assembles a Model 400 monitor into its PROM.
    /// </summary>
    /// <param name="path">The monitor source.</param>
    /// <param name="cpu">The CPU.</param>
    /// <param name="origin">The PROM's address.</param>
    /// <param name="symbols">The monitor's build symbols.</param>
    /// <returns>The assembly.</returns>
    internal static AssemblyResult AssembleMonitor(
        string path,
        string cpu,
        int origin,
        IReadOnlyDictionary<string, long> symbols)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(cpu, origin, 0x100)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
