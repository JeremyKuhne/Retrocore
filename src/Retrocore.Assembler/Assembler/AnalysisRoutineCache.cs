// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;

namespace Retrocore.Assembler;

/// <summary>
///  The analyses of routines from one check of a program, for the next check of it to take where neither the code
///  they followed nor what they took of their callees has changed, as after an edit elsewhere.
/// </summary>
/// <remarks>
///  <para>
///   Without a memory map, a routine's analysis depends only on the instruction set, the address it starts at and its
///   other entries, the bytes of the instructions it reached (with those after them that the CPU may read ahead), which
///   of those bytes the source assembles and which a store may change, and the summaries it took of the routines it
///   calls or goes on into. Each analysis is kept with those, and taken again only when all of them are the same. A
///   callee's summary is compared by what the engine takes of it. One cache serves one program in one instruction set;
///   the checks may overlap, as when an edit cancels a check still running, since each entry is checked before it is
///   taken.
///  </para>
/// </remarks>
internal sealed class AnalysisRoutineCache
{
    /// <summary>
    ///  The bytes the decoder may read from an instruction's address: the longest instruction, and the byte after it
    ///  that the CPU may read ahead.
    /// </summary>
    internal const int Window = 9;

    private ConcurrentDictionary<(ushort Entry, string Own), AnalysisRoutineCacheEntry> _entries = new();
    private ConcurrentDictionary<(ushort Entry, string Own), AnalysisRoutineCacheEntry> _used = new();

    /// <summary>
    ///  Gets the number of analyses taken from the cache in the last check.
    /// </summary>
    internal int Reused { get; private set; }

    /// <summary>
    ///  Gets the number of analyses the last check made afresh.
    /// </summary>
    internal int Made { get; private set; }

    /// <summary>
    ///  Starts a check: the analyses it neither takes nor makes are dropped when it ends.
    /// </summary>
    internal void Begin()
    {
        _used = new();
        Reused = 0;
        Made = 0;
    }

    /// <summary>
    ///  Ends a check that ran to the end, keeping only what it took or made.
    /// </summary>
    internal void End() => _entries = _used;

    /// <summary>
    ///  Finds a routine's earlier analysis.
    /// </summary>
    /// <param name="entry">The routine's address.</param>
    /// <param name="own">Its other entries.</param>
    /// <returns>The entry, or null.</returns>
    internal AnalysisRoutineCacheEntry? Find(ushort entry, IReadOnlySet<ushort>? own) =>
        _entries.TryGetValue((entry, Key(own)), out AnalysisRoutineCacheEntry? found) ? found : null;

    /// <summary>
    ///  Records that a check took or made an analysis.
    /// </summary>
    /// <param name="entry">The routine's address.</param>
    /// <param name="own">Its other entries.</param>
    /// <param name="analysis">The analysis.</param>
    /// <param name="reused">Whether it was taken from the cache.</param>
    internal void Keep(ushort entry, IReadOnlySet<ushort>? own, AnalysisRoutineCacheEntry analysis, bool reused)
    {
        (ushort, string) key = (entry, Key(own));
        _used[key] = analysis;
        _entries[key] = analysis;
        if (reused) { Reused++; }
        else { Made++; }
    }

    private static string Key(IReadOnlySet<ushort>? own) =>
        own is null || own.Count == 0 ? "" : string.Join(',', own.Order());

    /// <summary>
    ///  Gets whether two summaries of a callee are the same to its callers: everything the engine takes of one.
    /// </summary>
    /// <param name="first">One summary, or null for a callee under analysis.</param>
    /// <param name="second">The other.</param>
    /// <returns>Whether they are the same.</returns>
    internal static bool SameToCallers(AnalysisRoutineSummary? first, AnalysisRoutineSummary? second) =>
        ReferenceEquals(first, second)
            || (first is not null
                && second is not null
                && first.KeptRegisters == second.KeptRegisters
                && first.KeptFlags == second.KeptFlags
                && first.UnknownRegisters == second.UnknownRegisters
                && first.UnknownFlags == second.UnknownFlags
                && first.ChangesCallerStack == second.ChangesCallerStack
                && first.UnboundedStackEffect == second.UnboundedStackEffect
                && first.StackAddresses == second.StackAddresses
                && first.WritesThroughPointers == second.WritesThroughPointers
                && first.MayChangeCode == second.MayChangeCode
                && first.Returns == second.Returns
                && first.Breaks == second.Breaks
                && (first.Incomplete is null) == (second.Incomplete is null)
                && first.Documented == second.Documented);
}
