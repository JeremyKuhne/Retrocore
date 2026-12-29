// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Hosting;

/// <summary>
///  The words that FORTH has in a Jupiter Ace's RAM, as debug information: names for what runs and for expressions.
/// </summary>
/// <remarks>
///  <para>
///   They are read from the dictionary each time, as a program makes, changes and forgets words. A word's name stands
///   for where its list starts, or for its parameter field if it has none, which is what a variable holds.
///  </para>
/// </remarks>
/// <param name="dictionary">The dictionary.</param>
/// <param name="end">The address after the machine's RAM.</param>
internal sealed class JupiterAceWordsModule(JupiterAceDictionary dictionary, int end) : IDebugModule
{
    private const int RamStart = 0x3C00;

    /// <inheritdoc/>
    public Enum? Area => null;

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value)> Labels =>
        dictionary.Words().Select(word => (word.Name, (long)Place(word)));

    /// <inheritdoc/>
    public DocumentationSet Documentation { get; } = DocumentationSet.Create([], new Dictionary<string, long>());

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address) => null;

    /// <inheritdoc/>
    public bool Covers(uint address) => address >= RamStart && address < end;

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line) => [];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The newest word of the name, in whichever vocabulary. FORTH doesn't tell capitals from small letters.
    ///  </para>
    /// </remarks>
    public bool TryResolve(string name, out long value)
    {
        value = 0;
        bool found = false;
        foreach (JupiterAceWord word in dictionary.Words())
        {
            if (!string.Equals(word.Name, name, StringComparison.OrdinalIgnoreCase)) { continue; }
            value = Place(word);
            found = true;
        }

        return found;
    }

    /// <inheritdoc/>
    public bool Spells(string name) =>
        dictionary.Words().Any(word => string.Equals(word.Name, name, StringComparison.Ordinal));

    /// <inheritdoc/>
    public bool NamesComeFirst => true;

    /// <inheritdoc/>
    public string? Label(uint address) => dictionary.WordAt(address)?.Name;

    /// <inheritdoc/>
    public bool LabelApplies(IDebugMemory memory, uint address) => dictionary.WordAt(address) is not null;

    private ushort Place(in JupiterAceWord word) => dictionary.ListStart(word) ?? word.Parameters;
}
