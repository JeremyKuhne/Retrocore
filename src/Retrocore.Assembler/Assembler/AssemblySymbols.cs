// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

/// <summary>
///  Content-keyed symbol slices, allowing allocation-free lookups on .NET and .NET Standard.
/// </summary>
/// <remarks>
///  <para>
///   Stored keys borrow immutable model strings, while lookup keys may be slices of other expression strings.
///   Equality and hashing therefore use character contents, not memory-owner identity or slice offsets.
///   This supplies the same allocation-free lookup behavior on both supported build targets.
///  </para>
///  <para>
///   Each name also has a dense ID, so recorded expressions read values by index instead of hashing names.
///  </para>
/// </remarks>
internal sealed class AssemblySymbols : IEqualityComparer<ReadOnlyMemory<char>>
{
    private const uint FnvOffsetBasis = 2166136261;
    private const uint FnvPrime = 16777619;

    /// <summary>
    ///  The ID of a name that was never declared, which never resolves.
    /// </summary>
    internal const int Undeclared = -1;

    /// <summary>
    ///  The ID a .set variable resolves to before its first assignment in source order.
    /// </summary>
    internal const int UnassignedVariable = -2;

    /// <summary>
    ///  The ID of a historical name that two definitions give, which never resolves.
    /// </summary>
    internal const int AmbiguousAlias = -3;

    // Version names contain a character no identifier can, so source text never names a version directly.
    private const char VersionSeparator = '#';

    private readonly Dictionary<ReadOnlyMemory<char>, int> _ids;
    private readonly List<string> _names;

    // Symbols in the order they first resolved, which orders the result snapshot.
    private readonly List<int> _resolved;
    private long[] _values;
    private bool[] _known;
    private Dictionary<int, ExpressionAddressKind>? _addresses;
    private HashSet<int>? _zeroPageImports;
    private HashSet<int>? _layoutConstants;

    // Created only for sources that use .set: each variable's current version and each version's variable.
    private Dictionary<int, int>? _bindings;
    private Dictionary<int, int>? _versions;
    private List<int>? _variables;
    private Dictionary<int, int>? _versionCounts;

    // Created only for sources with Also: sections: each historical name's definition, or AmbiguousAlias.
    private Dictionary<ReadOnlyMemory<char>, int>? _aliases;
    private Dictionary<string, List<string>>? _ambiguous;

    /// <summary>
    ///  Gets the expression programs recorded against these symbols' IDs.
    /// </summary>
    internal ExpressionPrograms Programs { get; } = new();

    /// <summary>
    ///  Gets whether any .set variable was declared.
    /// </summary>
    internal bool HasVariables => _versions is not null;

    /// <summary>
    ///  Gets or sets the widest bank-local PC width used in this compilation, or null for a flat build.
    /// </summary>
    internal int? BankPcWidth { get; set; }

    /// <summary>
    ///  Gets or sets whether the current operand uses ca65's independent address sizes.
    /// </summary>
    internal bool Ca65OperandSizes { get; set; }

    /// <summary>
    ///  Gets or sets whether to track layout-independent equates for mixed-dialect operand sizing.
    /// </summary>
    internal bool TrackLayoutConstants { get; set; }

    /// <summary>
    ///  Tests whether an equate is independent of every layout counter and placed label.
    /// </summary>
    /// <param name="id">The symbol's ID.</param>
    /// <returns>Whether its value is fixed independently of layout.</returns>
    internal bool IsLayoutConstant(int id) => _layoutConstants?.Contains(id) == true;

    /// <summary>
    ///  Records whether the current value of an equate is independent of layout.
    /// </summary>
    /// <param name="id">The symbol's ID.</param>
    /// <param name="fixedValue">Whether the value is fixed.</param>
    /// <returns>Whether the classification changed.</returns>
    internal bool RecordLayoutConstant(int id, bool fixedValue) =>
        fixedValue ? (_layoutConstants ??= []).Add(id) : _layoutConstants?.Remove(id) == true;

    /// <summary>
    ///  Gets or sets the provenance of the current statement's location counter.
    /// </summary>
    internal ExpressionAddressKind LocationKind { get; set; }

