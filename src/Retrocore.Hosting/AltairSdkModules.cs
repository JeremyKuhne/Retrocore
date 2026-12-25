// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Altair;

namespace Retrocore.Hosting;

/// <summary>
///  The Altair's boot PROMs as SDK sources: MITS's boot loaders for its disks (DBL, its early version, MDBL and HDBL) and
///  multi-boot loader (MBL).
/// </summary>
internal static class AltairSdkModules
{
    /// <summary>
    ///  The DBL PROM's source.
    /// </summary>
    internal const string DblSource = "Dbl.asm";

    /// <summary>
    ///  The MBL PROM's source.
    /// </summary>
    internal const string MblSource = "Mbl.asm";

    /// <summary>
    ///  The MDBL PROM's source.
    /// </summary>
    internal const string MdblSource = "Mdbl.asm";

    /// <summary>
    ///  The early DBL PROM's source.
    /// </summary>
    internal const string Dbl33Source = "Dbl33.asm";

    /// <summary>
    ///  The HDBL PROMs' source.
    /// </summary>
    internal const string HdblSource = "Hdbl.asm";

    /// <summary>
    ///  Gets the folder of the sources in the SDK.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Altair");

    /// <summary>
    ///  Builds PROMs from a folder of their sources, each the folder lacks from the SDK's.
    /// </summary>
    /// <param name="proms">The PROMs to build.</param>
    /// <param name="directory">The folder, or null for the SDK's.</param>
    /// <returns>The PROMs asked for.</returns>
    internal static AltairRoms Build(IEnumerable<AltairProm> proms, string? directory = null) =>
        proms.Aggregate(
            new AltairRoms(),
            (roms, prom) => prom.Fit(roms, prom.Assemble(prom.SourceIn(directory)).Sections[0].Bytes.ToArray()));

    /// <summary>
    ///  Assembles a PROM's source.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="origin">Where the PROM is.</param>
    /// <param name="size">Its size.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source does not assemble.</exception>
    internal static AssemblyResult Assemble(string path, int origin, int size)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(I8080Isa.Name, origin, size)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
