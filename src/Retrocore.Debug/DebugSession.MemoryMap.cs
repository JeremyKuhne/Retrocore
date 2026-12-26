// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// retro/memory/map: the bar across Retrocore Memory's top, the whole space by region and by what is mapped now.
internal sealed partial class DebugSession
{
    /// <summary>
    ///  Answers retro/memory/map: a memory view's window as the machine's regions and as what memory reads now.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   For a <c>memoryReference</c>: the machine's <c>regions</c>, each with its <c>start</c>, <c>length</c>,
    ///   <c>name</c> and <c>kind</c>, as <c>retro/memory/inspect</c> gives them; and the <c>areas</c>, the runs of
    ///   addresses that read the same part of the machine now, to the byte, each with its <c>start</c>,
    ///   <c>length</c>, <c>name</c>, such as <c>main RAM</c>, its <c>kind</c> (<c>ram</c>, <c>rom</c>, <c>io</c>,
    ///   <c>video</c> or <c>none</c>) and whether it is <c>mapped</c>: in the CPU's view always; in a bank's, whether
    ///   the CPU reads the bank there now, and whether it is <c>written</c>, as the CPU can write a bank it does not
    ///   read, such as the IIe's auxiliary RAM with RAMWRT on. A bank's runs split at its parts, the pieces one switch
    ///   puts in the CPU's view, such as the IIe's alternate zero page and stack, which name them. A bank's gaps are
    ///   <c>none</c>. A coprocessor's view, whose addresses are its own, has no areas, and only the regions it names,
    ///   such as an Adam 6801's registers and internal RAM. Starts are offsets in the window, and a region is cut to
    ///   the window.
    ///  </para>
    /// </remarks>
    private JsonObject MemoryMap(JsonObject args)
    {
        long origin = ViewOrigin(args, out DebugMemoryBank? bank, allowBankedProgram: true);
        long end = origin + ViewSize;
        JsonArray regions = [];
        JsonArray areas = [];
        bool own = bank?.InstructionSet is null;
        IReadOnlyList<DebugRegion> named = bank is { InstructionSet: not null } coprocessor
            ? coprocessor.Regions
            : Target.Processor.Memory.Regions;

        foreach (DebugRegion region in named)
        {
            long first = Math.Max(origin, region.Start), last = Math.Min(end, (long)region.Start + region.Length);
            if (first >= last) { continue; }
            regions.Add((JsonNode)new JsonObject
            {
                ["start"] = first - origin,
                ["length"] = last - first,
                ["name"] = region.Name,
                ["kind"] = region.Kind
            });
        }

        if (!own) { return new JsonObject { ["regions"] = regions, ["areas"] = areas }; }

        (string Name, string Kind, bool Mapped, bool Written)? run = null;
        int start = 0;
        // Every byte, as some areas are a byte or two, such as the Model III's printer registers at $37E8.
        for (int address = 0; address <= ViewSize; address++)
        {
            uint at = (uint)(origin + address);
            (string Name, string Kind, bool Mapped, bool Written)? here = address == ViewSize ? null : MapArea(bank, at);
            if (here == run && address != ViewSize) { continue; }
            if (run is { } previous)
            {
                areas.Add((JsonNode)new JsonObject
                {
                    ["start"] = start,
                    ["length"] = address - start,
                    ["name"] = previous.Name,
                    ["kind"] = previous.Kind,
                    ["mapped"] = previous.Mapped,
                    ["written"] = previous.Written
                });
            }

            run = here;
            start = address;
        }

        return new JsonObject { ["regions"] = regions, ["areas"] = areas };
    }

    // What an address reads now: in the CPU's view, the area there; in a bank's, the bank's part there, and whether
    // the CPU reads and writes it there, or none where the bank has no byte.
    private (string Name, string Kind, bool Mapped, bool Written) MapArea(DebugMemoryBank? bank, uint inSpace)
    {
        Enum read = Target.Processor.ReadArea(inSpace);
        if (bank is null) { return (AreaName(read, inSpace), Target.Processor.KindAt(inSpace), true, true); }
        uint address = inSpace;
        if (bank.AreaOf(address) is not { } area) { return ($"{bank.Label} has no byte here", "none", false, false); }
        if (bank.IsOffTheBus) { return ($"{bank.Label}: only a chip reaches it", Target.KindOf(area), false, false); }
        bool reads = bank.ReadBy(Target.Processor, address), writes = bank.WrittenBy(Target.Processor, address);
        string part = bank.PartAt?.Invoke((ushort)address) ?? bank.Label;
        string access = (reads, writes) switch
        {
            (true, true) => "the CPU reads and writes it here now",
            // A read-only bank's writes go nowhere, though the target names its own area as where they go.
            (true, false) when bank.Poke is null || bank.Areas.Contains(Target.Processor.WriteArea(address)) => "the CPU reads it here now",
            (true, false) => $"the CPU reads it here now, and writes {AreaName(Target.Processor.WriteArea(address), address)}",
            (false, true) => $"the CPU writes it here now, and reads {AreaName(read, address)}",
            _ => $"the CPU reads {AreaName(read, address)} here now"
        };

        return ($"{part}: {access}", Target.KindOf(area), reads, writes);
    }
}
