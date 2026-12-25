// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Documentation;

/// <summary>
///  Names that might resolve in a set of modules, without deciding which definition wins.
/// </summary>
internal sealed class DocumentationNames
{
    private readonly HashSet<string> _definitions = [with(StringComparer.Ordinal)];
    private readonly HashSet<string> _files = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Collects the names from the given modules.
    /// </summary>
    /// <param name="sets">The documentation sets to index.</param>
    internal DocumentationNames(IEnumerable<DocumentationSet> sets)
    {
        foreach (DocumentationSet set in sets)
        {
            foreach (DocumentationTopic topic in set.Topics)
            {
                if (topic.Kind == DocumentationKind.File) { _files.Add(topic.Name); }
                else if (topic.Kind != DocumentationKind.Topic) { _definitions.Add(topic.Name); }
            }

            _definitions.UnionWith(set.Symbols.Keys);
            _definitions.UnionWith(set.AlsoNames);
        }
    }

    /// <summary>
    ///  Gets whether any of the modules documents a file by this name, ignoring case.
    /// </summary>
    /// <param name="name">The file name to check.</param>
    /// <returns>Whether the name may resolve to a file.</returns>
    internal bool ContainsFile(string name) => _files.Contains(name);

    /// <summary>
    ///  Gets whether any of the modules has this topic, symbol or historical name.
    /// </summary>
    /// <param name="name">The case-sensitive name to check.</param>
    /// <returns>Whether the name may resolve to a definition.</returns>
    internal bool ContainsDefinition(string name) => _definitions.Contains(name);
}
