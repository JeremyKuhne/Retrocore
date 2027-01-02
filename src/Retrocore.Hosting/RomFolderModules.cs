// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Roms;

namespace Retrocore.Hosting;

/// <summary>
///  The sources of the ROMs that SDK folders built, in the debugger.
/// </summary>
internal static class RomFolderModules
{
    /// <summary>
    ///  Gets the assemblies that SDK folders built a piece of hardware's ROMs from.
    /// </summary>
    /// <param name="roms">The ROMs, or null for none.</param>
    /// <returns>The assemblies.</returns>
    internal static IEnumerable<AssemblyResult> SourcesOf(RomSelection? roms) =>
        (roms?.Chips ?? []).SelectMany(chip => chip.Found?.Sources ?? []);

    /// <summary>
    ///  Adds them to a session's debug information.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A source can go past its chip, as BASIC's often does, so each is for the addresses of a chip alone. One built for a
    ///   chip serves the chips beside it too, where they have what it assembles to: the SDK's own source of a BASIC in
    ///   several chips is only for a machine with all of them unchanged.
    ///  </para>
    /// </remarks>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="roms">The ROMs of a piece of hardware, or null for none.</param>
    /// <param name="partsOf">Gets where the debugger sees a chip, or nothing for one that no processor runs.</param>
    internal static void Add(DebugInfo debug, RomSelection? roms, Func<RomChip, IEnumerable<RomChipPart>> partsOf)
    {
        if (roms is null) { return; }

        // Two chips are often built from the same sources, which serve both.
        List<(AssemblyResult Built, RomChipPart Part)> added = [];
        (RomChip Chip, RomChipPart Part)[] parts = [.. roms.Chips.SelectMany(chip => partsOf(chip).Select(part => (chip, part)))];
        foreach (RomChip chip in roms.Chips)
        {
            foreach (AssemblyResult built in chip.Found?.Sources ?? [])
            {
                foreach ((RomChip other, RomChipPart part) in parts.OrderBy(each => each.Chip == chip ? 0 : 1))
                {
                    bool isFor = IsIn(built, other, part, isOwn: other == chip);
                    if (isFor) { Add(built, part); }
                }
            }
        }

        void Add(AssemblyResult built, RomChipPart part)
        {
            if (added.Any(other => other.Part == part && IsSame(other.Built, built))) { return; }
            added.Add((built, part));
            SourceMapModule whole = new(built, area: null, collapseSingleStatementMacros: true);
            debug.Add(new RangeModule(whole, built, part.Area, part.Start, part.Start + part.Size));

            // Code that the chip has only to be copied runs wherever the source says, while memory has its bytes there.
            int[] copies =
            [
                .. built.SourceMap
                    .Where(entry => entry.Size > 0 && IsWithin(part, built.Sections[entry.Section].Origin + entry.Offset))
                    .Select(entry => (int)entry.RunRanges.First.Address)
                    .Where(address => !parts.Any(other => IsWithin(other.Part, address)))
            ];

            if (copies.Length == 0) { return; }
            debug.Add(new SourceMapModule(
                built,
                area: null,
                collapseSingleStatementMacros: true,
                range: (copies.Min(), copies.Max())));
        }

        // Whether a chip has any of what a source assembles to, and for a chip that it wasn't built for, all of it. An AT's
        // chips have each other's addresses, so they always do.
        bool IsIn(AssemblyResult built, RomChip chip, RomChipPart part, bool isOwn)
        {
            if (chip.Socket.Every != 1) { return isOwn; }
            ReadOnlySpan<byte> bytes = roms.Read(chip.Socket.Id).AsSpan(part.Offset, part.Size);
            (int same, int different) = RomParts.Agreement(built, bytes, part.Start);
            if (same == 0 || (!isOwn && different != 0)) { return false; }

            // A chip with two banks at the same addresses has the source in the one that is most like it.
            return !partsOf(chip).Any(other => other.Start == part.Start
                && other.Offset != part.Offset
                && RomParts.Agreement(built, roms.Read(chip.Socket.Id).AsSpan(other.Offset, other.Size), other.Start).Same > same);
        }

        static bool IsWithin(RomChipPart part, int address) => address >= part.Start && address < part.Start + part.Size;

        static bool IsSame(AssemblyResult one, AssemblyResult other) => one.Sections.Count == other.Sections.Count
            && one.Sections.Zip(other.Sections).All(pair => pair.First.Origin == pair.Second.Origin
                && pair.First.Bytes.Span.SequenceEqual(pair.Second.Bytes.Span));
    }
}
