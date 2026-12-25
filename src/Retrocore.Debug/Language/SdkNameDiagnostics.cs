// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Debug.Language;

/// <summary>
///  The SDK's historical names and deprecated definitions, collected once for editor diagnostics.
/// </summary>
internal sealed class SdkNameDiagnostics
{
    private readonly Dictionary<string, List<(SourceAnalysis Source, string? Replacement)>>
        _historical = [with(StringComparer.Ordinal)];

    /// <summary>
    ///  Collects name diagnostics data from the completed SDK.
    /// </summary>
    /// <param name="sdk">The SDK analyses in index order.</param>
    internal SdkNameDiagnostics(SourceAnalysis[] sdk)
    {
        Deprecated = [.. sdk.SelectMany(source => DeprecatedUses.Definitions(source.Documentation.Topics))];
        foreach (SourceAnalysis source in sdk)
        {
            DocumentationSet set = source.Documentation;
            foreach (string name in set.AlsoNames)
            {
                IReadOnlyList<DocumentationTopic> topics = set.FindAlso(name, thisBuild: false);
                IReadOnlyList<string> symbols = topics.Count == 1 ? set.SymbolsOf(topics[0], name, thisBuild: false) : [];
                string? replacement = symbols.Count == 1 ? symbols[0] : null;
                if (!_historical.TryGetValue(name, out List<(SourceAnalysis, string?)>? sources))
                {
                    _historical[name] = sources = [];
                }

                sources.Add((source, replacement));
            }
        }
    }

    /// <summary>
    ///  Gets the SDK's deprecated definitions in their original search order.
    /// </summary>
    internal IReadOnlyList<(DocumentationTopic Topic, string Name, string Reason)> Deprecated { get; }

    /// <summary>
    ///  Finds the replacement for a historical name, or null if it was given ambiguously.
    /// </summary>
    /// <param name="name">The historical name.</param>
    /// <param name="analysis">The editor's build, which may stand in for an SDK module.</param>
    /// <param name="replacement">The replacement, if unambiguous.</param>
    /// <returns>Whether a non-excluded module gave the name.</returns>
    internal bool TryHistoricalName(string name, SourceAnalysis analysis, out string? replacement)
    {
        replacement = null;
        if (!_historical.TryGetValue(name, out List<(SourceAnalysis, string?)>? sources)) { return false; }

        // Only fold the contributors to this name, not the whole SDK, when an edited module stands in for its copy.
        bool found = false;
        foreach ((SourceAnalysis source, string? candidate) in sources)
        {
            if (analysis.Replaces(source)) { continue; }
            if (found && replacement != candidate)
            {
                replacement = null;
                return true;
            }

            replacement = candidate;
            found = true;
        }

        return found;
    }
}
