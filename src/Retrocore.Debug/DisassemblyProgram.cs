// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;

namespace Retrocore.Debug;

/// <summary>
///  A program to disassemble and what is known about it, from which each analysis pass is made.
/// </summary>
/// <param name="Image">The program's bytes.</param>
/// <param name="Origin">Where its first byte loads.</param>
/// <param name="What">What it is, for the source's heading, such as its name and disk.</param>
/// <param name="Cpu">
///  Its instruction set's name, as <see cref="CpuCatalog"/> knows it, such as <c>Mos6502</c> or <c>Z80</c>.
/// </param>
/// <param name="Hints">What following its code does not show.</param>
internal sealed record DisassemblyProgram(byte[] Image, int Origin, string What, string Cpu, DisassemblyHints Hints)
{
    /// <summary>
    ///  Gets the instruction set named by <see cref="Cpu"/>.
    /// </summary>
    internal Retrocore.Isa.InstructionSet Set { get; } = CpuCatalog.Get(Cpu);

    /// <summary>
    ///  Makes an analysis project of the program, its hints and the machine's names for addresses it uses.
    /// </summary>
    /// <param name="machine">The machine's names; the hints' names win over them.</param>
    /// <returns>The project.</returns>
    /// <exception cref="OverflowException">A hint's address is past the CPU's addresses.</exception>
    internal AnalysisProject Project(IReadOnlyDictionary<uint, string> machine)
    {
        CheckWidth();
        AnalysisProject project = new(Image, Origin, Set)
        {
            CpuVectors = Hints.CpuVectors,
            InferDecodeModes = Hints.InferModes
        };

        AnalysisImageMap map = project.ImageMap;
        foreach ((uint address, IsaDecodeState state) in Hints.Modes) { project.DecodeModes.Add(address, state); }

        // Marks made while debugging can be anywhere in memory, such as on a ROM routine the program calls; only
        // what falls in the image is the disassembler's.
        foreach ((uint start, int length) in Hints.Data)
        {
            PinIntersection(start, length, project.Origin, map.FirstSpanLength);
            if (map.FirstSpanLength < map.Length)
            {
                PinIntersection(start, length, map.AddressAtOffset(map.FirstSpanLength), map.Length - map.FirstSpanLength);
            }
        }

        // An origin marked as data is not where code starts.
        if (InData(project, (uint)Origin)) { project.EntryPoints.Remove((uint)Origin); }

        // Code marked is one instruction pinned as code, so nothing found automatically, such as a CPU vector, claims
        // its bytes; analysis goes on from where the instruction does.
        List<int> entries = [];
        foreach (uint entry in Hints.Entries)
        {
            if (map.TryOffset(entry, out int offset) && !InData(project, entry)) { entries.Add(offset); }
        }

        List<uint> after = [];
        int claimed = -1;
        int firstPin = map.Length;
        foreach (int offset in entries.Distinct().Order())
        {
            if (offset < claimed) { continue; }
            uint entry = map.AddressAtOffset(offset);
            IsaDecodeState state = Hints.Modes.GetValueOrDefault(entry);
            if (!map.TryDecode(Image, offset, map.Length, circular: true, Set, state, out DisassembledInstruction instruction, out _)
                || Enumerable.Range(0, instruction.Size).Any(index => InData(project, map.AddressAtOffset(offset + index))))
            {
                continue;
            }

            int end = offset + instruction.Size;
            if (end - map.Length > firstPin) { continue; }
            firstPin = Math.Min(firstPin, offset);
            claimed = end;
            if (project.InferDecodeModes || end > map.Length || map.AddressAtOffset(end - 1) != entry + instruction.Size - 1)
            {
                // Exact pins can wrap and retain their real flow instead of seeding an unrelated continuation entry.
                (project.PinnedInstructions ??= []).Add(entry);
                continue;
            }

            project.Regions.Add(new AnalysisRegion((int)entry, instruction.Size, AnalysisRegionKind.Code));
            foreach (int next in Continuations(instruction, claimed, map))
            {
                if (map.BankSize != 0 && !map.IsCompleteBank && next >= map.Length) { continue; }
                uint address = map.AddressAtOffset(next) & Set.AddressMask;
                if (map.TryOffset(address, out _) && !InData(project, address)) { after.Add(address); }
            }
        }

        foreach (uint entry in entries.Select(map.AddressAtOffset).Concat(after).Where(entry => !project.EntryPoints.Contains(entry)))
        {
            project.EntryPoints.Add(entry);
        }

        foreach ((uint address, AnalysisCall call) in Hints.Calls) { project.Calls[address] = call; }
        foreach ((uint address, string name) in machine) { project.Symbols[address] = name; }
        foreach ((uint address, string name) in Hints.Names) { project.Symbols[address] = name; }
        foreach ((uint address, string comment) in Hints.Comments.Where(pair => map.TryOffset(pair.Key, out _)))
        {
            project.Comments[address] = comment;
        }

        return project;

        void PinIntersection(uint start, int length, uint address, int count)
        {
            uint from = Math.Max(start, address);
            long to = Math.Min(start + (long)length, address + (long)count);
            if (from < to)
            {
                project.Regions.Add(new AnalysisRegion((int)from, (int)(to - from), AnalysisRegionKind.Data));
            }
        }
    }

