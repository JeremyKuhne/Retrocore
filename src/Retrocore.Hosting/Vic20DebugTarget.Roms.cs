// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Hosting;

internal sealed partial class Vic20DebugTarget
{
    private const string NtscRoms = "vic20";
    private const string PalRoms = "vic20-pal";
    private const string PalKernal = "901486-07";

    // BASIC's chip and its part of the kernal's.
    private const int BasicSize = Vic20SdkModules.KernalOrigin - Vic20SdkModules.BasicOrigin;

    // Null for a launch that names its ROMs the old way.
    private CommodoreRomLibrary? _library;

    /// <inheritdoc/>
    public override RomCatalog? RomCatalog => _library?.Catalog;

    /// <inheritdoc/>
    public override IReadOnlyList<RomSelection> RomSelections => _library?.Selections(_machine.Disks) ?? [];

    private static CommodoreSources SourcesBeside(string sdk) => CommodoreSources.DrivesBeside(sdk) is { } drives
        ? new() { Vic20 = sdk, Drives = drives }
        : new() { Vic20 = sdk };

    private static Vic20Roms RomsIn(RomSelection selection) =>
        new(selection.Read("basic"), selection.Read("kernal"), selection.Read("characters"));

    // The standard whose kernal source goes with the machine's kernal chip, which can be the other one's: NTSC's for a
    // live one whose PAL isn't 1, and otherwise by what the chip is. Another, such as a published one, goes by the machine.
    private static VicVideoStandard StandardOf(RomSelection selection, VicVideoStandard machine)
    {
        RomChip kernal = selection.Chips.First(chip => chip.Socket.Id == "kernal");
        if (kernal.Live is { } live)
        {
            return live.Defines.GetValueOrDefault("PAL") == 1 ? VicVideoStandard.Pal : VicVideoStandard.Ntsc;
        }

        return RomCatalog.BuiltIn.Identify(RomKey.Of(selection.Read("kernal")), out _) switch
        {
            null => machine,
            { Id: PalKernal } => VicVideoStandard.Pal,
            _ => VicVideoStandard.Ntsc,
        };
    }

    private ISerialDrive AddLibraryDisk(CommodoreRomLibrary library, string model, int address) => library.AddDisk(
        model,
        address,
        roms => _machine.AddDisk(new Cbm1541Roms(roms.Read("c000"), roms.Read("e000"), model), address));

    // BASIC's assembly from the source an SDK folder built the machine's ROMs from, when it is the machine's BASIC. What
    // it has after BASIC is fill.
    private AssemblyResult? FolderBasic() => RomFolderModules.SourcesOf(_library?.Board).FirstOrDefault(built =>
        built.Sections is [AssemblySection { Origin: Vic20SdkModules.BasicOrigin } section]
            && section.Bytes.Length >= BasicSize
            && Matches(section.Bytes.Span[..BasicSize], Vic20SdkModules.BasicOrigin));

    // Adds the sources of the ROMs that SDK folders built, ahead of Retrocore's own.
    private void AddFolderModules(DebugInfo debug) => RomFolderModules.Add(debug, _library?.Board, chip => chip.Socket switch
    {
        { Id: "basic" } socket => [new(Vic20MemoryArea.Basic, socket.Address, socket.Size)],
        { Id: "kernal" } socket => [new(Vic20MemoryArea.Kernal, socket.Address, socket.Size)],
        _ => [],
    });
}
