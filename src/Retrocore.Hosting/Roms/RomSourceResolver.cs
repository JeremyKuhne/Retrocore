// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Retrocore.Assembler;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Reads the sources of an SDK folder's ROM. The folder need only have the files it changes: one at the same path as a
///  file of Retrocore's SDK takes its place, and Retrocore's SDK has the rest.
/// </summary>
/// <param name="folder">The SDK folder's full path.</param>
internal sealed class RomSourceResolver(string folder) : IAssemblySourceResolver, IAssemblyBinaryResolver
{
    private readonly OverlayBaseResolver _files = new(OverlayBaseResolver.SdkFallback);

    /// <summary>
    ///  Opens a source that a ROM's target names.
    /// </summary>
    /// <param name="path">Its path from the folder, or in angle brackets from Retrocore's SDK.</param>
    /// <returns>The source.</returns>
    /// <exception cref="InvalidDataException">It is in neither.</exception>
    internal AssemblySource Open(string path)
    {
        string full = PathOf(folder, path);
        return TryResolve("", full, out AssemblySource? source) ? source : throw new InvalidDataException($"{path} does not exist.");
    }

    /// <summary>
    ///  Gets the file that a ROM's target names.
    /// </summary>
    /// <param name="folder">The SDK folder's full path.</param>
    /// <param name="path">Its path from the folder, or in angle brackets from Retrocore's SDK.</param>
    /// <returns>The full path of the folder's file, or of Retrocore's when the folder has none.</returns>
    internal static string PathOf(string folder, string path)
    {
        bool isSdk = path.StartsWith('<') && path.EndsWith('>');
        return Chosen(folder, isSdk ? Path.GetFullPath(path[1..^1], SdkModules.SdkDirectory) : Path.GetFullPath(path, folder));
    }

    /// <summary>
    ///  Gets which of an SDK folder's file and Retrocore's, at the same path in each, is used.
    /// </summary>
    /// <param name="folder">The SDK folder's full path.</param>
    /// <param name="path">The full path of either.</param>
    /// <returns>The folder's when it is there, otherwise Retrocore's. A path in neither stays as it is.</returns>
    internal static string Chosen(string folder, string path)
    {
        if ((Below(folder, path) ?? Below(SdkModules.SdkDirectory, path)) is not { } name) { return path; }
        string own = Path.GetFullPath(name, folder);
        return File.Exists(own) ? own : Path.GetFullPath(name, SdkModules.SdkDirectory);
    }

    /// <inheritdoc/>
    public bool TryResolve(string fromPath, string request, [NotNullWhen(returnValue: true)] out AssemblySource? source)
    {
        foreach (string path in Candidates(fromPath, request))
        {
            if (_files.TryResolve(fromPath, path, out source)) { return true; }
        }

        source = null;
        return false;
    }

    /// <inheritdoc/>
    public bool TryResolveBinary(string fromPath, string request, [NotNullWhen(returnValue: true)] out byte[]? data)
    {
        foreach (string path in Candidates(fromPath, request))
        {
            if (_files.TryResolveBinary(fromPath, path, out data)) { return true; }
        }

        data = null;
        return false;
    }

    // The folder's file, then the SDK's at the same path, then the request as it is.
    private IEnumerable<string> Candidates(string fromPath, string request)
    {
        string full = Path.GetFullPath(AssemblySourcePaths.Resolve(fromPath, request));
        if ((Below(folder, full) ?? Below(SdkModules.SdkDirectory, full)) is { } name)
        {
            yield return Path.GetFullPath(name, folder);
            yield return Path.GetFullPath(name, SdkModules.SdkDirectory);
        }

        yield return request;
    }

    private static string? Below(string root, string path)
    {
        string name = Path.GetRelativePath(root, path);
        return Path.IsPathFullyQualified(name) || name == ".." || name.StartsWith($"..{Path.DirectorySeparatorChar}", StringComparison.Ordinal)
            ? null
            : name;
    }
}
