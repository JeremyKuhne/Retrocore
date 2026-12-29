// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  What documents count on of the printers' fonts, by which one release is checked against the last.
/// </summary>
/// <remarks>
///  <para>
///   A document names a font, and the one that is installed under the name is used, not the one in the document. So the
///   fonts of a name have to keep what documents count on, as <see cref="PrinterFont.Version"/> says. <c>fonts.json</c>
///   in a release has each font's version, its lines, the names of its modes by their numbers, and how wide each
///   character is in each mode.
///  </para>
/// </remarks>
internal static class PrinterFontRelease
{
    // More characters than this are only counted.
    private const int MostListed = 24;

    // What all a font's files share and is our choice, not the printer's, and how a message says it.
    private static readonly (string Key, string What)[] s_shared = [("naturalSize", "natural size"), ("unitsPerEm", "units")];

    /// <summary>
    ///  Describes fonts.
    /// </summary>
    /// <param name="fonts">The fonts.</param>
    /// <returns>What <c>fonts.json</c> has.</returns>
    internal static JsonObject Describe(IEnumerable<PrinterFont> fonts)
    {
        JsonObject described = [];
        foreach (PrinterFont font in fonts)
        {
            JsonObject files = [];
            foreach ((bool isBold, bool isItalic) in Styles(font))
            {
                // Without its version, a file only differs from another when the font does.
                byte[] file = (font with { Version = new(0, 0) }).ToTrueType(isBold, isItalic);
                files.Add(font.FileName(isBold, isItalic), new JsonObject
                {
                    ["sha256"] = Convert.ToHexStringLower(SHA256.HashData(file)),
                    ["widths"] = Widths(font, isBold, isItalic)
                });
            }

            described.Add(font.Family, new JsonObject
            {
                ["version"] = font.Version.ToString(),
                ["naturalSize"] = PrinterFont.NaturalSize,
                ["unitsPerEm"] = TrueTypeFont.UnitsPerEm,
                ["ascent"] = TrueTypeFont.Ascent,
                ["descent"] = TrueTypeFont.Descent,
                ["underlineRow"] = font.UnderlineRow,
                ["underline"] = font.HasUnderline,
                ["modes"] = new JsonObject(font.Modes.Select(mode => KeyValuePair.Create(Number(mode.Set), (JsonNode?)mode.Name))),
                ["files"] = files
            });
        }

        return described;
    }

    /// <summary>
    ///  Gets the fonts' files, by their styles.
    /// </summary>
    /// <param name="font">The font.</param>
    /// <returns>The styles that it has.</returns>
    internal static IEnumerable<(bool IsBold, bool IsItalic)> Styles(PrinterFont font) => font.HasItalic
        ? [(false, false), (true, false), (false, true), (true, true)]
        : [(false, false), (true, false)];

    /// <summary>
    ///  Checks fonts against those of the last release.
    /// </summary>
    /// <param name="last">What <see cref="Describe"/> said of those.</param>
    /// <param name="now">What it says of these.</param>
    /// <returns>What can't be released, in sentences.</returns>
    internal static List<string> Check(JsonObject last, JsonObject now)
    {
        List<string> problems = [];
        foreach ((string name, JsonNode? node) in last)
        {
            JsonObject before = node?.AsObject() ?? throw new JsonException($"{name} is empty.");
            if (now[name] is not JsonObject after)
            {
                problems.Add($"{name} is missing. Documents name it, so it has to stay.");
                continue;
            }

            string[] changes = [.. Breaks(before, after)];
            if (changes.Length != 0)
            {
                problems.Add($"{name} changes what documents count on: {string.Join("; ", changes)}. It needs another name.");
            }

            CheckVersion(name, before, after, problems);
        }

        return problems;
    }

    /// <summary>
    ///  Finds the fonts that set a document's lines or pages otherwise than those of the last release.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Such a change is a fix, that makes the font more like the printer, so the font keeps its name. The release's notes
    ///   say it, as a document that was made with the older font can have its lines broken at other places.
    ///  </para>
    /// </remarks>
    /// <param name="last">What <see cref="Describe"/> said of those.</param>
    /// <param name="now">What it says of these.</param>
    /// <returns>What has changed for each font, as items of a Markdown list.</returns>
    internal static List<string> LayoutChanges(JsonObject last, JsonObject now)
    {
        List<string> changed = [];
        foreach ((string name, JsonNode? node) in last)
        {
            if (node is not JsonObject before || now[name] is not JsonObject after) { continue; }
            List<string> changes = [];
            if (!JsonNode.DeepEquals(before["ascent"], after["ascent"]) || !JsonNode.DeepEquals(before["descent"], after["descent"]))
            {
                changes.Add("its line height");
            }

            (SortedSet<Rune> resized, SortedSet<Rune> removed) = ChangedCharacters(before, after);
            if (resized.Count != 0) { changes.Add($"the width of {List(resized)}"); }
            if (removed.Count != 0) { changes.Add($"without {List(removed)}"); }
            if (changes.Count != 0) { changed.Add($"- {name}: {string.Join("; ", changes)}"); }
        }

        return changed;
    }

