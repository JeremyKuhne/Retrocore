// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections;
using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  Instruction sets by name, each built when it is first asked for, since a program rarely uses more than one or two.
/// </summary>
internal sealed class LazyInstructionSets : IReadOnlyDictionary<string, InstructionSet>
{
    private readonly Dictionary<string, Lazy<InstructionSet>> _sets = [with(StringComparer.OrdinalIgnoreCase)];

    /// <inheritdoc/>
    public int Count => _sets.Count;

    /// <inheritdoc/>
    public IEnumerable<string> Keys => _sets.Keys;

    /// <inheritdoc/>
    public IEnumerable<InstructionSet> Values => _sets.Values.Select(static set => set.Value);

    /// <inheritdoc/>
    public InstructionSet this[string key] => _sets[key].Value;

    /// <summary>
    ///  Adds sets of one description.
    /// </summary>
    /// <param name="description">Gets the description.</param>
    /// <param name="names">The names of its sets.</param>
    internal void Add(Func<IsaDescription> description, params ReadOnlySpan<string> names)
    {
        foreach (string name in names) { Add(name, () => description().InstructionSets[name]); }
    }

    /// <summary>
    ///  Adds a set.
    /// </summary>
    /// <param name="name">The set's name.</param>
    /// <param name="set">Gets the set; called once.</param>
    internal void Add(string name, Func<InstructionSet> set) => _sets.Add(name, new(set));

    /// <inheritdoc/>
    public bool ContainsKey(string key) => _sets.ContainsKey(key);

    /// <inheritdoc/>
    public bool TryGetValue(string key, [MaybeNullWhen(returnValue: false)] out InstructionSet value)
    {
        bool found = _sets.TryGetValue(key, out Lazy<InstructionSet>? set);
        value = set?.Value;
        return found;
    }

    /// <inheritdoc/>
    public IEnumerator<KeyValuePair<string, InstructionSet>> GetEnumerator() =>
        _sets.Select(static pair => KeyValuePair.Create(pair.Key, pair.Value.Value)).GetEnumerator();

    IEnumerator IEnumerable.GetEnumerator() => GetEnumerator();
}
