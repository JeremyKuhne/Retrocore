// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Apple2;

namespace Retrocore.Hosting;

internal sealed partial class Apple2DebugTarget
{
    private const string DiskIIRoms = "disk2";
    private const string DiskII16 = "disk2-16";
    private const string DiskII13 = "disk2-13";

    // Chooses the ROMs, and the launch's selections, by the hardware's key. Null for a machine that isn't an IIe, or that
    // names its ROMs the old way.
    private RomSelector? _romSelector;
    private bool _mayMissRoms;
    private readonly SortedDictionary<int, RomSelection> _diskRoms = [];
    private RomSelection? _boardRoms;

    /// <inheritdoc/>
    public override RomCatalog? RomCatalog => _romSelector?.Catalog;

    /// <inheritdoc/>
    public override IReadOnlyList<RomSelection> RomSelections =>
    [
        .. _boardRoms is { } board ? [board] : (ReadOnlySpan<RomSelection>)[],
        .. _diskRoms.Where(card => _machine.Bus.DiskIIIn(card.Key) is not null).Select(card => card.Value),
    ];

    // Adds the sources of the ROMs that SDK folders built, ahead of Retrocore's own, which have most of the same bytes.
    private void AddFolderModules(DebugInfo debug)
    {
        foreach (RomSelection selection in RomSelections)
        {
            // A chip with no address, such as the sequencer or the characters, isn't one the processor runs.
            foreach (RomChip chip in selection.Chips.Where(chip => chip.Socket.Address != 0))
            {
                foreach (Assembler.AssemblyResult built in chip.Found?.Sources ?? [])
                {
                    // A card's boot ROM is assembled for slot 6, and works in any.
                    int moved = chip.Socket.Address - (chip.Found?.Address ?? 0);
                    SourceMapModule module = selection.Slot is { } slot
                        ? new(built, Apple2MemoryArea.Slot1Rom + (slot - 1), relocation: moved + ((slot - 6) * 0x100), wholeImage: true)
                        : new(built, Apple2MemoryArea.SystemRom, relocation: moved, collapseSingleStatementMacros: true);

                    debug.Add(module);
                }
            }
        }
    }

    // What chooses an IIe's ROMs, or null when it isn't one or names its ROMs the old way.
    private static RomSelector? RomsFor(
        JsonObject args,
        Apple2Model model,
        string? sdk,
        BasicSourceKind basicSource,
        Apple2LaunchRomSources? launchSources)
    {
        bool isOld = args["roms"] is not (null or JsonObject) || !string.IsNullOrWhiteSpace(args.String("romDirectory"));
        if (!model.IsIIe() || isOld) { return null; }
        bool isOwn = sdk is not null || SdkModules.DefaultDirectory is not null;
        Func<string, byte[]> build = SdkRomBuilder(sdk, basicSource, launchSources);
        return new(LaunchRoms.Catalog(args), args.Object("roms"), [.. LaunchRoms.Places(args).Select(Source)]);

        IRomSource Source(RomPlace place) => place.Path is { } path ? new RomFolderSource(path, RomScanner.BuiltIn) : new RomSdkSource(build, isOwn, name => HasSources(name, sdk, basicSource));
    }

