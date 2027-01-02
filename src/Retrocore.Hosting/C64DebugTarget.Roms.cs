// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

internal sealed partial class C64DebugTarget
{
    private const string BoardRoms = "c64";

    // $FF80 in the kernal's chip.
    private const int VersionByte = 0x1F80;

    // Null for a launch that names its ROMs the old way.
    private CommodoreRomLibrary? _library;

    /// <inheritdoc/>
    public override RomCatalog? RomCatalog => _library?.Catalog;

    /// <inheritdoc/>
    public override IReadOnlyList<RomSelection> RomSelections => _library?.Selections(_machine.Disks) ?? [];

    private static CommodoreSources SourcesBeside(string sdk) => CommodoreSources.DrivesBeside(sdk) is { } drives
        ? new() { C64 = sdk, Drives = drives }
        : new() { C64 = sdk };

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

    private ISerialDrive AddLibraryDisk(CommodoreRomLibrary library, string model, int address) => library.AddDisk(
        model,
        address,
        roms => model == Cbm1581Drives.Model
            ? _machine.AddDisk(new Cbm1581Roms(roms.Read("dos")), address)
            : _machine.AddDisk(new Cbm1541Roms(roms.Read("c000"), roms.Read("e000")), address));

    // Adds the sources of the ROMs that SDK folders built, ahead of Retrocore's own.
    private void AddFolderModules(DebugInfo debug) => RomFolderModules.Add(debug, _library?.Board, chip => chip.Socket switch
    {
        { Id: "basic" } socket => [new(C64MemoryArea.Basic, socket.Address, socket.Size)],
        { Id: "kernal" } socket => [new(C64MemoryArea.Kernal, socket.Address, socket.Size)],
        _ => [],
    });
}
