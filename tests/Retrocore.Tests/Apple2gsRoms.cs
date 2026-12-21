// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's ROM dumps for the tests: MAME's sets unzipped, each in its folder (the plans repository's
///  <c>RetroCore/assets/apple2gs-roms/extract</c>), in <c>RETROCORE_IIGS_ROMS</c> or the test cache's
///  <c>apple2gs-roms\extract</c>.
/// </summary>
internal static class Apple2gsRoms
{
    /// <summary>
    ///  ROM 01, in its set's folder.
    /// </summary>
    public const string Rom01 = "apple2gsr1/342-0077-b";

    /// <summary>
    ///  Gets the folder of the sets.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_IIGS_ROMS")
        ?? Path.Join(ExternalTestData.Root, "apple2gs-roms", "extract");

    /// <summary>
    ///  Loads a ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="file">The set and file, such as <see cref="Rom01"/>.</param>
    /// <returns>The ROM.</returns>
    public static byte[] LoadOrSkip(string file)
    {
        string path = Path.Join(Directory, file);
        if (!File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_IIGS_ROMS to a folder with MAME's Apple IIgs sets unzipped.");
        }

        return File.ReadAllBytes(path);
    }
}