    /// <summary>
    ///  Creates an ordinal content-keyed symbol table.
    /// </summary>
    /// <param name="capacity">The known number of declarations, when available.</param>
    internal AssemblySymbols(int capacity = 0)
    {
        _ids = new(capacity, this);
        _names = [with(capacity)];
        _resolved = [with(capacity)];
        _values = new long[capacity];
        _known = new bool[capacity];
    }

    /// <summary>
    ///  Assigns a name its dense ID, or returns the ID it already has.
    /// </summary>
    /// <param name="name">The owned model identifier.</param>
    /// <returns>The name's ID.</returns>
    internal int Declare(string name)
    {
        ReadOnlyMemory<char> key = name.AsMemory();
        if (_ids.TryGetValue(key, out int id)) { return id; }
        id = _names.Count;
        _names.Add(name);
        _ids.Add(key, id);
        if (id == _values.Length)
        {
            Array.Resize(ref _values, Math.Max(id * 2, 4));
            Array.Resize(ref _known, _values.Length);
        }

        return id;
    }

    /// <summary>
    ///  Finds a name's ID without allocating a temporary identifier string.
    /// </summary>
    /// <param name="name">The identifier slice.</param>
    /// <returns>The ID, or <see cref="Undeclared"/>.</returns>
    /// <remarks>A .set variable resolves to the version bound at this point of a source-order walk.</remarks>
    internal int GetId(ReadOnlyMemory<char> name)
    {
        return !_ids.TryGetValue(name, out int id) ? Alias(name)
            : _bindings is not null && _bindings.TryGetValue(id, out int version) ? version : id;
    }

    /// <summary>
    ///  Gives a definition a historical name, from its <c>Also:</c> section, that resolves to it wherever no
    ///  symbol has that name.
    /// </summary>
    /// <param name="name">The historical name.</param>
    /// <param name="id">The definition's ID.</param>
    internal void AddAlias(string name, int id)
    {
        _aliases ??= [with(this)];
        ReadOnlyMemory<char> key = name.AsMemory();
        if (!_aliases.TryGetValue(key, out int existing))
        {
            _aliases.Add(key, id);
            return;
        }

        if (existing == id) { return; }
        _ambiguous ??= [with(StringComparer.Ordinal)];
        if (!_ambiguous.TryGetValue(name, out List<string>? targets))
        {
            targets = [_names[existing]];
            _ambiguous.Add(name, targets);
            _aliases[key] = AmbiguousAlias;
        }

        if (!targets.Contains(_names[id])) { targets.Add(_names[id]); }
    }

    /// <summary>
    ///  Gets the definitions that share a historical name.
    /// </summary>
    /// <param name="name">The historical name.</param>
    /// <returns>The definitions' names, in the order they were given it.</returns>
    internal IReadOnlyList<string> AliasTargets(ReadOnlyMemory<char> name) =>
        _ambiguous is not null && _ambiguous.TryGetValue(name.ToString(), out List<string>? targets) ? targets : [];

    private int Alias(ReadOnlyMemory<char> name) =>
        _aliases is not null && _aliases.TryGetValue(name, out int id) ? id : Undeclared;

    /// <summary>
    ///  Declares the next immutable version of a .set variable.
    /// </summary>
    /// <param name="name">The variable's source name.</param>
    /// <returns>The private version name, which the assignment defines.</returns>
    internal string DeclareVersion(string name)
    {
        int variable = Declare(name);
        _bindings ??= [];
        _versions ??= [];
        _variables ??= [];
        if (!_bindings.ContainsKey(variable))
        {
            _bindings.Add(variable, UnassignedVariable);
            _variables.Add(variable);
        }

        _versionCounts ??= [];
        _versionCounts.TryGetValue(variable, out int count);
        _versionCounts[variable] = ++count;

        string version = $"{name}{VersionSeparator}{count}";
        _versions.Add(Declare(version), variable);
        return version;
    }

    /// <summary>
    ///  Makes later lookups of a variable read the given version, as its assignment is walked.
    /// </summary>
    /// <param name="version">The assigned version's ID.</param>
    internal void Bind(int version)
    {
        if (_versions is not null && _bindings is not null && _versions.TryGetValue(version, out int variable))
        {
            _bindings[variable] = version;
        }
    }

