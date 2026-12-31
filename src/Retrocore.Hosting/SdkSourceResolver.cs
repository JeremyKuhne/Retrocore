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
internal sealed class SdkSourceResolver : IAssemblySourceResolver, IAssemblyBinaryResolver
{
    /// <inheritdoc/>
    public bool TryResolve(string fromPath, string request, [NotNullWhen(returnValue: true)] out AssemblySource? source)
    {
        string path = SdkFiles.Chosen(AssemblySourcePaths.Resolve(fromPath, request));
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
        string path = SdkFiles.Chosen(AssemblySourcePaths.Resolve(fromPath, request));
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
}
