// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using System.Diagnostics.CodeAnalysis;

namespace Retrocore.Hosting;

/// <summary>
///  Resolves an assembly's includes as <see cref="FileAssemblySourceResolver"/> does, from wherever the SDK's files are
///  (<see cref="SdkFiles"/>).
/// </summary>
/// <param name="usersFirst">
///  Whether a file in the user's folder of sources comes before the SDK's of the same path, as for a source of the user's.
/// </param>
internal sealed class SdkSourceResolver(bool usersFirst = false) : IAssemblySourceResolver, IAssemblyBinaryResolver
{
    /// <inheritdoc/>
    public bool TryResolve(string fromPath, string request, [NotNullWhen(returnValue: true)] out AssemblySource? source)
    {
        string path = Resolve(fromPath, request);
        try
        {
            source = new(SdkFiles.ReadAllText(path), path);
            return true;
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            source = null;
            return false;
        }
    }

    /// <inheritdoc/>
    public bool TryResolveBinary(string fromPath, string request, [NotNullWhen(returnValue: true)] out byte[]? data)
    {
        string path = Resolve(fromPath, request);
        try
        {
            data = SdkFiles.ReadAllBytes(path);
            return true;
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            data = null;
            return false;
        }
    }

    private string Resolve(string fromPath, string request)
    {
        string path = AssemblySourcePaths.Resolve(fromPath, request);
        return usersFirst ? SdkFiles.Chosen(path) : path;
    }
}
