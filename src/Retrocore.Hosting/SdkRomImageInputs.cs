// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Diagnostics.CodeAnalysis;

namespace Retrocore.Hosting;

/// <summary>
///  Records the native text that produced a cacheable ROM image.
/// </summary>
/// <param name="root">The original assembly root.</param>
/// <param name="resolver">The machine builder's include resolver.</param>
internal sealed class SdkRomImageInputs(AssemblySource root, IAssemblySourceResolver resolver) : IAssemblySourceResolver, IAssemblyBinaryResolver
{
    private readonly List<AssemblySource> _includes = [];

    // The archive the root is in, or null for a root in a folder.
    private readonly SdkArchive? _archive = SdkFiles.Find(root.Path)?.Archive;

    /// <summary>
    ///  Gets whether all dependencies use native text.
    /// </summary>
    private bool CanReuse { get; set; } = true;

    /// <summary>
    ///  Takes an image when each native dependency resolved directly, so another file cannot shadow its path, or came
    ///  from the root's own archive, where none can appear.
    /// </summary>
    /// <param name="result">The successful assembly result.</param>
    /// <param name="symbols">Whether BASIC needs resolved names.</param>
    /// <returns>The cache entry, or null if it used a fallback outside an archive, or non-native input.</returns>
    internal SdkRomImage? ToImage(AssemblyResult result, bool symbols)
    {
        if (!CanReuse) { return null; }

        return new(
            new AssemblyResult(result, symbols),
            SdkRomImages.Hash(root.Text),
            [.. _includes.Select(input => (input.Path, SdkRomImages.Hash(input.Text)))]);
    }

    /// <summary>
    ///  Excludes a build with a non-native dialect, which may depend on the time of assembly.
    /// </summary>
    /// <param name="dialect">The effective dialect of the current source.</param>
    internal void SelectDialect(AssemblyDialect dialect) => CanReuse &= dialect == AssemblyDialect.Native;

    /// <inheritdoc/>
    public bool TryResolve(string fromPath, string request, [NotNullWhen(returnValue: true)] out AssemblySource? source)
    {
        if (!resolver.TryResolve(fromPath, request, out source))
        {
            CanReuse = false;
            return false;
        }

        // What an archive resolves, by whichever path, it always resolves: its files don't change, and none can appear.
        if (CanReuse && !(_archive is { } archive && SdkFiles.Find(source.Path)?.Archive == archive))
        {
            CanReuse = source.Path == AssemblySourcePaths.Resolve(fromPath, request);
            _includes.Add(source);
        }

        return true;
    }

    /// <inheritdoc/>
    public bool TryResolveBinary(string fromPath, string request, [NotNullWhen(returnValue: true)] out byte[]? data)
    {
        CanReuse = false;
        return ((IAssemblyBinaryResolver)resolver).TryResolveBinary(fromPath, request, out data);
    }
}
