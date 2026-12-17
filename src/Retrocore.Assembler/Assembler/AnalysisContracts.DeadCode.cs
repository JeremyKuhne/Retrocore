// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Assembler;

internal sealed partial class AnalysisContracts
{
    /// <summary>
    ///  Gets, for each condition that goes one way, the instructions that only the way it never goes reaches.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Code is live where something may enter it, and from there along every way the code can go but the ways
    ///   fixed conditions never go. What may enter code: a routine the analysis followed, a call's target, the
    ///   address of a documented definition, an exported label, an address a table or an operand names other than as
    ///   a jump's or branch's target, a number the code or data holds, and a label nothing jumps or branches to,
    ///   which another program may enter by its address. A label that is only jumped or branched to is entered only
    ///   that way. Code the way a condition never goes reaches, along every way the code can go, that is not live is
    ///   that condition's.
    ///  </para>
    /// </remarks>
    /// <param name="report">The report <see cref="Check"/> made.</param>
    /// <returns>
    ///  The fixed conditions by address, each with the addresses of the instructions only its other way reaches, in
    ///  address order; none for a condition whose other way reaches nothing of its own.
    /// </returns>
    internal Dictionary<ushort, IReadOnlyList<ushort>> DeadCode(AnalysisContractReport report)
    {
        IReadOnlyDictionary<ushort, bool> fixedConditions = report.FixedConditions;
        HashSet<ushort> roots = [.. _analyzed.Keys, .. _contracts.Keys, .. _callSites.Keys, .. _exported, .. _referenced];
        roots.UnionWith(_numbers);
        roots.UnionWith(_vectors);
        roots.UnionWith(_labels.Where(label => !_targets.Contains(label)));
        foreach (DocumentationTopic topic in _documentation.Topics)
        {
            if (topic.Value is { } value) { roots.Add((ushort)value); }
        }

        // What the analyses followed is live too, as code a skip byte, .byte $2C, runs into after data.
        HashSet<ushort> live = [];
        Queue<ushort> work = [];
        foreach (AnalysisRoutineSummary? analyzed in _analyzed.Values)
        {
            if (analyzed is null) { continue; }
            roots.UnionWith(analyzed.Visited);
        }

        foreach (ushort root in roots)
        {
            if (_instructionSet.Contains(root) && live.Add(root)) { work.Enqueue(root); }
        }

        while (work.TryDequeue(out ushort at))
        {
            Cancellation.ThrowIfCancellationRequested();
            foreach (ushort next in Successors(at, fixedConditions))
            {
                if (live.Add(next)) { work.Enqueue(next); }
            }
        }

        Dictionary<ushort, IReadOnlyList<ushort>> dead = [];
        foreach ((ushort at, bool taken) in fixedConditions)
        {
            Cancellation.ThrowIfCancellationRequested();
            if (!_engine.TryDecode(at, out DisassembledInstruction instruction)) { continue; }
            ushort next = (ushort)(at + instruction.Size);

            // The way never gone: past a branch or return always taken, the code after it; a branch never taken,
            // its target. A call goes on after it either way, and its callee is entered as a routine of its own.
            ushort? way = instruction.Flow == DisassemblyFlow.ConditionalBranch
                ? taken ? next : (ushort?)instruction.DirectTarget
                : ConditionalReturn(instruction) && taken ? next : null;

            if (way is not { } start || !_instructionSet.Contains(start) || live.Contains(start)) { continue; }
            HashSet<ushort> reached = [start];
            work.Enqueue(start);
            while (work.TryDequeue(out ushort from))
            {
                Cancellation.ThrowIfCancellationRequested();
                foreach (ushort to in Successors(from, fixedConditions))
                {
                    if (!live.Contains(to) && reached.Add(to)) { work.Enqueue(to); }
                }
            }

            dead[at] = [.. reached.Order()];
        }

        return dead;
    }

    // The instructions the code at an address can go to next, but the way a fixed condition never goes: the next one
    // unless it jumps, returns or stops, and a direct jump's or branch's target. A call is taken to return.
    private IEnumerable<ushort> Successors(ushort at, IReadOnlyDictionary<ushort, bool> fixedConditions)
    {
        if (!_engine.TryDecode(at, out DisassembledInstruction instruction)) { yield break; }
        bool? decided = fixedConditions.TryGetValue(at, out bool taken) ? taken : null;
        ushort next = (ushort)(at + instruction.Size);
        bool goesOn = instruction.Flow switch
        {
            DisassemblyFlow.Jump or DisassemblyFlow.IndirectJump or DisassemblyFlow.Stop => false,
            DisassemblyFlow.Break => MayResumeAfterBreak(instruction),
            DisassemblyFlow.Return => false,
            DisassemblyFlow.ConditionalBranch => decided != true,
            _ => !ConditionalReturn(instruction) || decided != true
        };

        if (goesOn && _instructionSet.Contains(next)) { yield return next; }
        bool jumps = instruction.Flow == DisassemblyFlow.Jump
            || (instruction.Flow == DisassemblyFlow.ConditionalBranch && decided != false);

        if (jumps && (ushort?)instruction.DirectTarget is { } target && _instructionSet.Contains(target))
        {
            yield return target;
        }
    }

    /// <summary>
    ///  Gets what kind of conditional instruction is at an address, for a message: a branch, call or return.
    /// </summary>
    /// <param name="at">The address.</param>
    /// <returns>The word.</returns>
    internal string ConditionKind(ushort at)
    {
        if (!_engine.TryDecode(at, out DisassembledInstruction instruction)) { return "branch"; }
        if (instruction.Flow == DisassemblyFlow.Call) { return "call"; }
        return ConditionalReturn(instruction) ? "return" : "branch";
    }

    /// <summary>
    ///  Gets the size of the instruction at an address, or 1 where there is none.
    /// </summary>
    /// <param name="at">The address.</param>
    /// <returns>The size.</returns>
    internal int SizeAt(ushort at) => _engine.TryDecode(at, out DisassembledInstruction instruction) ? instruction.Size : 1;

    // Whether an instruction returns on a condition, as the Z80's RET NZ: it may pull and pulls nothing for sure, as
    // the engine reads it.
    private static bool ConditionalReturn(DisassembledInstruction instruction) =>
        instruction.Flow == DisassemblyFlow.Next
            && instruction.Effects.MayPull != 0
            && instruction.Effects.BytesPulled(state: default) == 0
            && instruction.Effects.MayPush == 0;
}
