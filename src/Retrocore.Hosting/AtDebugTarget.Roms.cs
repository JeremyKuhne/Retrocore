// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

internal sealed partial class AtDebugTarget
{
    // The board, and the same one with the faster clock, whose usual BIOS is another.
    private const string BoardRoms = "ibm-at";
    private const string FastBoardRoms = "ibm-at-8";

    // Where the BIOS has its date, as in 06/10/85.
    private const int DateOffset = 0xFFF5;
    private const int DateLength = 8;

    // Null for a clone, and for a launch that names its ROMs the old way.
    private RomSelector? _romSelector;
    private RomSelection? _boardRoms;
    private RomSelection? _adapterRoms;

    /// <inheritdoc/>
    public override RomCatalog? RomCatalog => _romSelector?.Catalog;

    /// <inheritdoc/>
    public override IReadOnlyList<RomSelection> RomSelections =>
        [.. ((RomSelection?[])[_boardRoms, _adapterRoms]).OfType<RomSelection>()];

    private static RomSelection SelectBoard(RomSelector selector, JsonObject args) =>
        selector.Select(MegahertzOf(args) == 8 ? FastBoardRoms : BoardRoms);

    private static AtRoms RomsIn(RomSelection board, RomSelection adapter, PcAdapter kind) => new(
        board.Read("even"),
        board.Read("odd"),
        kind is PcAdapter.Ega or PcAdapter.Vga ? [] : adapter.Read("characters"),
        kind == PcAdapter.Ega ? adapter.Read("bios") : [],
        kind == PcAdapter.Vga ? adapter.Read("bios") : []);

    // The BIOS's own date, as the hardware's row shows it.
    private static string DateOf(AtRoms roms)
    {
        ReadOnlySpan<byte> date = roms.System.Span.Slice(DateOffset, DateLength);
        return date[2] == '/' && date[5] == '/' ? Encoding.ASCII.GetString(date) : "without a date";
    }
}
