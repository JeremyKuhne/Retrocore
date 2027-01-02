// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

internal sealed partial class C128DebugTarget
{
    private const string BoardRoms = "c128";

    // Null for a launch that names its ROMs the old way.
    private CommodoreRomLibrary? _library;

    /// <inheritdoc/>
    public override RomCatalog? RomCatalog => _library?.Catalog;

    /// <inheritdoc/>
    public override IReadOnlyList<RomSelection> RomSelections => _library?.Selections(_machine.Disks) ?? [];

    private static CommodoreSources SourcesBeside(string sdk, string sixtyFour) => CommodoreSources.DrivesBeside(sdk) is { } drives
        ? new() { C128 = sdk, C64 = sixtyFour, Drives = drives }
        : new() { C128 = sdk, C64 = sixtyFour };

    private static C128Roms RomsIn(RomSelection selection) => new(
        selection.Read("basic-low"),
        selection.Read("basic-high"),
        selection.Read("kernal"),
        selection.Read("characters"),
        selection.Read("c64"));

    // The revision whose source goes with a chip: a live one's REVISION, or the year's that the chip is from. Another,
    // such as a published one, goes by its set.
    private static int RevisionOf(RomSelection selection, RomCatalog catalog, string socket, int first, int last)
    {
        RomChip chip = selection.Chips.First(chip => chip.Socket.Id == socket);
        if (chip.Live?.Defines.TryGetValue("REVISION", out long live) == true && (live == first || live == last))
        {
            return (int)live;
        }

        string? known = RomCatalog.BuiltIn.Identify(RomKey.Of(selection.Read(socket)), out _)?.Id ?? catalog.RootOf(selection.Set);
        return known is "318018-02" or "318019-02" or "318020-03" or "c128-1985" ? first : last;
    }

    private ISerialDrive AddLibraryDisk(CommodoreRomLibrary library, string model, int address) => library.AddDisk(
        model,
        address,
        roms => model switch
        {
            Model1571 => _machine.AddDisk(new Cbm1571Roms(roms.Read("dos")), address),
            Cbm1581Drives.Model => _machine.AddDisk(new Cbm1581Roms(roms.Read("dos")), address),
            _ => _machine.AddDisk(new Cbm1541Roms(roms.Read("c000"), roms.Read("e000")), address),
        });

    // BASIC 7.0's assembly from the source an SDK folder built the machine's ROMs from, when it is the machine's BASIC.
    // What it has after BASIC is fill.
    private AssemblyResult? FolderBasic() => RomFolderModules.SourcesOf(_library?.Board).FirstOrDefault(built =>
        built.Sections is [AssemblySection { Origin: C128SdkModules.BasicOrigin } section]
            && section.Bytes.Length >= C128SdkModules.BasicSize
            && section.Bytes.Span[..C128SdkModules.BasicSize]
                .SequenceEqual(Image(C128MemoryArea.Basic, C128SdkModules.BasicOrigin, C128SdkModules.BasicSize)));

    // Adds the sources of the ROMs that SDK folders built, ahead of Retrocore's own. The kernal's chip has the Z80's BIOS
    // too, and C64 mode's is in two places.
    private void AddFolderModules(DebugInfo debug) => RomFolderModules.Add(debug, _library?.Board, chip => chip.Socket switch
    {
        { Id: "basic-low" or "basic-high" } socket => [new(C128MemoryArea.Basic, socket.Address, socket.Size)],
        { Id: "kernal" } socket =>
        [
            new(C128MemoryArea.Kernal, socket.Address, socket.Size),
            new(C128Z80MemoryArea.Bios, Start: 0, C128SdkModules.Z80BiosSize, Z80BiosPlace - socket.Address),
        ],
        { Id: "c64", Upper: { } upper } socket =>
        [
            new(C128MemoryArea.C64Basic, socket.Address, socket.Size / 2),
            new(C128MemoryArea.C64Kernal, upper, socket.Size / 2, socket.Size / 2),
        ],
        _ => [],
    });
}
