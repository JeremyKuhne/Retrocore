// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

/// <summary>
///  The ROM library's ROMs of a Commodore machine and the drives on its serial bus.
/// </summary>
internal sealed class CommodoreRomLibrary
{
    private readonly RomSelector _selector;
    private readonly SortedDictionary<int, RomSelection> _drives = [];
    private bool _mayMiss;

    private CommodoreRomLibrary(JsonObject args, RomSelector selector)
    {
        _selector = selector;
        _mayMiss = LaunchRoms.MayMiss(args);
        HasDrives = string.IsNullOrWhiteSpace(args.String("driveRomDirectory"));
    }

    /// <summary>
    ///  Gets a launch's.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="sources">Where the sources of Retrocore's own builds are.</param>
    /// <returns>
    ///  It, or null when the launch names its ROMs the old way, by <c>roms</c> as text or a <c>romDirectory</c>.
    /// </returns>
    internal static CommodoreRomLibrary? For(JsonObject args, CommodoreSources sources)
    {
        bool isOld = args["roms"] is not (null or JsonObject) || !string.IsNullOrWhiteSpace(args.String("romDirectory"));
        if (isOld) { return null; }
        bool isOwn = args.FullPath("sdkRoms") is not null || SdkModules.DefaultDirectory is not null;
        Func<string, byte[]> build = CommodoreSdkRoms.Builder(sources);
        return new(args, new(LaunchRoms.Catalog(args), args.Object("roms"), [.. LaunchRoms.Places(args).Select(Source)]));

        IRomSource Source(RomPlace place) => place.Path is { } path
            ? new RomFolderSource(path, RomScanner.BuiltIn)
            : new RomSdkSource(build, isOwn, name => CommodoreSdkRoms.HasSources(name, sources));
    }

    /// <summary>
    ///  Gets the known ROMs and sets.
    /// </summary>
    internal RomCatalog Catalog => _selector.Catalog;

    /// <summary>
    ///  Gets the machine's own ROMs, once they are chosen.
    /// </summary>
    internal RomSelection? Board { get; private set; }

    /// <summary>
    ///  Gets whether the drives' ROMs come from the library too, rather than from a <c>driveRomDirectory</c>.
    /// </summary>
    internal bool HasDrives { get; }

    /// <summary>
    ///  Chooses the machine's own ROMs.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="id">The machine's id in the library.</param>
    /// <param name="usual">The set it has when none is chosen, or null for its own default.</param>
    /// <returns>The choice.</returns>
    /// <exception cref="MissingRomsException">One is missing, and the launch doesn't allow that.</exception>
    /// <exception cref="RomsFoundException">The launch only asks for them, and they are there.</exception>
    internal RomSelection Choose(JsonObject args, string id, string? usual = null)
    {
        Board = _selector.Select(id, usual: usual);
        LaunchRoms.Require(args, Board);
        return Board;
    }

    /// <summary>
    ///  Gets the ROMs of the machine and of the drives that are connected.
    /// </summary>
    /// <param name="disks">The drives.</param>
    /// <returns>The choices.</returns>
    internal IReadOnlyList<RomSelection> Selections(IEnumerable<ISerialDrive> disks) =>
    [
        .. Board is { } board ? [board] : (ReadOnlySpan<RomSelection>)[],
        .. _drives
            .Where(drive => disks.Any(unit => unit.Address == drive.Key && IdOf(unit.Model) == drive.Value.Hardware.Id))
            .Select(drive => drive.Value),
    ];

    /// <summary>
    ///  Connects a drive with its ROMs. One whose ROMs are missing has empty sockets when that is allowed, as for a machine
    ///  that is off, which says so when it is started.
    /// </summary>
    /// <param name="model">The drive's model, such as <c>1541</c>.</param>
    /// <param name="address">Its device number.</param>
    /// <param name="connect">Connects it with the ROMs it is given.</param>
    /// <returns>The drive.</returns>
    /// <exception cref="MissingRomsException">One is missing, and the launch doesn't allow that.</exception>
    internal ISerialDrive AddDisk(string model, int address, Func<RomSelection, ISerialDrive> connect)
    {
        RomSelection chosen = _selector.Select(IdOf(model), address);
        if (!_mayMiss) { LaunchRoms.Require(chosen); }
        ISerialDrive added = connect(chosen);
        _drives[address] = chosen;
        return added;
    }

    /// <summary>
    ///  Connects a saved drive, with empty sockets when its ROMs are missing, so that the machine isn't saved without it.
    /// </summary>
    /// <param name="address">The drive's device number.</param>
    /// <param name="add">Connects it, through <see cref="AddDisk"/>.</param>
    /// <returns>What is missing, or null for nothing, or when the machine says so itself as it is started.</returns>
    internal string? Restore(int address, Action add)
    {
        bool mayMiss = _mayMiss;
        _mayMiss = true;
        try { add(); }
        finally { _mayMiss = mayMiss; }

        return mayMiss ? null : _drives.GetValueOrDefault(address)?.Missing();
    }

    /// <summary>
    ///  Says what is in the machine's sockets, for its hardware's list.
    /// </summary>
    /// <param name="roms">Its ROMs.</param>
    /// <returns>The set's name and each chip's.</returns>
    internal static string Describe(RomSelection roms) =>
        $"{roms.Set.Name}: {string.Join(", ", roms.Chips.Select(chip => chip.Name ?? "empty"))}";

    /// <summary>
    ///  Says where they come from, for the same row.
    /// </summary>
    internal const string Origin = "The set the machine has from the ROM library; the launch's roms option chooses it and each chip.";

    private static string IdOf(string model) => $"c{model}";
}
