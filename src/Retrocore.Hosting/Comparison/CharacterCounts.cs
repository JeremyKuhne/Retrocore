// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  How often lines have each character.
/// </summary>
/// <remarks>
///  <para>
///   After <c>LineRangeFragment</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES).
///  </para>
/// </remarks>
internal sealed class CharacterCounts
{
    private readonly Dictionary<char, int> _counts = [];
    private int _total;

    /// <summary>
    ///  Counts the characters of some lines, with their ends.
    /// </summary>
    /// <param name="lines">All the lines.</param>
    /// <param name="range">Which to count.</param>
    /// <returns>The counts.</returns>
    internal static CharacterCounts Of(IReadOnlyList<string> lines, DiffRange range)
    {
        CharacterCounts counts = new();
        for (int line = range.Start; line < range.End; line++)
        {
            foreach (char character in lines[line]) { counts.Add(character); }
            counts.Add('\n');
        }

        return counts;
    }

    /// <summary>
    ///  Gets how much of these characters and of others is the same, in any order.
    /// </summary>
    /// <param name="other">The others.</param>
    /// <returns>From 0 for nothing to 1 for all.</returns>
    internal double Similarity(CharacterCounts other)
    {
        int same = 0;
        foreach ((char character, int count) in _counts)
        {
            same += Math.Min(count, other._counts.GetValueOrDefault(character));
        }

        return 2.0 * same / (_total + other._total);
    }

    private void Add(char character)
    {
        CollectionsMarshal.GetValueRefOrAddDefault(_counts, character, out _)++;
        _total++;
    }
}
