// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;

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
    ///  Loads a machine's ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <returns>The image, its lowest bank first.</returns>
    public static byte[] LoadOrSkip(Apple2gsRomVersion version)
    {
        if (version != Apple2gsRomVersion.Rom03)
        {
            return LoadOrSkip(version == Apple2gsRomVersion.Rom01 ? Rom01 : "apple2gsr0/342-0077-a");
        }

        // The second chip's dump has its two banks the other way about: the vectors are at the end of its first half.
        byte[] low = LoadOrSkip("apple2gs/341-0728");
        byte[] high = LoadOrSkip("apple2gs/341-0748");
        return [.. low, .. high.AsSpan(0x1_0000), .. high.AsSpan(0, 0x1_0000)];
    }

    /// <summary>
    ///  Makes a machine whose keyboard microcontroller runs Apple's firmware, or ends the test inconclusive without the
    ///  ROMs.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="expansion">The RAM of a memory expansion card, in bytes.</param>
    /// <returns>The machine at power-up.</returns>
    public static Apple2gsMachine LoadMachineOrSkip(Apple2gsRomVersion version, int expansion = 0) => new(
        version,
        LoadOrSkip(version),
        expansion: expansion,
        adbFirmware: LoadAdbFirmwareOrSkip(version));

    /// <summary>
    ///  Loads the keyboard microcontroller's firmware, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="version">The ROM it goes with.</param>
    /// <returns>The firmware.</returns>
    public static byte[] LoadAdbFirmwareOrSkip(Apple2gsRomVersion version) =>
        LoadOrSkip(version == Apple2gsRomVersion.Rom03 ? "apple2gs/341s0632-2.bin" : "apple2gsr1/341s0345.bin");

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
