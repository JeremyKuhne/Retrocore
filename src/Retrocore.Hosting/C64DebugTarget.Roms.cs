// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

internal sealed partial class C64DebugTarget : IRomHost
{
    private const string BoardRoms = "c64";
    private const string Roms1541Id = "c1541";
    private const string Roms1581Id = "c1581";

    // $FF80 in the kernal's chip.
    private const int VersionByte = 0x1F80;

    // Chooses the ROMs, and the launch's selections, by the drives' device numbers. Null for a launch that names its ROMs
    // the old way.
    private RomSelector? _romSelector;
    private bool _mayMissRoms;
    private RomSelection? _boardRoms;
    private readonly SortedDictionary<int, RomSelection> _driveRoms = [];

    /// <inheritdoc/>
    public RomCatalog? RomCatalog => _romSelector?.Catalog;

    /// <inheritdoc/>
    public IReadOnlyList<RomSelection> RomSelections =>
    [
        .. _boardRoms is { } board ? [board] : (ReadOnlySpan<RomSelection>)[],
        .. _driveRoms
            .Where(drive => _machine.Disks.Any(unit => unit.Address == drive.Key && IdOf(unit.Model) == drive.Value.Hardware.Id))
            .Select(drive => drive.Value),
    ];

    // What chooses a 64's ROMs, or null when it names them the old way.
    private static RomSelector? RomsFor(JsonObject args, string? sources, string sdk)
    {
        bool isOld = args["roms"] is not (null or JsonObject) || !string.IsNullOrWhiteSpace(args.String("romDirectory"));
        if (isOld) { return null; }
        bool isOwn = sources is not null || SdkModules.DefaultDirectory is not null;
        string? dos = DosDirectory(sdk);
        Func<string, byte[]> build = CommodoreSdkRoms.Builder(sdk, dos);
        return new(LaunchRoms.Catalog(args), args.Object("roms"), [.. LaunchRoms.Places(args).Select(Source)]);

        IRomSource Source(RomPlace place) => place.Path is { } path
            ? new RomFolderSource(path, RomScanner.BuiltIn)
            : new RomSdkSource(build, isOwn, name => CommodoreSdkRoms.HasSources(name, sdk, dos));
    }

    // The drives' DOS sources beside the 64's, as the SDK and the repository lay them out, or null when they aren't there.
    private static string? DosDirectory(string sdk)
    {
        string dos = Path.GetFullPath(Path.Join(sdk, "..", "Serial"));
        return SdkFiles.Exists(Path.Join(dos, "Dos1541.asm")) ? dos : null;
    }

    private static string IdOf(string model) => model == Cbm1581Drives.Model ? Roms1581Id : Roms1541Id;

    private static C64Roms RomsIn(RomSelection selection) =>
        new(selection.Read("basic"), selection.Read("kernal"), selection.Read("characters"));

    // The revision whose BASIC and kernal sources go with the machine's kernal chip: a live one's REVISION, or what the
    // chip says at $FF80, which is 0 in 901227-02, 3 in -03 and fill in -01. One that says neither goes by its set.
    private static int RevisionOf(RomSelection selection, RomCatalog catalog, int asked)
    {
        RomChip kernal = selection.Chips.First(chip => chip.Socket.Id == "kernal");
        if (kernal.Live?.Defines.TryGetValue("REVISION", out long live) == true && live is >= 1 and <= 3)
        {
            return (int)live;
        }

        return selection.Read("kernal")[VersionByte] switch
        {
            3 => 3,
            0 => 2,
            0xAA => 1,
            _ => catalog.RootOf(selection.Set) switch
            {
                "c64-1" => 1,
                "c64-2" => 2,
                "c64-3" => 3,
                _ => asked,
            },
        };
    }

    // Connects a drive with its ROMs from the library. One whose ROMs are missing has empty sockets when that is allowed,
    // as for a machine that is off, which says so when it is started.
    private ISerialDrive AddLibraryDisk(RomSelector selector, string model, int address)
    {
        RomSelection chosen = selector.Select(IdOf(model), address);
        if (!_mayMissRoms) { LaunchRoms.Require(chosen); }
        ISerialDrive added = model == Cbm1581Drives.Model
            ? _machine.AddDisk(new Cbm1581Roms(chosen.Read("dos")), address)
            : _machine.AddDisk(new Cbm1541Roms(chosen.Read("c000"), chosen.Read("e000")), address);

        _driveRoms[address] = chosen;
        return added;
    }

    // Connects a saved drive, with empty sockets when its ROMs are missing, so that the machine isn't saved without it. Gets
    // what is missing, unless the machine says so itself when it is started.
    private string? RestoreDisk(string model, int address)
    {
        bool mayMiss = _mayMissRoms;
        _mayMissRoms = true;
        try { AddDisk(model, address); }
        finally { _mayMissRoms = mayMiss; }

        return mayMiss ? null : _driveRoms.GetValueOrDefault(address)?.Missing();
    }

    // The sources that SDK folders built the board's ROMs from.
    private IEnumerable<(RomChip Chip, AssemblyResult Built)> FolderSources() => (_boardRoms?.Chips ?? [])
        .Where(chip => chip.Socket.Address != 0)
        .SelectMany(chip => (chip.Found?.Sources ?? []).Select(built => (chip, built)));

    // Adds the sources of the ROMs that SDK folders built, ahead of Retrocore's own. A source can go past its chip, as
    // BASIC's does, so each is for its chip's addresses alone.
    private void AddFolderModules(DebugInfo debug)
    {
        foreach ((RomChip chip, AssemblyResult built) in FolderSources())
        {
            C64MemoryArea area = chip.Socket.Id == "basic" ? C64MemoryArea.Basic : C64MemoryArea.Kernal;
            SourceMapModule whole = new(built, area: null, collapseSingleStatementMacros: true);
            debug.Add(new RangeModule(whole, built, area, chip.Socket.Address, chip.Socket.Address + chip.Socket.Size));
        }
    }
}
