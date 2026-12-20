// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Generators;

/// <summary>
///  Resolves only declared AdditionalFiles, never arbitrary host files.
/// </summary>
internal sealed class AdditionalAssemblySourceResolver : IAssemblySourceResolver
{
    private static readonly StringComparer s_pathComparer =
        Path.DirectorySeparatorChar == '\\' ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal;

    private readonly Dictionary<string, AdditionalFileInput> _files = [with(s_pathComparer)];
    private readonly Dictionary<string, AssemblySource> _sources = [with(s_pathComparer)];

    /// <summary>
    ///  Indexes compiler-provided documents and caches constructed sources across ROM builds.
    /// </summary>
    /// <param name="files">Declared AdditionalFiles.</param>
    internal AdditionalAssemblySourceResolver(EquatableArray<AdditionalFileInput> files)
    {
        foreach (AdditionalFileInput file in files) { _files[Path.GetFullPath(file.Path)] = file; }
    }

    /// <inheritdoc/>
    public bool TryResolve(string fromPath, string request, [NotNullWhen(returnValue: true)] out AssemblySource? source)
    {
        string fullPath = Path.GetFullPath(AssemblySourcePaths.Resolve(fromPath, request));
        if (_sources.TryGetValue(fullPath, out source))
        {
            return true;
        }

        if (!_files.TryGetValue(fullPath, out AdditionalFileInput file))
        {
            source = null;
            return false;
        }

        string text = file.Text
            ?? throw new IOException($"AdditionalFile source could not be read: {file.Path}");

        source = new(text, file.Path, Dialect(file));
        _sources[fullPath] = source;
        return true;
    }

    /// <summary>
    ///  Reads optional source dialect metadata shared by roots and includes.
    /// </summary>
    /// <param name="file">The AdditionalFile snapshot.</param>
    /// <returns>The resolver's dialect hint, or null.</returns>
    internal static AssemblyDialect? Dialect(AdditionalFileInput file) =>
        file.Dialect is { } text ? ParseDialect(text) : null;

    private static AssemblyDialect ParseDialect(string text) =>
        Enum.TryParse(text, ignoreCase: true, out AssemblyDialect dialect) && Enum.IsDefined(dialect)
            ? dialect : throw new AssemblyError(line: 0, $"Invalid RetrocoreDialect metadata '{text}'.");
}
