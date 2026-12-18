// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

public static partial class Disassembler
{
    /// <summary>
    ///  Analyzes sparse program banks together, tracing direct cross-bank entries without allocating the address gaps.
    /// </summary>
    /// <param name="banks">One flow project per mapped bank, all for the same banked instruction set.</param>
    /// <param name="cancellationToken">Cancellation.</param>
    /// <returns>Independent, exportable snapshots in input order.</returns>
    /// <remarks>
    ///  Cross-bank targets do not mutate the caller's entry points. Mode information must be explicit on each bank;
    ///  inferred modes are not carried across a bank boundary.
    /// </remarks>
    /// <exception cref="ArgumentException">
    ///  Two projects map the same bank, the instruction sets differ or are not banked, or a project uses linear analysis
    ///  or inferred modes.
    /// </exception>
    public static IReadOnlyList<DisassemblyResult> AnalyzeBanks(
        IReadOnlyList<AnalysisProject> banks, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(banks);
        cancellationToken.ThrowIfCancellationRequested();
        if (banks.Count == 0) { return []; }
        InstructionSet set = (banks[0] ?? throw new ArgumentException("Bank projects cannot be null.", nameof(banks))).InstructionSet;
        if (set.PcWrapBits >= set.AddressBits)
        {
            throw new ArgumentException("Sparse analysis requires a banked instruction set.", nameof(banks));
        }

        uint bankMask = set.AddressMask & (uint.MaxValue << set.PcWrapBits);
        Dictionary<uint, int> byBank = [];
        for (int index = 0; index < banks.Count; index++)
        {
            AnalysisProject project = banks[index] ?? throw new ArgumentException("Bank projects cannot be null.", nameof(banks));
            if (project.InstructionSet != set || project.Mode != DisassemblyMode.Flow || project.InferDecodeModes)
            {
                throw new ArgumentException("Bank projects must share one instruction set and use flow with explicit modes.", nameof(banks));
            }

            if (!byBank.TryAdd(project.Origin & bankMask, index))
            {
                throw new ArgumentException("Only one image can be supplied for each program bank.", nameof(banks));
            }
        }

        List<AnalysisEngine> engines = [];
        try
        {
            Queue<int> pending = new();
            bool[] queued = new bool[banks.Count];
            int[] examined = new int[banks.Count];
            for (int index = 0; index < banks.Count; index++)
            {
                cancellationToken.ThrowIfCancellationRequested();
                AnalysisEngine engine = new(banks[index], cancellationToken);
                engines.Add(engine);
                engine.Discover();
                if (!engine.DiscoveredReferences.IsEmpty) { Schedule(index); }
            }

            while (pending.TryDequeue(out int index))
            {
                queued[index] = false;
                ReadOnlySpan<DisassemblyReference> references = engines[index].DiscoveredReferences[examined[index]..];
                examined[index] += references.Length;
                foreach (DisassemblyReference reference in references)
                {
                    cancellationToken.ThrowIfCancellationRequested();
                    bool control = reference.Kind is DisassemblyReferenceKind.Branch
                        or DisassemblyReferenceKind.Jump
                        or DisassemblyReferenceKind.Call
                        or DisassemblyReferenceKind.Vector;

                    if (control
                        && byBank.TryGetValue(reference.Target & bankMask, out int target)
                        && target != index
                        && engines[target].FollowExternalEntry(reference.Target))
                    {
                        Schedule(target);
                    }
                }
            }

            DisassemblyResult[] results = new DisassemblyResult[engines.Count];
            for (int index = 0; index < results.Length; index++)
            {
                cancellationToken.ThrowIfCancellationRequested();
                results[index] = engines[index].Snapshot();
            }

            cancellationToken.ThrowIfCancellationRequested();
            return Array.AsReadOnly(results);

            void Schedule(int index)
            {
                if (queued[index]) { return; }
                queued[index] = true;
                pending.Enqueue(index);
            }
        }
        finally
        {
            foreach (AnalysisEngine engine in engines) { engine.ReturnScratch(); }
        }
    }
}
