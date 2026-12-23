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
/// <param name="Uses">Where the code uses a variable by its name, in order.</param>
internal sealed record BcplProcedure(IReadOnlyList<(int First, int Last)> Parts, IReadOnlyList<BcplUse> Uses)
{
    /// <summary>
    ///  Gets the variables that have a value as the code comes to a word, with their places in the stack frame.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The compiler gives a place in the frame to one variable after another, as their blocks end, and says nothing
    ///   of where. The variable of a place is the one used last before the word, in the order of the code. When none
    ///   is, it is a parameter if the first use reads it: a variable of the procedure's own is stored first.
    ///  </para>
    /// </remarks>
    /// <param name="word">The word, from 1.</param>
    /// <returns>The variables, in the order of their places; none for a word of other code.</returns>
    internal IEnumerable<(string Name, int Offset)> Variables(int word)
    {
        if (!Parts.Any(part => word >= part.First && word <= part.Last)) { return []; }
        IEnumerable<BcplUse> current = Uses.GroupBy(use => use.Offset)
            .Select(uses => (Before: uses.LastOrDefault(use => use.Word < word), First: uses.First()))
            .Select(uses => uses.Before ?? (uses.First.Stores ? null : uses.First))
            .OfType<BcplUse>();

        // Of two with a name, in blocks one after another, the one used last is there.
        return current.GroupBy(use => use.Name)
            .Select(uses => uses.OrderBy(use => use.Word < word ? use.Word : 0).Last())
            .OrderBy(use => use.Offset)
            .Select(use => (use.Name, use.Offset));
    }
}
