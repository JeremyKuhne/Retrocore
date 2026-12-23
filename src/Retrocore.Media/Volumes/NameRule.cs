// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Touki.Text;

namespace Retrocore.Media.Volumes;

/// <summary>
///  What a file system takes as a file's name, enough to make another system's name into one of its own.
/// </summary>
/// <param name="Longest">The longest whole name.</param>
/// <param name="LongestStem">The most characters before the extension.</param>
/// <param name="LongestExtension">The most characters in the extension; in a name without parts, more are none.</param>
/// <param name="Mark">What goes before the extension.</param>
/// <param name="Allows">Whether a character can be in a name, besides the mark.</param>
/// <param name="InPlace">What takes the place of a character that cannot, or null for nothing.</param>
/// <param name="FromLetter">
///  Whether a name starts with a letter, and so does an extension that is a part of its own.
/// </param>
internal sealed record NameRule(
    int Longest,
    int LongestStem,
    int LongestExtension,
    char Mark,
    Func<char, bool> Allows,
    char? InPlace,
    bool FromLetter)
{
    /// <summary>
    ///  Gets whether a name keeps its small letters, rather than having them made capitals.
    /// </summary>
    internal bool KeepsCase { get; init; }

    // Whether a name is two parts, each with its own length, as CP/M's is.
    private bool HasParts => Longest != LongestStem;

    /// <summary>
    ///  Makes a name of 8 characters and an extension of 3 the rule.
    /// </summary>
    /// <param name="mark">What goes before the extension.</param>
    /// <param name="allows">Whether a character can be in a name.</param>
    /// <param name="inPlace">What takes the place of one that cannot, or null for nothing.</param>
    /// <param name="fromLetter">Whether both parts start with a letter.</param>
    /// <returns>The rule.</returns>
    internal static NameRule EightAndThree(char mark, Func<char, bool> allows, char? inPlace, bool fromLetter) =>
        new(12, 8, 3, mark, allows, inPlace, fromLetter);

    /// <summary>
    ///  Makes a name of up to so many characters the rule, in which an extension is only the end of the name.
    /// </summary>
    /// <param name="longest">The longest name.</param>
    /// <param name="allows">Whether a character can be in a name.</param>
    /// <param name="fromLetter">Whether a name starts with a letter.</param>
    /// <returns>The rule.</returns>
    internal static NameRule Whole(int longest, Func<char, bool> allows, bool fromLetter) =>
        new(longest, longest, 5, '.', allows, InPlace: '.', fromLetter);

    /// <summary>
    ///  Gets the nearest name to one that the file system takes: with its extension, what cannot be in it replaced, and
    ///  cut to its length.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="number">A number to put at the end of it, before its extension, or 1 for none.</param>
    /// <returns>The name, in capitals unless <see cref="KeepsCase"/>.</returns>
    internal string Fit(string name, int number)
    {
        int mark = name.AsSpan().LastIndexOfAny('.', '/');
        bool parted = mark > 0 && (HasParts || name.Length - mark - 1 <= LongestExtension);
        string stem = Clean(parted ? name[..mark] : name);
        string extension = parted ? Clean(name[(mark + 1)..]) : "";
        if (FromLetter && (stem.Length == 0 || !char.IsAsciiLetter(stem[0]))) { stem = $"A{stem}"; }
        if (stem.Length == 0) { stem = "A"; }
        if (FromLetter && HasParts && extension.Length != 0 && !char.IsAsciiLetter(extension[0]))
        {
            extension = $"X{extension}";
        }

        if (extension.Length > LongestExtension) { extension = extension[..LongestExtension]; }
        string end = extension.Length == 0 ? "" : $"{Mark}{extension}";
        string digits = number == 1 ? "" : number.ToString(CultureInfo.InvariantCulture);
        int room = Math.Min(LongestStem, Longest - end.Length) - digits.Length;
        if (stem.Length > room) { stem = stem[..room].TrimEnd(' ', '.'); }
        return $"{(stem.Length == 0 ? "A" : stem)}{digits}{end}";
    }

    /// <summary>
    ///  Makes a name's letters capitals, and leaves every character that is not ASCII, which a system can have as another.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The name in capitals.</returns>
    internal static string Capitals(string name) => string.Create(name.Length, name, (capitals, from) =>
    {
        for (int index = 0; index < from.Length; index++)
        {
            capitals[index] = char.IsAsciiLetterLower(from[index]) ? (char)(from[index] - 0x20) : from[index];
        }
    });

    private string Clean(string text)
    {
        using ValueStringBuilder clean = new(stackalloc char[64]);
        foreach (char character in KeepsCase ? text.Trim() : Capitals(text.Trim()))
        {
            if (Allows(character)) { clean.Append(character); } else if (InPlace is { } other) { clean.Append(other); }
        }

        return clean.ToString();
    }
}
