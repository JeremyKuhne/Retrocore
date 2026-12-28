// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Where the disks, tapes and cartridges are that the tests and benchmarks read, which are never in the repository: in
///  the <c>Test Media</c> library under the external files (<see cref="RetrocorePlaces.Cache"/>).
/// </summary>
/// <remarks>
///  <para>
///   The library is an archive, so no machine writes to the images. Its folders are by machine or kind, such as
///   <c>Test Media\iie-disks</c>. <c>tools/TestMedia.mjs</c> is the same for the scripts.
///  </para>
/// </remarks>
internal static class TestMedia
{
    /// <summary>
    ///  The library's folder, under the external files.
    /// </summary>
    internal const string Library = "Test Media";

    /// <summary>
    ///  Gets the path of a file in the library, or a folder of them.
    /// </summary>
    /// <param name="path">Its path in the library, such as <c>iie-disks</c> and a disk's file name.</param>
    /// <returns>The full path, where nothing need be.</returns>
    internal static string PathOf(params ReadOnlySpan<string> path) =>
        Path.Join(RetrocorePlaces.Current.Cache, Library, Path.Join(path));

    /// <summary>
    ///  Gets the path of a file in the folder that a variable names, or without the variable in the library's.
    /// </summary>
    /// <param name="variable">The variable, such as <c>RETROCORE_APPLE3_DISKS</c>. An empty one is not set.</param>
    /// <param name="folder">The library's folder, such as <c>apple3-disks</c>.</param>
    /// <param name="file">The file's path in the folder.</param>
    /// <returns>The full path, where nothing need be.</returns>
    internal static string PathIn(string variable, string folder, params ReadOnlySpan<string> file)
    {
        string? configured = Environment.GetEnvironmentVariable(variable);
        return Path.Join(string.IsNullOrEmpty(configured) ? PathOf(folder) : configured, Path.Join(file));
    }
}
