// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  A BCPL procedure's code and where it uses its local variables.
/// </summary>
/// <param name="Parts">
///  The first and the last word of each part of its code, from 1: a procedure inside it comes between two. The first
///  part begins after the call of the runtime that makes its stack frame, and until then AC2 has the caller's.
/// </param>
/// <param name="Parameters">The parameters, in the frame from its fifth word on, null for one without a name.</param>
/// <param name="Uses">Where the code uses the frame, in order.</param>
internal sealed record BcplProcedure(
    IReadOnlyList<(int First, int Last)> Parts,
    IReadOnlyList<string?> Parameters,
    IReadOnlyList<BcplUse> Uses)
{
    private const int FirstParameter = 4;

    /// <summary>
    ///  Gets the variables that have a value as the code comes to a word, with their places in the stack frame.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The compiler gives a place in the frame to one variable after another, as their blocks end, and doesn't say
    ///   where that is. So the variable of a place is the one used last before the word, in the order of the code, and
    ///   a parameter until then. Of several with a name, the one that the code uses next is meant, or without one the
    ///   last used.
    ///  </para>
    /// </remarks>
    /// <param name="word">The word, from 1.</param>
    /// <returns>The variables, in the order of their places; none for a word of other code.</returns>
    internal IEnumerable<(string Name, int Offset)> Variables(int word)
    {
        if (!Parts.Any(part => word >= part.First && word <= part.Last)) { return []; }
        SortedDictionary<int, BcplUse> frame = [];
        foreach ((int index, string? name) in Parameters.Index())
        {
            frame[FirstParameter + index] = new(0, name, FirstParameter + index);
        }

        foreach (BcplUse use in Uses.TakeWhile(use => use.Word < word)) { frame[use.Offset] = use; }
        return frame.Values
            .Where(use => use.Name is not null && IsMeant(use))
            .Select(use => (use.Name ?? "", use.Offset));

        bool IsMeant(BcplUse use)
        {
            BcplUse[] same = [.. frame.Values.Where(other => other.Name == use.Name)];
            if (same.Length == 1) { return true; }
            foreach (BcplUse next in Uses.Where(next => next.Word >= word && next.Name == use.Name))
            {
                if (same.Any(other => other.Offset == next.Offset)) { return use.Offset == next.Offset; }
            }

            return use.Word == same.Max(other => other.Word);
        }
    }
}
