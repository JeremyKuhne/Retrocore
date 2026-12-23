// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI's vendor files for the tests: the ROM dumps and programs in <c>RETROCORE_IMSAI_ROMS</c>, and the disks in
///  <c>RETROCORE_IMSAI_DISKS</c>, by default the <c>imsai-roms</c> and <c>imsai-disks</c> folders of the external test
///  data (the plans repository's <c>RetroCore/assets</c> has both).
/// </summary>
internal static class ImsaiTestFiles
{
    /// <summary>
    ///  Finds a dump or program.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its path, or null without it.</returns>
    public static string? Rom(string name) => Find("RETROCORE_IMSAI_ROMS", "imsai-roms", name);

    /// <summary>
    ///  Loads a disk image, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its bytes.</returns>
    public static byte[] DiskOrSkip(string name)
    {
        string? path = Find("RETROCORE_IMSAI_DISKS", "imsai-disks", name);
        if (path is null) { Assert.Inconclusive($"Set RETROCORE_IMSAI_DISKS to the folder with {name}."); }
        return File.ReadAllBytes(path);
    }

    private static string? Find(string variable, string folder, string name)
    {
        string directory = Environment.GetEnvironmentVariable(variable) is { Length: > 0 } configured
            ? configured
            : Path.Join(ExternalTestData.Root, folder);

        string path = Path.Join(directory, name);
        return File.Exists(path) ? path : null;
    }
}
