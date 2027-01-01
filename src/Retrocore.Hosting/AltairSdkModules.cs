// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Altair;
using Retrocore.Machines.S100;

namespace Retrocore.Hosting;

/// <summary>
///  The Altair's boot PROMs as SDK sources: MITS's boot loaders for its disks (DBL, its early version, MDBL and HDBL) and
///  multi-boot loader (MBL), and North Star's boot PROM, on its disk controller.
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
    ///  The source of the boot PROM on North Star's single density disk controller.
    /// </summary>
    internal const string NorthStarSource = "NorthStarBoot.asm";

    /// <summary>
    ///  The source of the boot PROM on North Star's double density disk controller.
    /// </summary>
    internal const string NorthStarDoubleDensitySource = "NorthStarDoubleDensityBoot.asm";

    /// <summary>
    ///  Gets the symbol files of the Altair's own boot PROMs.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["AltairProm"],
        static directory => [.. AltairProm.All.Select(prom => prom.SourceIn(directory))],
        new() { ["altair"] = "AltairProm" });

    /// <summary>
    ///  Gets the symbol files of the S-100 cards' boot PROMs, which more than one machine can have.
    /// </summary>
    internal static RomSymbolSet CardSymbols { get; } = new(
        "Symbols",
        ["NorthStarMdsA", "NorthStarMdsAD"],
        static directory => [SourceIn(directory, NorthStarSource), SourceIn(directory, NorthStarDoubleDensitySource)],
        []);

    /// <summary>
    ///  Gets the folder of the Altair's own sources in the SDK.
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
    ///  Gets a PROM's source in a folder of them, or the SDK's where the folder has none: a folder can hold only the
    ///  sources someone edits. The folder may be laid out as the SDK's, with the machines' folders in it, or be the
    ///  Altair's there, with the S-100 cards' beside it.
    /// </summary>
    /// <param name="directory">The folder, or null for the SDK's.</param>
    /// <param name="source">The source's file name.</param>
    /// <returns>The source's path.</returns>
    internal static string SourceIn(string? directory, string source)
    {
        string folder = IsCard(source) ? "S100" : "Altair";
        string sdk = Path.Join(SdkModules.RomDirectory, folder, source);
        if (directory is null) { return sdk; }
        string own = Path.Join(directory, source);

        // A folder that is not there is a mistake, which reading the file reports.
        if (SdkFiles.Exists(own) || !SdkFiles.DirectoryExists(directory)) { return own; }
        string within = Path.Join(directory, folder, source);
        if (SdkFiles.Exists(within)) { return within; }
        string beside = Path.GetFullPath(Path.Join(directory, "..", folder, source));
        return SdkFiles.Exists(beside) ? beside : sdk;
    }

    /// <summary>
    ///  Assembles the boot PROM of North Star's single density disk controller.
    /// </summary>
    /// <param name="directory">A folder that may have its source, or null for the SDK's.</param>
    /// <returns>The assembly, 256 bytes at $E900.</returns>
    internal static AssemblyResult AssembleNorthStar(string? directory = null) =>
        Assemble(SourceIn(directory, NorthStarSource), NorthStarController.BootAddress, NorthStarController.PromSize);

    /// <summary>
    ///  Assembles the boot PROM of North Star's double density disk controller.
    /// </summary>
    /// <param name="directory">A folder that may have its source, or null for the SDK's.</param>
    /// <returns>The assembly, 256 bytes at $E800.</returns>
    internal static AssemblyResult AssembleNorthStarDoubleDensity(string? directory = null) =>
        Assemble(
            SourceIn(directory, NorthStarDoubleDensitySource),
            NorthStarDoubleDensityController.BootAddress,
            NorthStarDoubleDensityController.PromSize);

    /// <summary>
    ///  Gets the assembly whose lines and names are for a North Star single density controller's boot PROM.
    /// </summary>
    /// <param name="debug">The session's modules, whose notices say how a source of the user's is used.</param>
    /// <param name="directory">A folder that may have its source, or null for the SDK's.</param>
    /// <param name="card">The card.</param>
    /// <param name="area">The machine's memory area for the card's ROM.</param>
    /// <returns>The assembly (<see cref="SdkRomPart"/>), or null when the card has another PROM.</returns>
    internal static AssemblyResult? FindNorthStar(DebugInfo debug, string? directory, NorthStarController card, Enum area) => FindCard(
        debug,
        NamesIn(directory, NorthStarSource),
        card,
        area,
        NorthStarController.BootAddress,
        NorthStarController.PromSize);

    /// <summary>
    ///  Gets the assembly whose lines and names are for a North Star double density controller's boot PROM.
    /// </summary>
    /// <inheritdoc cref="FindNorthStar(DebugInfo, string?, NorthStarController, Enum)"/>
    internal static AssemblyResult? FindNorthStar(
        DebugInfo debug,
        string? directory,
        NorthStarDoubleDensityController card,
        Enum area) => FindCard(
            debug,
            NamesIn(directory, NorthStarDoubleDensitySource),
            card,
            area,
            NorthStarDoubleDensityController.BootAddress,
            NorthStarDoubleDensityController.PromSize);

    /// <summary>
    ///  Gets the assembly whose lines and names are for one of the Altair's own PROMs.
    /// </summary>
    /// <inheritdoc cref="FindNorthStar(DebugInfo, string?, NorthStarController, Enum)"/>
    /// <param name="prom">The PROM.</param>
    /// <param name="bytes">What the machine has in it.</param>
    internal static AssemblyResult? FindProm(DebugInfo debug, string? directory, AltairProm prom, ReadOnlySpan<byte> bytes)
    {
        string source = NamesIn(directory, prom.Source);
        return SdkRomPart.Find(
            debug,
            Symbols,
            Path.GetDirectoryName(source) ?? "",
            prom.Source,
            prom.Assemble,
            prom.Area,
            bytes,
            prom.Address,
            I8080Isa.Name);
    }

    // A PROM's source, which is missing from a folder that has only the symbol files. One with some of the sources takes the
    // others from the SDK.
    private static string NamesIn(string? directory, string source)
    {
        bool isCard = IsCard(source);
        string within = Path.Join(directory, isCard ? "S100" : "Altair");
        string[] sources = isCard ? [NorthStarSource, NorthStarDoubleDensitySource] : [.. AltairProm.All.Select(prom => prom.Source)];
        return directory is not null
            && !SdkFiles.Exists(Path.Join(directory, source))
            && SdkFiles.DirectoryExists(Path.Join(within, (isCard ? CardSymbols : Symbols).Folder))
            && !sources.Any(name => SdkFiles.Exists(Path.Join(within, name)))
                ? Path.Join(within, source)
                : SourceIn(directory, source);
    }

    // Whether a source is of an S-100 card's PROM, in their folder.
    private static bool IsCard(string source) => source is NorthStarSource or NorthStarDoubleDensitySource;

    private static AssemblyResult? FindCard(DebugInfo debug, string source, IS100Card card, Enum area, int start, int size)
    {
        byte[] prom = [.. Enumerable.Range(start, size).Select(address => card.Peek((ushort)address))];
        return SdkRomPart.Find(
            debug,
            CardSymbols,
            Path.GetDirectoryName(source) ?? "",
            Path.GetFileName(source),
            path => Assemble(path, start, size),
            area,
            prom,
            start,
            I8080Isa.Name);
    }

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
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full))
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
