// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Hosting;

/// <summary>
///  What an image's file name says it is, such as <c>Adventure, The v1.0 (1983)(Example)(Disk 1 of 2)[a]</c>.
/// </summary>
/// <param name="Title">The title.</param>
/// <param name="Version">The version, such as <c>1.0</c>, or null.</param>
/// <param name="Marks">
///  The other marks, such as <c>PAL</c> and <c>[a]</c>, which tell copies and editions apart, or null.
/// </param>
/// <param name="Publisher">The publisher, or null.</param>
/// <param name="Year">The year, or null.</param>
/// <param name="Label">Which of the release's disks or sides it is, such as <c>Disk 1</c>, or null.</param>
/// <param name="IsDescribed">Whether the name gives a year, as only names written to describe an image do.</param>
/// <remarks>
///  <para>
///   The names are those that collections of images use: the title and version, then the date, the publisher and which
///   disk it is in parentheses, and marks such as a crack's or an alternate's in brackets. A name with none of these is a title, but
///   for a disk or side at its end. A part at its end is left in the title, as it is as likely to be a sequel.
///  </para>
/// </remarks>
internal sealed partial record ImageName(string Title, string? Version, string? Marks, string? Publisher, int? Year, string? Label, bool IsDescribed)
{
    /// <summary>
    ///  Reads a file's name.
    /// </summary>
    /// <param name="stem">The name, without its folder and extension.</param>
    /// <returns>What it says.</returns>
    internal static ImageName Of(string stem)
    {
        string name = stem.Contains(' ') ? stem : stem.Replace('_', ' ');
        int start = name.IndexOfAny(['(', '['], 1 < name.Length ? 1 : 0);
        string head = (start < 0 ? name : name[..start]).Trim();
        int? year = null;
        string? publisher = null;
        List<string> label = [];
        List<string> marks = [];
        bool dated = false;
        bool next = false;
        foreach (Match mark in start < 0 ? [] : Mark().Matches(name[start..]).AsEnumerable())
        {
            string text = mark.Groups["round"].Value.Trim();
            if (mark.Groups["square"].Success)
            {
                marks.Add($"[{mark.Groups["square"].Value.Trim()}]");
            }
            else if (!dated && Date().IsMatch(text))
            {
                // A date can be unknown in part, such as 19xx.
                dated = next = true;
                if (int.TryParse(text[..4], NumberStyles.None, CultureInfo.InvariantCulture, out int known))
                {
                    year = known;
                }
            }
            else if (Part().Match(text) is { Success: true } part)
            {
                next = false;
                label.Add(PartOf(part));
                if (part.Groups["says"].Success) { label.Add(part.Groups["says"].Value); }
            }
            else if (next)
            {
                // The publisher follows the date, and is a dash when it is not known.
                next = false;
                if (text.Length != 0 && text != "-") { publisher = InOrder(text); }
            }
            else if (label.Count != 0 && text.Length != 0)
            {
                // What the disk's own label says follows which disk it is.
                label.Add(text);
            }
            else if (text.Length != 0)
            {
                // A country, a language or a television standard: another edition.
                marks.Add(text);
            }
        }

        if (label.Count == 0 && PartAtEnd().Match(head) is { Success: true } last && last.Index != 0)
        {
            label.Add(PartOf(last));
            head = head[..last.Index].TrimEnd(' ', '-', '_', ',', '.');
        }

        string? number = null;
        if (VersionAtEnd().Match(head) is { Success: true } version && version.Index != 0)
        {
            string found = version.Groups["version"].Value;
            number = found is ['v' or 'V', ..] ? found[1..] : found;
            head = head[..version.Index].TrimEnd(' ', '-', ',');
        }

        return new(
            head.Length == 0 ? stem : InOrder(head),
            number,
            marks.Count == 0 ? null : string.Join(' ', marks),
            publisher,
            year,
            label.Count == 0 ? null : string.Join(", ", label),
            dated);
    }

    /// <summary>
    ///  Gets whether the title is a name that a disk has before anyone names it, such as <c>disk0047</c> or <c>12</c>.
    /// </summary>
    internal bool IsPlain => Plain().IsMatch(Title);

    // "Adventure, The" is "The Adventure".
    private static string InOrder(string text)
    {
        foreach (string article in (string[])["The", "A", "An"])
        {
            if (text.EndsWith($", {article}", StringComparison.OrdinalIgnoreCase))
            {
                return $"{article} {text[..^(article.Length + 2)]}";
            }
        }

        return text;
    }

    private static string PartOf(Match part)
    {
        string kind = part.Groups["kind"].Value.ToLowerInvariant() is var word && word == "disc" ? "disk" : word;
        string which = part.Groups["number"].Value.ToUpperInvariant();
        if (int.TryParse(which, NumberStyles.None, CultureInfo.InvariantCulture, out int number))
        {
            which = number.ToString(CultureInfo.InvariantCulture);
        }

        string label = $"{char.ToUpperInvariant(kind[0])}{kind[1..]} {which}";
        return part.Groups["side"] is { Success: true } side ? $"{label}, Side {side.Value.ToUpperInvariant()}" : label;
    }

    [GeneratedRegex(@"\((?<round>[^()]*)\)|\[(?<square>[^\[\]]*)\]")]
    private static partial Regex Mark();

    [GeneratedRegex(@"^(19|20)[0-9x]{2}(-[0-9x]{2}){0,2}$")]
    private static partial Regex Date();

    [GeneratedRegex(
        @"^(?<kind>disk|disc|side|tape|part|file)\s*(?<number>[0-9]{1,3}|[a-z])(\s*of\s*[0-9]{1,3})?(\s*,?\s*side\s*(?<side>[0-9a-z]))?(\s*-\s*(?<says>.+))?$",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Part();

    [GeneratedRegex(
        @"(^|[ _.,-]+)(?<kind>disk|disc|side|tape)[ _-]*(?<number>[0-9]{1,3}|[a-d])([ _,-]*side[ _-]*(?<side>[0-9a-d]))?$",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex PartAtEnd();

    [GeneratedRegex(@"\s+(?<version>v[0-9][\w.]*|r[0-9]+\w*|rev(ision)?(\.?\s?[0-9][0-9a-z.]*|[.\s]\s?[a-z]))$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex VersionAtEnd();

    [GeneratedRegex(@"^(disk|disc|tape|side|image|untitled|blank|new|copy)?[\s\d_.#-]*$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Plain();
}
