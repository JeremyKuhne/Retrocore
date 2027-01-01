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
/// <param name="isConfined">
///  Whether a file in neither is refused without looking for it, as for sources that someone else published.
/// </param>
internal sealed class RomSourceResolver(string folder, bool isConfined) : IAssemblySourceResolver, IAssemblyBinaryResolver
{
    private readonly OverlayBaseResolver _files = new(OverlayBaseResolver.SdkFallback);
    private readonly SortedDictionary<string, byte[]> _read = [with(StringComparer.Ordinal)];

    /// <summary>
    ///  Gets the files of the folder that were read, and what was in each.
    /// </summary>
    internal IReadOnlyDictionary<string, byte[]> Files => _read;

    /// <summary>
    ///  Gets the first file read that is neither in the folder nor in Retrocore's SDK, or null for none.
    /// </summary>
    internal string? Outside { get; private set; }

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
            if (_files.TryResolve(fromPath, path, out source))
            {
                // Not always the one asked for, as the base of an overlay comes from the SDK when it isn't there.
                Note(source.Path);
                return true;
            }
        }

        source = null;
        return false;
    }

    /// <inheritdoc/>
    public bool TryResolveBinary(string fromPath, string request, [NotNullWhen(returnValue: true)] out byte[]? data)
    {
        foreach (string path in Candidates(fromPath, request))
        {
            if (_files.TryResolveBinary(fromPath, path, out data))
            {
                Note(AssemblySourcePaths.Resolve(fromPath, path));
                return true;
            }
        }

        data = null;
        return false;
    }

    /// <summary>
    ///  Gets whether a file that a published source asks for is in neither its own folder nor Retrocore's SDK, so that the
    ///  editor doesn't read it.
    /// </summary>
    /// <param name="fromPath">The full path of the source that asks for it.</param>
    /// <param name="path">The file's full path.</param>
    /// <returns>Whether it is. A file of another source never is.</returns>
    internal static bool IsRefused(string fromPath, string path) => RomPackage.FolderOf(fromPath) is { } folder
        && Below(folder, path) is null
        && Below(SdkModules.SdkDirectory, path) is null;

    private void Note(string file)
    {
        string path = Path.GetFullPath(file);
        if (Below(folder, path) is not null) { _read.TryAdd(path, File.ReadAllBytes(path)); }
        else if (Below(SdkModules.SdkDirectory, path) is null) { Outside ??= path; }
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
        else if (isConfined)
        {
            yield break;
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