    private static void CheckVersion(string name, JsonObject before, JsonObject after, List<string> problems)
    {
        Version old = Version.Parse(Text(before["version"]));
        Version current = Version.Parse(Text(after["version"]));
        bool isSame = JsonNode.DeepEquals(Hashes(before), Hashes(after));
        if (!isSame && current <= old)
        {
            problems.Add($"{name} has changed since version {old}, and is still {current}. Raise it.");
        }

        if (isSame && current != old)
        {
            problems.Add($"{name} is version {current}, but nothing has changed since {old}.");
        }
    }

    private static JsonObject Hashes(JsonObject font) =>
        new(Part(font, "files").Select(file => KeyValuePair.Create(file.Key, file.Value?["sha256"]?.DeepClone())));

    private static IEnumerable<string> Breaks(JsonObject before, JsonObject after)
    {
        foreach ((string key, string what) in s_shared)
        {
            if (!JsonNode.DeepEquals(before[key], after[key])) { yield return $"its {what}"; }
        }

        if (HasUnderline(before) && !HasUnderline(after)) { yield return "its underline, which is missing"; }
        foreach ((string set, JsonNode? mode) in Part(before, "modes"))
        {
            if (!JsonNode.DeepEquals(mode, after["modes"]?[set])) { yield return $"set {set}, which was {mode}"; }
        }

        foreach ((string file, _) in Part(before, "files"))
        {
            if (after["files"]?[file] is not JsonObject) { yield return $"{file}, which is missing"; }
        }
    }

    // The characters that have another width in any mode of any file, and those that a mode or a file no longer has.
    private static (SortedSet<Rune> Resized, SortedSet<Rune> Removed) ChangedCharacters(JsonObject before, JsonObject after)
    {
        SortedSet<Rune> resized = [];
        SortedSet<Rune> removed = [];
        foreach ((string file, JsonNode? had) in Part(before, "files"))
        {
            foreach ((string set, JsonNode? widths) in had?["widths"]?.AsObject() ?? [])
            {
                // Without the file or the mode, the font isn't released under its name.
                if (after["files"]?[file]?["widths"]?[set] is not { } has) { continue; }
                Dictionary<Rune, int> now = Read(has);
                foreach ((Rune character, int width) in Read(widths))
                {
                    if (!now.TryGetValue(character, out int other)) { removed.Add(character); }
                    else if (other != width) { resized.Add(character); }
                }
            }
        }

        resized.ExceptWith(removed);
        return (resized, removed);
    }

    // Two backticks, as one of the characters is a backtick. A space wouldn't show.
    private static string List(SortedSet<Rune> characters) => characters.Count > MostListed
        ? $"{characters.Count} characters"
        : $"`` {string.Join(' ', characters.Select(rune => rune.Value == ' ' ? "space" : rune.ToString()))} ``";

    private static bool HasUnderline(JsonObject font) => font["underline"]?.GetValue<bool>() == true;

    // The characters by how wide they are, for each set, with 0 for none.
    private static JsonObject Widths(PrinterFont font, bool isBold, bool isItalic)
    {
        PrinterGlyph[] characters = PrintedAccents.Add(font, isItalic);
        JsonObject sets = [];
        foreach (PrinterFontMode chosen in font.Modes.Prepend(PrinterFontMode.Normal))
        {
            PrinterFontMode mode = isBold ? chosen.WhenEmphasized ?? chosen : chosen;
            IReadOnlyList<PrinterGlyph> own = isItalic ? mode.Italic : mode.Upright;
            JsonObject widths = [];
            foreach (IGrouping<int, PrinterGlyph> group in (own.Count != 0 ? own : characters)
                .GroupBy(glyph => TrueTypeFont.Width(font, glyph, mode))
                .OrderBy(group => group.Key))
            {
                widths.Add(Number(group.Key), string.Concat(group.Select(glyph => glyph.Character)));
            }

            sets.Add(Number(chosen.Set), widths);
        }

        return sets;
    }

    private static Dictionary<Rune, int> Read(JsonNode? widths)
    {
        Dictionary<Rune, int> read = [];
        foreach ((string width, JsonNode? characters) in widths?.AsObject() ?? [])
        {
            foreach (Rune character in Text(characters).EnumerateRunes())
            {
                read[character] = int.Parse(width, CultureInfo.InvariantCulture);
            }
        }

        return read;
    }

    private static JsonObject Part(JsonObject font, string name) => font[name]?.AsObject() ?? [];

    private static string Text(JsonNode? node) => node?.GetValue<string>() ?? "";

    private static string Number(int value) => value.ToString(CultureInfo.InvariantCulture);
}
