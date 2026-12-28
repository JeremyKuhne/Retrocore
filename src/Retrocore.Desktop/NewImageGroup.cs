// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The machines whose disks and tapes New Image lists together.
/// </summary>
/// <param name="Name">The name in the list.</param>
/// <param name="Kinds">What the ids of its kinds of image start with, or are.</param>
/// <param name="Families">What the names of its machines' families, or of the machines, start with.</param>
internal sealed record NewImageGroup(string Name, string[] Kinds, string[] Families)
{
    private const string Any = "Any machine";

    // The first that fits is a kind's, or a machine's, so a longer start comes before a shorter one.
    private static readonly NewImageGroup[] s_groups =
    [
        new("Macintosh and Lisa", ["mac", "lisa", "blank-35", "blank-profile"], ["Macintosh", "Apple Lisa", "Lisa"]),
        new("Apple II, III and Apple-1", ["dos3", "prodos", "pascal", "cpm-softcard", "blank-apple2", "tape-apple1"], ["Apple"]),
        new("Commodore", ["commodore", "cpm-c", "tape-c64", "tape-vic20", "tape-pet", "blank-commodore"], ["Commodore", "VIC"]),
        new("Atari ST", ["atarist"], ["Atari ST"]),
        new("Atari 8-bit", ["atari", "mydos", "tape-atari"], ["Atari"]),
        new("IBM PC and Tandy 1000", ["msdos"], ["IBM", "Tandy 1000"]),
        new("TRS-80 Model 100", ["tpdd", "tape-model100"], ["TRS-80 Model 100"]),
        new("TRS-80", ["ldos", "trsdos", "lsdos", "cpm-model4", "tape-trs80"], ["TRS-80"]),
        new("Color Computer and Dragon", ["rsdos", "dragondos", "os9", "tape-coco"], ["Color Computer", "Dragon"]),
        new("BBC Micro", ["acorn", "adfs", "tape-bbc"], ["BBC"]),
        new("Coleco Adam", ["adam", "cpm-adam"], ["Coleco"]),
        new("TI-99", ["ti99", "tape-ti99"], ["TI-99"]),
        new("MSX", ["msx"], ["MSX"]),
        new("Altair and Kaypro", ["cpm-altair", "cpm-kaypro", "cpm-8inch", "tape-altair"], ["Altair", "Kaypro"]),
        new("Xerox Alto", ["alto"], ["Xerox"])
    ];

    /// <summary>
    ///  Lists the kinds of image to make: those of a machine first, and one row for each group of the others, which opens
    ///  to its own. Typing looks through them all, by system, machine and extension.
    /// </summary>
    /// <param name="machine">The machine that is on, or null.</param>
    /// <returns>The rows.</returns>
    internal static IReadOnlyList<QuickPickItem<NewImageKind>> List(CatalogMachine? machine)
    {
        string? own = machine is null ? null : Of(MachineDirectory.Family(machine), group => group.Families);
        List<QuickPickItem<NewImageKind>> first = [];
        List<QuickPickItem<NewImageKind>> others = [];
        foreach (NewImageKind kind in NewImage.All)
        {
            string group = Of(kind.Id, group => group.Kinds) ?? Any;
            string extensions = string.Join(" ", kind.Extensions);
            (group == own ? first : others).Add(new()
            {
                Label = kind.System,
                Description = extensions,
                Words = $"{kind.System}\n{group}\n{extensions}",
                Group = group == own ? null : group,
                Value = kind
            });
        }

        // By name, with what fits any at the end.
        List<string> order = [.. s_groups.Select(group => group.Name).Order(StringComparer.CurrentCultureIgnoreCase), Any];
        others = [.. others.OrderBy(item => order.IndexOf(item.Group ?? Any))];
        return first.Count == 0
            ? others
            : [Heading($"For the {machine?.Label}"), .. first, Heading("For other machines"), .. others];

        static QuickPickItem<NewImageKind> Heading(string label) => new() { Label = label, Separator = true };
    }

    private static string? Of(string name, Func<NewImageGroup, string[]> starts) => Array.Find(
        s_groups,
        group => Array.Exists(starts(group), start => name.StartsWith(start, StringComparison.Ordinal)))?.Name;
}
