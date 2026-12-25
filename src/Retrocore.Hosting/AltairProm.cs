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
/// <param name="Address">Where it is, and where it starts.</param>
/// <param name="Area">Its memory area.</param>
/// <param name="Bytes">Gets it from a machine's PROMs, empty when it is not fitted.</param>
/// <param name="Fit">Adds its bytes to a machine's PROMs.</param>
internal sealed record AltairProm(
    string Id,
    string Name,
    string Source,
    string Dump,
    ushort Address,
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
        AltairMemoryArea.Mbl,
        static roms => roms.Mbl,
        static (roms, bytes) => roms with { Mbl = bytes });

    /// <summary>
    ///  Gets every PROM, in the order a machine that has several starts at one: the first fitted.
    /// </summary>
    internal static IReadOnlyList<AltairProm> All { get; } = [Dbl, Mbl];

    /// <summary>
    ///  Gets a PROM by its name in the launch options.
    /// </summary>
    /// <param name="id">The name.</param>
    /// <returns>The PROM, or null for none of that name.</returns>
    internal static AltairProm? ById(string? id) => All.FirstOrDefault(prom => prom.Id == id);

    /// <summary>
    ///  Gets the PROMs' names as an option's error gives them, such as <c>dbl or mbl</c>.
    /// </summary>
    /// <param name="conjunction">The word before the last.</param>
    /// <returns>The names.</returns>
    internal static string Names(string conjunction) =>
        $"{string.Join(", ", All.SkipLast(1).Select(prom => prom.Id))} {conjunction} {All[^1].Id}";

    /// <summary>
    ///  Assembles the PROM's source.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <returns>The assembly, 256 bytes at <see cref="Address"/>.</returns>
    internal AssemblyResult Assemble(string path) => AltairSdkModules.Assemble(path, Address);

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
        return bytes.Length == AltairRoms.PromSize
            ? bytes
            : throw new InvalidDataException($"{Dump} is {bytes.Length} bytes, not {AltairRoms.PromSize}.");
    }
}
