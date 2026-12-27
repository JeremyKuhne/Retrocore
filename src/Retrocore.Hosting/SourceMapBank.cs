// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  One bank of an assembly whose banks run at the same addresses, each with its names in a scope of its own.
/// </summary>
/// <param name="First">The offset of the bank's first byte in the assembled image.</param>
/// <param name="Size">The bank's size in bytes.</param>
/// <param name="Scope">The bank's scope, or null for the bank whose names are in none.</param>
/// <param name="OtherScopes">The other banks' scopes, whose names the bank has not.</param>
internal sealed record SourceMapBank(int First, int Size, string? Scope, IReadOnlyList<string> OtherScopes)
{
    /// <summary>
    ///  Gets whether the bank holds what a statement emitted.
    /// </summary>
    /// <param name="entry">The statement.</param>
    /// <returns>Whether it does.</returns>
    internal bool Holds(AssemblySourceMapEntry entry) => entry.Offset >= First && entry.Offset < First + Size;

    /// <summary>
    ///  Gets the name the bank's own code gives a symbol.
    /// </summary>
    /// <param name="name">The symbol's full name.</param>
    /// <returns>The name without the bank's scope, or null for a name of another bank's.</returns>
    internal string? NameOf(string name)
    {
        if (OtherScopes.Any(other => InScope(name, other))) { return null; }
        return Scope is not null && InScope(name, Scope) ? name[(Scope.Length + 2)..] : name;
    }

    /// <summary>
    ///  Gets the symbols the bank's code has, by the names it gives them.
    /// </summary>
    /// <param name="result">The assembly of all the banks.</param>
    /// <returns>The values by name.</returns>
    /// <remarks>
    ///  <para>
    ///   The labels in no scope are the first bank's, so another bank has only the constants of those, and its own of
    ///   a name that both have.
    ///  </para>
    /// </remarks>
    internal Dictionary<string, long> SymbolsOf(AssemblyResult result)
    {
        Dictionary<string, long> symbols = [with(StringComparer.Ordinal)];
        Dictionary<string, bool> constants = [with(StringComparer.Ordinal)];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions) { constants[symbol.Name] = symbol.IsConstant; }
        foreach ((string name, long value) in result.Symbols)
        {
            bool own = Scope is not null && InScope(name, Scope);
            bool constant = constants.GetValueOrDefault(name);
            if (NameOf(name) is not { } known || (Scope is not null && !own && !constant)) { continue; }
            if (own) { symbols[known] = value; } else { symbols.TryAdd(known, value); }
        }

        return symbols;
    }

    private static bool InScope(string name, string scope) =>
        name.StartsWith(scope, StringComparison.Ordinal) && name.AsSpan(scope.Length).StartsWith("::");
}
