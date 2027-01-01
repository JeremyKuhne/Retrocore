// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

// Finds locations that no instruction addresses by the bare name.
internal static partial class SymbolsCommand
{
    // The locations with a name in capitals that no instruction addresses by the bare name, with those already known:
    //
    // - One that instructions only index or address with a number added, as Apple-1 BASIC's stacks. An offset into a structure
    //   is indexed too, but these sources write it in decimal, and an address in hex.
    // - One in four hex digits, whose halves may be all that is taken.
    // - A name for the place it is defined at, or near it, as where BASIC's syntax rules start.
    // - Another name for a location or a label, or for a byte near one.
    private static string[] IndexedLocations(string[] known, params IEnumerable<AssemblyResult> results)
    {
        HashSet<string> found = [with(StringComparer.Ordinal), .. known];
        HashSet<string> labels = [with(StringComparer.Ordinal)];
        List<(string Name, string Other)> aliases = [];
        Dictionary<string, string[]> texts = [with(StringComparer.Ordinal)];
        foreach (AssemblyResult result in results)
        {
            HashSet<string> addressed = [.. SourceMapModule.AddressedOperands(result)
                .SelectMany(operand => FirstName().Matches(operand.Operand))
                .Select(match => match.Groups[1].Value)];

            foreach (AssemblySymbol symbol in result.SymbolDefinitions)
            {
                string name = symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];
                if (!symbol.IsConstant) { labels.Add(name); }
                if (!symbol.IsConstant
                    || symbol.Location is not { } location
                    || !SdkFiles.Exists(location.Path))
                {
                    continue;
                }

                if (!texts.TryGetValue(location.Path, out string[]? lines))
                {
                    texts[location.Path] = lines = SdkFiles.ReadAllLines(location.Path);
                }

                string line = lines[location.Line];
                if (PlaceDefinition().IsMatch(line)
                    || WideDefinition().IsMatch(line)
                    || (addressed.Contains(name) && HexDefinition().IsMatch(line)))
                {
                    found.Add(name);
                }
                else if (AliasDefinition().Match(line) is { Success: true } alias)
                {
                    aliases.Add((name, alias.Groups[1].Value));
                }
            }
        }

        // One can be another's, which may come later.
        for (int count = -1; count != found.Count;)
        {
            count = found.Count;
            foreach ((string name, string other) in aliases)
            {
                if (found.Contains(other) || labels.Contains(other)) { found.Add(name); }
            }
        }

        return [.. found];
    }

    [GeneratedRegex(@"^[\s(\[<]*(?:::)?(?:\w+::)*([A-Za-z_]\w*)")]
    private static partial Regex FirstName();

    [GeneratedRegex(@"^\s*\w+\s*:?=\s*\$[0-9A-Fa-f]{4}\s*(?:;|$)")]
    private static partial Regex WideDefinition();

    [GeneratedRegex(@"^\s*\w+\s*:?=\s*\*\s*(?:[+-]\s*(?:\d+|\$[0-9A-Fa-f]+)\s*)?(;|$)")]
    private static partial Regex PlaceDefinition();

    [GeneratedRegex(@"^\s*\w+\s*:?=\s*([A-Za-z_]\w*)\s*(?:[+-]\s*(?:\d+|\$[0-9A-Fa-f]+)\s*)?(?:;|$)")]
    private static partial Regex AliasDefinition();

    [GeneratedRegex(@"^\s*\w+\s*:?=\s*\$[0-9A-Fa-f]{2,4}\b")]
    private static partial Regex HexDefinition();
}