    // Hints read addresses of up to 24 bits; each must fit the program's CPU, a data range's end too.
    private void CheckWidth()
    {
        List<uint> addresses = [.. Hints.Entries, .. Hints.Names.Keys, .. Hints.Calls.Keys, .. Hints.Comments.Keys, .. Hints.Modes.Keys];
        addresses.AddRange(Hints.Data.Select(range => range.Start + (uint)range.Length - 1));
        foreach (uint address in addresses.Where(address => address > Set.AddressMask))
        {
            throw new OverflowException($"The hints' address ${address:X} is past the {Cpu}'s ${Set.AddressMask:X}.");
        }
    }

    // Where analysis goes on after an instruction pinned as code, which it does not follow itself: the next, unless a
    // call's subroutine never returns or returns past inline bytes, as the hints say and the analysis would take them;
    // a conditional call goes on to both.
    private List<int> Continuations(DisassembledInstruction instruction, int next, AnalysisImageMap map)
    {
        if (!instruction.Flow.CanFallThrough()) { return []; }
        if (instruction.Flow != DisassemblyFlow.Call
            || instruction.DirectTarget is not { } callee
            || !Hints.Calls.TryGetValue(callee, out AnalysisCall? call))
        {
            return [next];
        }

        List<int> found = instruction.Encoding.IsConditional ? [next] : [];
        if (call.Kind != AnalysisCallKind.NoReturn && InlineLength(call, next, map) is >= 0 and var inline)
        {
            found.Add(next + inline);
        }

        return found;
    }

    // The inline bytes a hinted subroutine reads after its call, or -1 where a zero-terminated run has no end.
    private int InlineLength(AnalysisCall call, int offset, AnalysisImageMap map)
    {
        if (call.Kind == AnalysisCallKind.InlineBytes) { return call.InlineLength; }
        int terminator = offset < Image.Length ? Image.AsSpan(offset).IndexOf((byte)0) : -1;
        if (terminator < 0 && map.IsCompleteBank)
        {
            int head = Image.AsSpan(0, offset).IndexOf((byte)0);
            if (head >= 0) { terminator = Image.Length - offset + head; }
        }

        return terminator < 0 ? -1 : terminator + 1;
    }

    // Whether the project's pinned data holds an address.
    private static bool InData(AnalysisProject project, uint address) => project.Regions.Any(region =>
        region.Kind == AnalysisRegionKind.Data && address >= region.Address && address < region.Address + (long)region.Length);
}