    /// <summary>
    ///  Gets what builds the library's ROMs of the IIe and the Disk II from the SDK's sources.
    /// </summary>
    /// <param name="sdk">The folder of ROM sources, or null for the SDK's own.</param>
    /// <param name="basicSource">Which AppleSoft source is used.</param>
    /// <param name="launchSources">Where a launch's changed sources are, or null.</param>
    /// <returns>Builds a ROM by the name its entry has, such as <c>apple2-iie-enhanced/ef</c>.</returns>
    internal static Func<string, byte[]> SdkRomBuilder(
        string? sdk = null,
        BasicSourceKind basicSource = BasicSourceKind.Native,
        Apple2LaunchRomSources? launchSources = null)
    {
        Dictionary<string, Apple2Roms> boards = [];
        return Build;

        byte[] Build(string name)
        {
            (string built, string socket) = (name[..name.IndexOf('/')], name[(name.IndexOf('/') + 1)..]);
            if (built.StartsWith(DiskIIRoms, StringComparison.Ordinal))
            {
                int sectors = built.EndsWith("13", StringComparison.Ordinal) ? 13 : 16;
                return SdkModules.AssembleDiskIIChip(sectors, socket == "p5", sdk);
            }

            if (!boards.TryGetValue(built, out Apple2Roms? board))
            {
                Apple2Model of = built == RomsOf(Apple2Model.IIeEnhanced) ? Apple2Model.IIeEnhanced : Apple2Model.IIe;
                boards[built] = board = SdkModules.BuildRoms(of, sdk, autostart: false, basicSource, launchSources);
            }

            return socket switch
            {
                "cd" => board.System[..0x2000].ToArray(),
                "ef" => board.System[0x2000..].ToArray(),
                _ => board.Characters.ToArray(),
            };
        }
    }

    /// <summary>
    ///  Gets whether the SDK has the sources of one of the library's ROMs: <c>sdk/RomSources.props</c> can leave them out.
    /// </summary>
    /// <param name="name">The name the ROM's entry has, such as <c>apple2-iie-enhanced/ef</c>.</param>
    /// <param name="sdk">The folder of ROM sources, or null for the SDK's own.</param>
    /// <param name="basicSource">Which AppleSoft source is used.</param>
    /// <returns>Whether it has all that the ROM's board is built from.</returns>
    internal static bool HasSources(string name, string? sdk = null, BasicSourceKind basicSource = BasicSourceKind.Native)
    {
        if (name.StartsWith(DiskIIRoms, StringComparison.Ordinal))
        {
            int sectors = name[..name.IndexOf('/')].EndsWith("13", StringComparison.Ordinal) ? 13 : 16;
            return SdkFiles.Exists(SdkModules.DiskIIChipPath(sectors, name.EndsWith("/p5", StringComparison.Ordinal), sdk));
        }

        Apple2Model model = name.StartsWith($"{RomsOf(Apple2Model.IIeEnhanced)}/", StringComparison.Ordinal) ? Apple2Model.IIeEnhanced : Apple2Model.IIe;
        return SdkModules.IIePaths(model, sdk, basicSource).All(SdkFiles.Exists);
    }

    private static string RomsOf(Apple2Model model) => model == Apple2Model.IIeEnhanced ? "apple2-iie-enhanced" : "apple2-iie";

    private static Apple2Roms RomsIn(RomSelection selection) =>
        new([.. selection.Read("cd"), .. selection.Read("ef")], selection.Read("video"));

    private static DiskIIFirmware DiskFirmwareIn(RomSelection selection) => new(selection.Read("p5"), selection.Read("p6"));

    // A saved card whose ROMs are missing goes in with an empty socket, so that the machine isn't saved without it. Gets what
    // is missing, unless the machine says so itself when it is started.
    private string? RestoreDiskII(string id, int slot, int sectors)
    {
        bool mayMiss = _mayMissRoms;
        _mayMissRoms = true;
        try { HardwareAction(id, "addDiskII", new JsonObject { ["sectors"] = sectors }); }
        finally { _mayMissRoms = mayMiss; }

        return mayMiss ? null : _diskRoms.GetValueOrDefault(slot)?.Missing();
    }

    // The person's default set is for the cards it can be for: a card for 13-sector disks that has the 16-sector ROMs, or
    // the other way about, reads none.
    private static RomSelection SelectDiskII(RomSelector selector, int slot, int sectors)
    {
        string wanted = sectors == 13 ? DiskII13 : DiskII16;
        RomCatalog catalog = selector.Catalog;
        bool isOther = catalog.TryGetHardware(DiskIIRoms, out RomHardware? hardware)
            && catalog.TryGetSet(catalog.DefaultOf(hardware), out RomSet? set)
            && catalog.RootOf(set) is (DiskII13 or DiskII16) and { } root
            && root != wanted;

        return selector.Select(DiskIIRoms, slot, isOther ? wanted : null);
    }
}