    /// <summary>
    ///  Unbinds every variable at the start of a source-order walk.
    /// </summary>
    internal void ResetBindings()
    {
        if (_variables is null || _bindings is null) { return; }
        foreach (int variable in _variables) { _bindings[variable] = UnassignedVariable; }
    }

    /// <summary>
    ///  Updates a symbol and reports whether layout state changed.
    /// </summary>
    /// <param name="name">The owned model identifier, declared on first use.</param>
    /// <param name="value">The resolved value.</param>
    /// <returns>Whether this symbol was added or changed.</returns>
    internal bool SetValue(string name, long value)
    {
        int id = Declare(name);
        return SetValue(id, value);
    }

    /// <summary>
    ///  Records a placed label with the current statement's CPU geometry.
    /// </summary>
    /// <param name="name">The label's name.</param>
    /// <param name="address">The label's address.</param>
    /// <returns>Whether the value or its provenance changed.</returns>
    internal bool SetLocation(string name, long address) => SetValue(Declare(name), address, LocationKind);

    /// <summary>
    ///  Records a linear configuration address, not a location reached by advancing a PC.
    /// </summary>
    /// <param name="id">The declared symbol's ID.</param>
    /// <param name="value">The address.</param>
    /// <returns>Whether the value or its provenance changed.</returns>
    internal bool SetBusAddress(int id, long value) =>
        SetValue(id, value, BankPcWidth.HasValue ? ExpressionAddressKind.Qualified : default);

    /// <summary>
    ///  Records a linker-supplied address: it is linear, but ca65 can emit a word relocation for it.
    /// </summary>
    /// <param name="id">The declared symbol's ID.</param>
    /// <param name="value">The address.</param>
    /// <returns>Whether the value or its provenance changed.</returns>
    internal bool SetLinkerAddress(int id, long value) =>
        SetValue(id, value, BankPcWidth.HasValue ? new(-1, LinkerAddressSize(id)) : default);

    /// <summary>
    ///  Records a zero-page declaration for a symbol provided by the ca65 linker.
    /// </summary>
    /// <param name="name">The global import name.</param>
    internal void DeclareZeroPageImport(string name)
    {
        int id = Declare(name);
        (_zeroPageImports ??= []).Add(id);
        if (BankPcWidth.HasValue) { RecordAddressKind(id, new(-1, Ca65Size: 1)); }
    }

    /// <summary>
    ///  Gets the declared size of a linker import, defaulting to a near address.
    /// </summary>
    /// <param name="id">The imported symbol's ID.</param>
    /// <returns>One byte for a zero-page import, otherwise two.</returns>
    internal byte LinkerAddressSize(int id) => _zeroPageImports?.Contains(id) == true ? (byte)1 : (byte)2;

    /// <summary>
    ///  Records both the value and its provenance; either can change during relaxation.
    /// </summary>
    /// <param name="id">The declared symbol's ID.</param>
    /// <param name="value">The resolved value.</param>
    /// <param name="kind">The resolved value's provenance.</param>
    /// <returns>Whether the value or its provenance changed.</returns>
    internal bool SetValue(int id, long value, ExpressionAddressKind kind)
    {
        bool changed = SetValue(id, value);
        return RecordAddressKind(id, kind) || changed;
    }

    /// <summary>
    ///  Records a declared address size even when a label's placement is still provisional.
    /// </summary>
    /// <param name="id">The declared symbol's ID.</param>
    /// <param name="kind">The address provenance and size.</param>
    /// <returns>Whether the recorded kind changed.</returns>
    internal bool RecordAddressKind(int id, ExpressionAddressKind kind)
    {
        if (kind == ExpressionAddressKind.Scalar) { return _addresses?.Remove(id) == true; }
        if (AddressKind(id) == kind) { return false; }
        (_addresses ??= [])[id] = kind;
        return true;
    }

    /// <summary>
    ///  Gets the kind of a resolved symbol or alias, or scalar when it has none.
    /// </summary>
    /// <param name="id">The symbol's ID.</param>
    /// <returns>The symbol's address provenance.</returns>
    internal ExpressionAddressKind AddressKind(int id) =>
        _addresses is { } addresses && addresses.TryGetValue(id, out ExpressionAddressKind kind) ? kind : default;

