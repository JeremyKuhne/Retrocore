// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

internal sealed partial class PcDebugTarget
{
    private const string BoardRoms = "ibm-pc";

    // A PC XT, and the fixed disk adapter: the ROMs of 1982, and after them those that an XT of 1986 came with.
    private const string XtRoms = "ibm-xt";
    private const string Xt1986Roms = "ibm-xt-86";
    private const string FixedDiskRoms = "ibm-fixed-disk";
    private const string FixedDisk1985Roms = "ibm-fixed-disk-85";

    // Null for a launch that names its ROMs the old way.
    private RomSelector? _romSelector;

    /// <inheritdoc/>
    public override RomCatalog? RomCatalog => _romSelector?.Catalog;

    /// <inheritdoc/>
    public override IReadOnlyList<RomSelection> RomSelections => Chosen;

    private IReadOnlyList<RomSelection> Chosen { get; init; } = [];

    // The board's, the display adapter's, and the fixed disk adapter's when there is one.
    private static RomSelection[] Select(RomSelector selector, JsonObject args, PcModel model, bool is1986, PcAdapter adapter) =>
    [
        selector.Select(model == PcModel.Ibm5150 ? BoardRoms : is1986 ? Xt1986Roms : XtRoms),
        PcRomLibrary.Select(selector, adapter),
        .. HasFixedDisks(args, model) ? [selector.Select(is1986 ? FixedDisk1985Roms : FixedDiskRoms)] : (RomSelection[])[],
    ];

    private static bool IsBoard(RomSelection roms) => roms.Hardware.Board is BoardRoms or XtRoms;

    private static PcRoms RomsIn(IReadOnlyList<RomSelection> chosen, PcModel model, PcAdapter kind)
    {
        (RomSelection board, RomSelection adapter) = (chosen[0], chosen[1]);
        bool isXt = model == PcModel.Ibm5160;
        return new(
            isXt ? [.. board.Read("low"), .. board.Read("high")] : board.Read("bios"),
            isXt
                ? []
                : [.. board.Read("basic-f6"), .. board.Read("basic-f8"), .. board.Read("basic-fa"), .. board.Read("basic-fc")],
            kind is PcAdapter.Ega or PcAdapter.Vga ? [] : adapter.Read("characters"),
            kind == PcAdapter.Ega ? adapter.Read("bios") : [],
            kind == PcAdapter.Vga ? adapter.Read("bios") : [],
            chosen.Count > 2 ? chosen[2].Read("bios") : []);
    }
}
