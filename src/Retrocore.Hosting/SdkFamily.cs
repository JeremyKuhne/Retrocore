// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Finds a machine family's folder of ROM sources.
/// </summary>
internal static class SdkFamily
{
    /// <summary>
    ///  Gets a family's folder of ROM sources, whether it has the sources or their symbol files alone.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, the family's folder, or null for the host's copy.</param>
    /// <param name="family">The name of the family's folder.</param>
    /// <returns>The directory's folder of that name, or the directory itself when it has none.</returns>
    internal static string Directory(string? directory, string family)
    {
        string root = directory ?? SdkModules.RomDirectory;
        string folder = Path.Join(root, family);
        return directory is null || SdkFiles.DirectoryExists(folder) ? folder : root;
    }
}