    /// <summary>
    ///  Updates an already declared compiler symbol without hashing its name again.
    /// </summary>
    /// <param name="id">The declared symbol ID.</param>
    /// <param name="value">The current value.</param>
    /// <returns>Whether the value became known or changed.</returns>
    internal bool SetValue(int id, long value)
    {
        if (_known[id])
        {
            if (_values[id] == value) { return false; }
        }
        else
        {
            _known[id] = true;
            _resolved.Add(id);
        }

        _values[id] = value;
        return true;
    }

    /// <summary>
    ///  Reads a symbol by ID.
    /// </summary>
    /// <param name="id">The ID; <see cref="Undeclared"/> never resolves.</param>
    /// <param name="value">The resolved value, or zero.</param>
    /// <returns>Whether the symbol has been resolved.</returns>
    internal bool TryGetValue(int id, out long value)
    {
        if ((uint)id < (uint)_names.Count && _known[id])
        {
            value = _values[id];
            return true;
        }

        value = 0;
        return false;
    }

    /// <summary>
    ///  Resolves a source slice without allocating a temporary identifier string.
    /// </summary>
    /// <param name="name">The identifier slice.</param>
    /// <param name="value">The resolved value.</param>
    /// <returns>Whether the symbol has been resolved.</returns>
    internal bool TryGetValue(ReadOnlyMemory<char> name, out long value) => TryGetValue(GetId(name), out value);

    /// <summary>
    ///  Invalidates a preprocessing value without losing its symbol identity.
    /// </summary>
    /// <param name="name">The source-order name whose latest value is unknown.</param>
    internal void Unset(string name)
    {
        int id = Declare(name);
        if (_known[id]) { _resolved.Remove(id); }
        _known[id] = false;
    }

    /// <summary>
    ///  Lists the historical names that reach one resolved definition each.
    /// </summary>
    /// <returns>
    ///  Each name, the definition's name (a <c>.set</c> variable's own, for the version an old name holds), the
    ///  name of the symbol it reaches (the version's, for a variable) and the value the name has.
    /// </returns>
    internal IEnumerable<(string Name, string Target, string Version, long Value)> HistoricalSnapshot()
    {
        if (_aliases is null) { yield break; }
        foreach (KeyValuePair<ReadOnlyMemory<char>, int> alias in _aliases)
        {
            int id = alias.Value;
            if (id < 0 || id >= _known.Length || !_known[id]) { continue; }
            int target = _versions is not null && _versions.TryGetValue(id, out int variable) ? variable : id;
            yield return (alias.Key.ToString(), _names[target], _names[id], _values[id]);
        }
    }

    /// <summary>
    ///  Creates the owned, ordinal-keyed public result dictionary once layout is complete.
    /// </summary>
    /// <returns>The resolved symbols, in the order they first resolved.</returns>
    internal Dictionary<string, long> Snapshot()
    {
        Dictionary<string, long> result = new(_resolved.Count, StringComparer.Ordinal);
        foreach (int id in _resolved)
        {
            if (_versions is not null && _bindings is not null && _versions.TryGetValue(id, out int variable))
            {
                // Only the final version is public, under the variable's own name.
                if (_bindings[variable] == id) { result.Add(_names[variable], _values[id]); }
                continue;
            }

            result.Add(_names[id], _values[id]);
        }

        return result;
    }

    /// <inheritdoc/>
    bool IEqualityComparer<ReadOnlyMemory<char>>.Equals(ReadOnlyMemory<char> x, ReadOnlyMemory<char> y) =>
        x.Span.SequenceEqual(y.Span);

    /// <inheritdoc/>
    int IEqualityComparer<ReadOnlyMemory<char>>.GetHashCode(ReadOnlyMemory<char> obj)
    {
        unchecked
        {
            // FNV-1a over UTF-16 code units matches the ordinal, case-sensitive equality above.
            uint hash = FnvOffsetBasis;
            foreach (char character in obj.Span) { hash = (hash ^ character) * FnvPrime; }
            return (int)hash;
        }
    }
}
