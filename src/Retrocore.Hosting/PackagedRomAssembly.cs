// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Diagnostics.CodeAnalysis;

namespace Retrocore.Hosting;

/// <summary>
///  Keeps one verified packaged native assembly for compatible launches on the same connection.
/// </summary>
/// <param name="directory">The packaged ROM source directory.</param>
/// <param name="resolver">The ROM's usual source resolver.</param>
internal sealed class PackagedRomAssembly(string directory, IAssemblySourceResolver resolver) : IAssemblySourceResolver, IAssemblyBinaryResolver
{
    private readonly List<AssemblySource> _inputs = [];
    private bool _canReuse;
    private AssemblyResult? _built;

    /// <summary>
    ///  Assembles the ROM, recording the text read by a build without alternate dialects or include fallbacks.
    /// </summary>
    /// <param name="root">The ROM's assembly root.</param>
    /// <param name="assemble">Assembles the source using the supplied resolver.</param>
    /// <returns>The successful assembly.</returns>
    internal AssemblyResult Assemble(AssemblySource root, Func<IAssemblySourceResolver, AssemblyResult> assemble)
    {
        _built = null;
        _inputs.Clear();
        _canReuse = AssemblySourcePaths.IsWithin(directory, root.Path);
        _inputs.Add(root);
        AssemblyResult result = assemble(this);
        if (result.Success && _canReuse) { _built = result; }
        return result;
    }

    /// <summary>
    ///  Gets the assembly only while the same text still describes it.
    /// </summary>
    /// <param name="path">The requested source path.</param>
    /// <returns>The matching assembly, or null to assemble again.</returns>
    internal AssemblyResult? Find(string path)
    {
        if (_built is not { } result) { return null; }
        if (!string.Equals(_inputs[0].Path, Path.GetFullPath(path), StringComparison.Ordinal)) { return null; }

        try
        {
            // Every include resolved directly. The same text at those same paths gives the same resolution.
            foreach (AssemblySource input in _inputs)
            {
                if (!string.Equals(input.Text, SdkFiles.ReadAllText(input.Path), StringComparison.Ordinal))
                {
                    _built = null;
                    return null;
                }
            }

            return result;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            // The normal assembly reports read errors with their include locations.
            _built = null;
            return null;
        }
    }

    /// <inheritdoc/>
    public bool TryResolve(string fromPath, string request, [NotNullWhen(returnValue: true)] out AssemblySource? source)
    {
        if (!resolver.TryResolve(fromPath, request, out source))
        {
            _canReuse = false;
            return false;
        }

        if (_canReuse)
        {
            // A fallback does not qualify: a higher-priority file could appear before source-map setup.
            string direct = AssemblySourcePaths.Resolve(fromPath, request);
            bool inside = AssemblySourcePaths.IsWithin(directory, source.Path);
            _canReuse = inside && string.Equals(direct, source.Path, StringComparison.Ordinal);
            _inputs.Add(source);
        }

        return true;
    }

    /// <inheritdoc/>
    public bool TryResolveBinary(string fromPath, string request, [NotNullWhen(returnValue: true)] out byte[]? data)
    {
        _canReuse = false;
        if (resolver is IAssemblyBinaryResolver binary) { return binary.TryResolveBinary(fromPath, request, out data); }
        data = null;
        return false;
    }

    /// <summary>
    ///  Excludes builds that selected a non-native dialect, which can read the build timestamp.
    /// </summary>
    /// <param name="dialect">The source's effective dialect.</param>
    internal void SourceDialectSelected(AssemblyDialect dialect) => _canReuse &= dialect == AssemblyDialect.Native;
}
