// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal.Source;

/// <summary>
///  A scope: the program's, a routine's, or a record's fields.
/// </summary>
public sealed class PascalScope
{
    private readonly List<PascalDeclaration> _declarations = [];
    private readonly Dictionary<string, PascalDeclaration> _firstByKey = [with(StringComparer.Ordinal)];
    private PascalDeclaration? _owner;
    private string? _path;
    private string? _pathKey;

    /// <summary>
    ///  Creates a scope.
    /// </summary>
    /// <param name="parent">The scope it is in, or null for the outermost.</param>
    /// <param name="owner">The routine or record type it belongs to, or null.</param>
    /// <param name="isRecord">Whether it holds a record's fields.</param>
    internal PascalScope(PascalScope? parent, PascalDeclaration? owner, bool isRecord)
    {
        Parent = parent;
        _owner = owner;
        IsRecord = isRecord;
        Declarations = _declarations.AsReadOnly();
    }

    /// <summary>
    ///  Gets the scope it is in, or null for the outermost.
    /// </summary>
    public PascalScope? Parent { get; }

    /// <summary>
    ///  Gets the routine or record type it belongs to, or null for the outermost.
    /// </summary>
    public PascalDeclaration? Owner
    {
        get => _owner;
        internal set
        {
            _owner = value;
            _path = null;
            _pathKey = null;
        }
    }

    /// <summary>
    ///  Gets whether it holds a record's fields, which names in code reach only after a <c>.</c> or in a <c>WITH</c>.
    /// </summary>
    public bool IsRecord { get; }

    /// <summary>
    ///  Gets what it declares, in order.
    /// </summary>
    public IReadOnlyList<PascalDeclaration> Declarations { get; }

    /// <summary>
    ///  Gets its path, as links qualify names: the routines and named records it is nested in, outermost first, not the
    ///  program. A record type written in a variable's declaration has no name, and the path stops there.
    /// </summary>
    public string Path => Volatile.Read(ref _path) ?? CachePath(keys: false);

    /// <summary>
    ///  Gets its path with each segment reduced to its 8-letter Compiler key.
    /// </summary>
    internal string PathKey => Volatile.Read(ref _pathKey) ?? CachePath(keys: true);

    /// <summary>
    ///  Records a declaration in this scope and indexes its first occurrence by Compiler key.
    /// </summary>
    /// <param name="declaration">The declaration to add.</param>
    internal void AddDeclaration(PascalDeclaration declaration)
    {
        _declarations.Add(declaration);
        if (!IsRecord)
        {
            _firstByKey.TryAdd(declaration.Key, declaration);
        }
    }

    /// <summary>
    ///  Pre-populates the scope's immutable path strings after analysis.
    /// </summary>
    internal void WarmPaths()
    {
        _ = Path;
        _ = PathKey;
    }

    /// <summary>
    ///  Finds what a name means here: its declaration in this scope or the nearest enclosing one, records left out.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The declaration, or null.</returns>
    public PascalDeclaration? Find(string name)
    {
        _ = name.Length;
        Span<char> buffer = stackalloc char[PascalNames.Significant];
        if (PascalNames.TryWriteKey(name, buffer, out int length, out _))
        {
            ReadOnlySpan<char> key = buffer[..length];
            for (PascalScope? scope = this; scope is not null; scope = scope.Parent)
            {
                if (scope.IsRecord) { continue; }
                if (scope.FindDirect(key) is { } found) { return found; }
            }

            return null;
        }

        string fallbackKey = PascalNames.Key(name);
        for (PascalScope? scope = this; scope is not null; scope = scope.Parent)
        {
            if (scope.IsRecord) { continue; }
            if (scope.FindDirect(fallbackKey.AsSpan()) is { } found) { return found; }
        }

        return null;
    }

    private PascalDeclaration? FindDirect(ReadOnlySpan<char> key)
    {
        if (_firstByKey.Count == 0) { return null; }
        Dictionary<string, PascalDeclaration>.AlternateLookup<ReadOnlySpan<char>> lookup =
            _firstByKey.GetAlternateLookup<ReadOnlySpan<char>>();

        return lookup.TryGetValue(key, out PascalDeclaration? found) ? found : null;
    }

    private string CachePath(bool keys)
    {
        string computed = ComputePath(keys);
        if (keys)
        {
            Volatile.Write(ref _pathKey, computed);
        }
        else
        {
            Volatile.Write(ref _path, computed);
        }

        return computed;
    }

    private string ComputePath(bool keys)
    {
        List<string> names = [];
        for (PascalScope? scope = this; scope?.Owner is { } owner; scope = scope.Parent)
        {
            if (owner.Kind is PascalDeclarationKind.Program or PascalDeclarationKind.Unit) { break; }
            names.Add(keys ? owner.Key : owner.Name);
        }

        if (names.Count == 0) { return ""; }
        names.Reverse();
        return string.Join('.', names);
    }
}
