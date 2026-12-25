// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Altair;

namespace Retrocore.Hosting;

/// <summary>
///  A boot PROM a launch can fit in the Altair, by its <c>proms</c> or <c>startProm</c> option.
/// </summary>
/// <param name="Id">Its name in the launch options, such as <c>dbl</c>.</param>
/// <param name="Name">Its name, such as <c>DBL</c>.</param>
/// <param name="Source">Its SDK source's file name.</param>
/// <param name="Dump">Its dump's file name.</param>
/// <param name="Address">Where it is.</param>
/// <param name="Size">Its size.</param>
/// <param name="Area">Its memory area.</param>
/// <param name="Bytes">Gets it from a machine's PROMs, empty when it is not fitted.</param>
/// <param name="Fit">Adds its bytes to a machine's PROMs.</param>
internal sealed record AltairProm(
    string Id,
    string Name,
    string Source,
    string Dump,
    ushort Address,
    int Size,
    AltairMemoryArea Area,
    Func<AltairRoms, ReadOnlyMemory<byte>> Bytes,
    Func<AltairRoms, byte[], AltairRoms> Fit)
{
    /// <summary>
    ///  MITS's disk boot loader, which boots the 88-DCDD's drive 0. Its dump is deramp.com's <c>DBL.HEX</c>.
    /// </summary>
    internal static AltairProm Dbl { get; } = new(
        "dbl",
        "DBL",
        AltairSdkModules.DblSource,
        "dbl.bin",
        AltairBus.DblAddress,
        AltairRoms.PromSize,
        AltairMemoryArea.Dbl,
        static roms => roms.Dbl,
        static (roms, bytes) => roms with { Dbl = bytes });

    /// <summary>
    ///  MITS's multi-boot loader, which loads a tape. Its dump is deramp.com's <c>MBL.HEX</c>.
    /// </summary>
    internal static AltairProm Mbl { get; } = new(
        "mbl",
        "MBL",
        AltairSdkModules.MblSource,
        "mbl.bin",
        AltairBus.MblAddress,
        AltairRoms.PromSize,
        AltairMemoryArea.Mbl,
        static roms => roms.Mbl,
        static (roms, bytes) => roms with { Mbl = bytes });

    /// <summary>
    ///  MITS's Minidisk boot loader, which boots the 88-MDS's drive 0. Its dump is deramp.com's <c>MDBL.HEX</c>.
    /// </summary>
    internal static AltairProm Mdbl { get; } = new(
        "mdbl",
        "MDBL",
        AltairSdkModules.MdblSource,
        "mdbl.bin",
        AltairBus.MdblAddress,
        AltairRoms.PromSize,
        AltairMemoryArea.Mdbl,
        static roms => roms.Mdbl,
        static (roms, bytes) => roms with { Mdbl = bytes });

    /// <summary>
    ///  An early version of DBL, which boots the 88-DCDD's drive 0. Its dump is deramp.com's <c>DBL33.HEX</c>.
    /// </summary>
    internal static AltairProm Dbl33 { get; } = new(
        "dbl33",
        "DBL 3.3",
        AltairSdkModules.Dbl33Source,
        "dbl33.bin",
        AltairBus.Dbl33Address,
        AltairRoms.PromSize,
        AltairMemoryArea.Dbl33,
        static roms => roms.Dbl33,
        static (roms, bytes) => roms with { Dbl33 = bytes });

    /// <summary>
    ///  The Turnkey Module's hard disk boot loader and its monitor, where it starts, as no hard disk is emulated. Its
    ///  dump is deramp.com's <c>HDBL.HEX</c>, with 0 where that has no byte.
    /// </summary>
    internal static AltairProm Hdbl { get; } = new(
        "hdbl",
        "HDBL",
        AltairSdkModules.HdblSource,
        "hdbl.bin",
        AltairBus.HdblAddress,
        AltairRoms.HdblSize,
        AltairMemoryArea.Hdbl,
        static roms => roms.Hdbl,
        static (roms, bytes) => roms with { Hdbl = bytes })
    {
        Start = AltairBus.HdblMonitorAddress
    };

    /// <summary>
    ///  Gets every PROM, in the order a machine that has several starts at one: the first fitted.
    /// </summary>
    internal static IReadOnlyList<AltairProm> All { get; } = [Dbl, Mdbl, Dbl33, Mbl, Hdbl];

    /// <summary>
    ///  Gets where it starts, which is <see cref="Address"/> unless given.
    /// </summary>
    internal ushort Start { get; private init; } = Address;

    /// <summary>
    ///  Gets a PROM by its name in the launch options.
    /// </summary>
    /// <param name="id">The name.</param>
    /// <returns>The PROM, or null for none of that name.</returns>
    internal static AltairProm? ById(string? id) => All.FirstOrDefault(prom => prom.Id == id);

    /// <summary>
    ///  Gets the PROMs' names as an option's error gives them, such as <c>dbl, mdbl, dbl33, mbl or hdbl</c>.
    /// </summary>
    /// <param name="conjunction">The word before the last.</param>
    /// <returns>The names.</returns>
    internal static string Names(string conjunction) =>
        $"{string.Join(", ", All.SkipLast(1).Select(prom => prom.Id))} {conjunction} {All[^1].Id}";

    /// <summary>
    ///  Assembles the PROM's source.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <returns>The assembly, <see cref="Size"/> bytes at <see cref="Address"/>.</returns>
    internal AssemblyResult Assemble(string path) => AltairSdkModules.Assemble(path, Address, Size);

    /// <summary>
    ///  Gets the PROM's source in a folder of them, or the SDK's where the folder has none: a folder can hold only the
    ///  sources someone edits.
    /// </summary>
    /// <param name="directory">The folder, or null for the SDK's.</param>
    /// <returns>The source's path.</returns>
    internal string SourceIn(string? directory)
    {
        string sdk = Path.Join(AltairSdkModules.RomDirectory, Source);
        if (directory is null) { return sdk; }
        string own = Path.Join(directory, Source);

        // A folder that is not there is a mistake, which reading the file reports.
        return File.Exists(own) || !Directory.Exists(directory) ? own : sdk;
    }

    /// <summary>
    ///  Reads the PROM's dump, which must be the whole PROM: <see cref="AltairRoms"/> takes an empty one as no PROM.
    /// </summary>
    /// <param name="folder">The dumps' folder.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="InvalidDataException">The dump is another size.</exception>
    internal byte[] ReadDump(string folder)
    {
        byte[] bytes = File.ReadAllBytes(Path.Join(folder, Dump));
        return bytes.Length == Size
            ? bytes
            : throw new InvalidDataException($"{Dump} is {bytes.Length} bytes, not {Size}.");
    }
}
