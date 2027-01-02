// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  The ROM library's ROMs of a machine that takes IBM's display adapters.
/// </summary>
internal static class PcRomLibrary
{
    /// <summary>
    ///  Gets what chooses a launch's ROMs.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>
    ///  It, or null when the launch names its ROMs the old way, by <c>roms</c> as text or a <c>romDirectory</c>.
    /// </returns>
    internal static RomSelector? SelectorFor(JsonObject args)
    {
        bool isOld = args["roms"] is not (null or JsonObject) || !string.IsNullOrWhiteSpace(args.String("romDirectory"));
        if (isOld) { return null; }
        string? sources = args.FullPath("sdkRoms");
        bool isOwn = sources is not null || SdkModules.DefaultDirectory is not null;
        Func<string, byte[]> build = PcSdkRoms.Builder(sources);
        return new(LaunchRoms.Catalog(args), args.Object("roms"), [.. LaunchRoms.Places(args).Select(Source)]);

        IRomSource Source(RomPlace place) => place.Path is { } path
            ? new RomFolderSource(path, RomScanner.BuiltIn)
            : new RomSdkSource(build, isOwn, name => PcSdkRoms.HasSources(name, sources));
    }

    /// <summary>
    ///  Chooses a display adapter's ROM.
    /// </summary>
    /// <param name="selector">What chooses it.</param>
    /// <param name="adapter">The adapter.</param>
    /// <returns>The choice.</returns>
    internal static RomSelection Select(RomSelector selector, PcAdapter adapter) => selector.Select(adapter switch
    {
        PcAdapter.Ega => "ibm-ega",
        PcAdapter.Vga => "ibm-vga",
        PcAdapter.Mda => "ibm-mda",
        _ => "ibm-cga",
    });

    /// <summary>
    ///  Adds the sources of the ROMs that SDK folders built to a session's debug information.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   One built for a chip serves the chips beside it too, where they have what it assembles to: Cassette BASIC's
    ///   source is for four of a PC's chips, and the SDK's own is only for a machine with all four unchanged.
    ///  </para>
    /// </remarks>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="roms">The ROMs of the machine's hardware.</param>
    /// <param name="area">The memory area they are in.</param>
    internal static void AddFolderModules(DebugInfo debug, RomSelection? roms, PcMemoryArea area)
    {
        // The two chips of a BIOS are usually built from the same sources, which serve both.
        if (roms is null) { return; }
        List<(AssemblyResult Built, int Start)> added = [];
        RomChip[] chips = [.. roms.Chips.Where(chip => chip.Socket.Address != 0)];
        foreach (RomChip chip in chips)
        {
            (int start, int length) = RomTarget.Image(chip.Socket.Address, chip.Socket.Size, chip.Socket.Every);
            foreach (AssemblyResult built in chip.Found?.Sources ?? [])
            {
                Add(built, start, length);
                foreach (RomChip other in chips.Where(other => other != chip && other.Socket.Every == 1 && IsIn(built, other)))
                {
                    Add(built, other.Socket.Address, other.Socket.Size);
                }
            }
        }

        void Add(AssemblyResult built, int start, int length)
        {
            if (added.Any(other => other.Start == start && IsSame(other.Built, built))) { return; }
            added.Add((built, start));
            SourceMapModule whole = new(built, area: null, collapseSingleStatementMacros: true);
            debug.Add(new RangeModule(whole, built, area, start, start + length));
        }

        bool IsIn(AssemblyResult built, RomChip chip)
        {
            (int same, int different) = RomParts.Agreement(built, roms.Read(chip.Socket.Id), chip.Socket.Address);
            return same != 0 && different == 0;
        }

        static bool IsSame(AssemblyResult one, AssemblyResult other) => one.Sections.Count == other.Sections.Count
            && one.Sections.Zip(other.Sections).All(pair => pair.First.Origin == pair.Second.Origin
                && pair.First.Bytes.Span.SequenceEqual(pair.Second.Bytes.Span));
    }
}
