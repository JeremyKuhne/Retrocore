// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Desktop;

/// <summary>
///  Text a search looks in, a line at a time: its letters and digits run together, so that <c>trs80</c> finds
///  <c>TRS-80</c>, with where its words start. A run of digits after letters, or letters after digits, is a word too.
/// </summary>
internal sealed class SearchableText
{
    private readonly List<(string Text, HashSet<int> Starts, string Line)> _lines = [];

    /// <summary>
    ///  Makes text to search.
    /// </summary>
    /// <param name="text">The text, whose lines are searched apart.</param>
    internal SearchableText(string text)
    {
        foreach (string line in text.Split('\n', StringSplitOptions.RemoveEmptyEntries))
        {
            List<char> squashed = [];
            HashSet<int> starts = [];
            char before = ' ';
            foreach (char letter in Spelled(line))
            {
                // An accent is part of the letter before it.
                if (CharUnicodeInfo.GetUnicodeCategory(letter) == UnicodeCategory.NonSpacingMark) { continue; }
                if (char.IsLetterOrDigit(letter))
                {
                    bool starting = !char.IsLetterOrDigit(before) || char.IsDigit(before) != char.IsDigit(letter);
                    if (starting) { starts.Add(squashed.Count); }
                    squashed.Add(char.ToLowerInvariant(letter));
                }

                before = letter;
            }

            starts.Add(squashed.Count);
            _lines.Add((string.Concat(squashed), starts, line));
        }
    }

    /// <summary>
    ///  Gets a word's letters and digits, in lower case and without accents, a + being the word plus, as in II+.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <returns>Them, or an empty string for a word that is all punctuation.</returns>
    internal static string Squash(string word) =>
        string.Concat(Spelled(word).Where(char.IsLetterOrDigit)).ToLowerInvariant();

    // Accents apart from their letters, and a + as the word.
    private static string Spelled(string text) =>
        text.Replace("+", "plus", StringComparison.Ordinal).Normalize(NormalizationForm.FormD);

    /// <summary>
    ///  Gets whether a line is just this, once squashed.
    /// </summary>
    /// <param name="squashed">The words, squashed and run together.</param>
    /// <returns>Whether one is.</returns>
    internal bool Has(string squashed) => _lines.Any(line => line.Text == squashed);

    /// <summary>
    ///  Looks for a word where the text's words start.
    /// </summary>
    /// <param name="word">The word, squashed, or all punctuation, which is looked for as it is.</param>
    /// <returns>0 for whole words, 1 for the start of one, or null when it is not there.</returns>
    internal int? Match(string word)
    {
        int? best = null;
        foreach ((string text, HashSet<int> starts, string line) in _lines)
        {
            if (!char.IsLetterOrDigit(word[0]))
            {
                if (line.Contains(word, StringComparison.Ordinal)) { return 0; }
                continue;
            }

            for (int at = text.IndexOf(word, StringComparison.Ordinal); at >= 0; at = text.IndexOf(word, at + 1, StringComparison.Ordinal))
            {
                if (!starts.Contains(at)) { continue; }
                if (starts.Contains(at + word.Length)) { return 0; }
                best = 1;
            }
        }

        return best;
    }
}