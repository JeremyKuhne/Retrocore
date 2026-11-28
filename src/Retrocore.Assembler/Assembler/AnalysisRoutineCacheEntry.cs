// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  A routine's analysis with what it depends on.
/// </summary>
/// <param name="Summary">The analysis.</param>
/// <param name="Visited">The addresses it reached, in order.</param>
/// <param name="Bytes">
///  For each address, <see cref="AnalysisRoutineCache.Window"/> pairs of the byte there and its flags (1 assembled,
///  2 changed by a store).
/// </param>
/// <param name="Callees">Each callee it took, in order: whether as a tail call, its address, and its summary.</param>
internal sealed record AnalysisRoutineCacheEntry(
    AnalysisRoutineSummary Summary,
    ushort[] Visited,
    byte[] Bytes,
    List<(bool Tail, ushort Address, AnalysisRoutineSummary? Summary)> Callees);
