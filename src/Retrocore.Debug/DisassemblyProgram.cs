// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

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
    ///  Tests whether an address is one of the program's bytes.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether the program holds it.</returns>
    internal bool Contains(uint address) => address >= Origin && address < (long)Origin + Image.Length;

    /// <summary>
    ///  Makes an analysis project of the program, its hints and the machine's names for addresses it uses.
    /// </summary>
    /// <param name="machine">The machine's names; the hints' names win over them.</param>
    /// <returns>The project.</returns>
    /// <exception cref="OverflowException">A hint's address is past the CPU's addresses.</exception>
    internal AnalysisProject Project(IReadOnlyDictionary<uint, string> machine)
    {
        CheckWidth();
        AnalysisProject project = new(Image, Origin, Set) { CpuVectors = Hints.CpuVectors };

        // Marks made while debugging can be anywhere in memory, such as on a ROM routine the program calls; only
        // what falls in the image is the disassembler's.
        foreach ((uint start, int length) in Hints.Data)
        {
            long from = Math.Max(start, Origin);
            long to = Math.Min(start + (long)length, Origin + (long)Image.Length);
            if (from < to)
            {
                project.Regions.Add(new AnalysisRegion((int)from, (int)(to - from), AnalysisRegionKind.Data));
            }
        }

        // An origin marked as data is not where code starts.
        if (InData(project, (uint)Origin)) { project.EntryPoints.Remove((uint)Origin); }

        // Code marked is one instruction pinned as code, so nothing found automatically, such as a CPU vector, claims
        // its bytes; analysis goes on from where the instruction does.
        List<uint> entries = [.. Hints.Entries.Where(entry => Contains(entry) && !InData(project, entry)).Distinct().Order()];
        List<uint> after = [];
        long claimed = -1;
        foreach (uint entry in entries)
        {
            if (entry < claimed) { continue; }
            int offset = (int)(entry - Origin);
            if (!Disassembler.TryDecode(Image.AsSpan(offset), entry, Set, out DisassembledInstruction instruction)
                || offset + instruction.Size > Image.Length
                || Enumerable.Range(0, instruction.Size).Any(index => InData(project, entry + (uint)index)))
            {
                continue;
            }

            claimed = entry + instruction.Size;
            project.Regions.Add(new AnalysisRegion((int)entry, instruction.Size, AnalysisRegionKind.Code));
            foreach (long next in Continuations(instruction, claimed))
            {
                // Past the top of memory the CPU goes on at the bottom, as the analysis does.
                uint wrapped = (uint)(next & Set.AddressMask);
                if (Contains(wrapped) && !InData(project, wrapped)) { after.Add(wrapped); }
            }
        }

        foreach (uint entry in entries.Concat(after).Where(entry => !project.EntryPoints.Contains(entry)))
        {
            project.EntryPoints.Add(entry);
        }

        foreach ((uint address, AnalysisCall call) in Hints.Calls) { project.Calls[address] = call; }
        foreach ((uint address, string name) in machine) { project.Symbols[address] = name; }
        foreach ((uint address, string name) in Hints.Names) { project.Symbols[address] = name; }
        foreach ((uint address, string comment) in Hints.Comments.Where(pair => Contains(pair.Key)))
        {
            project.Comments[address] = comment;
        }

        return project;
    }

    // Hints read addresses of up to 24 bits; each must fit the program's CPU, a data range's end too.
    private void CheckWidth()
    {
        List<uint> addresses = [.. Hints.Entries, .. Hints.Names.Keys, .. Hints.Calls.Keys, .. Hints.Comments.Keys];
        addresses.AddRange(Hints.Data.Select(range => range.Start + (uint)range.Length - 1));
        foreach (uint address in addresses.Where(address => address > Set.AddressMask))
        {
            throw new OverflowException($"The hints' address ${address:X} is past the {Cpu}'s ${Set.AddressMask:X}.");
        }
    }

    // Where analysis goes on after an instruction pinned as code, which it does not follow itself: the next, unless a
    // call's subroutine never returns or returns past inline bytes, as the hints say and the analysis would take them;
    // a conditional call goes on to both.
    private List<long> Continuations(DisassembledInstruction instruction, long next)
    {
        if (!GoesOn(instruction.Flow)) { return []; }
        if (instruction.Flow != DisassemblyFlow.Call
            || instruction.DirectTarget is not { } callee
            || !Hints.Calls.TryGetValue(callee, out AnalysisCall? call))
        {
            return [next];
        }

        List<long> found = instruction.Encoding.IsConditional ? [next] : [];
        if (call.Kind != AnalysisCallKind.NoReturn && InlineLength(call, next) is >= 0 and var inline)
        {
            found.Add(next + inline);
        }

        return found;
    }

    // Whether an instruction goes on to the next.
    private static bool GoesOn(DisassemblyFlow flow) =>
        flow is DisassemblyFlow.Next or DisassemblyFlow.ConditionalBranch or DisassemblyFlow.Call or DisassemblyFlow.Wait;

    // The inline bytes a hinted subroutine reads after its call, or -1 where a zero-terminated run has no end.
    private int InlineLength(AnalysisCall call, long next)
    {
        if (call.Kind == AnalysisCallKind.InlineBytes) { return call.InlineLength; }
        int offset = (int)(next - Origin);
        int terminator = offset < Image.Length ? Image.AsSpan(offset).IndexOf((byte)0) : -1;
        return terminator < 0 ? -1 : terminator + 1;
    }

    // Whether the project's pinned data holds an address.
    private static bool InData(AnalysisProject project, uint address) => project.Regions.Any(region =>
        region.Kind == AnalysisRegionKind.Data && address >= region.Address && address < region.Address + (long)region.Length);
}
