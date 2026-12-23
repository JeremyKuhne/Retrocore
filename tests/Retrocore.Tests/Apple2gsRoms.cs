// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's ROMs for the tests: the dumps, or the SDK's build of ROMs 01 and 03 without them. The dumps are
///  MAME's sets unzipped, each in its folder (the plans repository's <c>RetroCore/assets/apple2gs-roms/extract</c>), in
///  <c>RETROCORE_IIGS_ROMS</c> or the test cache's <c>apple2gs-roms\extract</c>.
/// </summary>
internal static class Apple2gsRoms
{
    private static readonly Lazy<Apple2gsRomSet> s_rom01 = new(() => Apple2gsRomSet.Build(Apple2gsRomVersion.Rom01));
    private static readonly Lazy<Apple2gsRomSet> s_rom03 = new(() => Apple2gsRomSet.Build(Apple2gsRomVersion.Rom03));

    /// <summary>
    ///  ROM 01, in its set's folder.
    /// </summary>
    public const string Rom01 = "apple2gsr1/342-0077-b";

    // ROM 00, and the first of ROM 03's two chips.
    private const string Rom00 = "apple2gsr0/342-0077-a";
    private const string Rom03 = "apple2gs/341-0728";

    /// <summary>
    ///  Gets the folder of the sets.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_IIGS_ROMS")
        ?? Path.Join(ExternalTestData.Root, "apple2gs-roms", "extract");

    /// <summary>
    ///  Loads a machine's ROM: the dump, or else the SDK's build, which is the same. Ends the test inconclusive for ROM 00
    ///  without its dump, because the SDK has only part of it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <returns>The image, its lowest bank first.</returns>
    public static byte[] LoadOrSkip(Apple2gsRomVersion version) =>
        HasDump(version) || !Apple2gsRomSet.Has(version) ? LoadDumpOrSkip(version) : [.. Built(version).Rom];

    /// <summary>
    ///  Loads a machine's ROM from its dump, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <returns>The image, its lowest bank first.</returns>
    public static byte[] LoadDumpOrSkip(Apple2gsRomVersion version)
    {
        if (version != Apple2gsRomVersion.Rom03)
        {
            return LoadOrSkip(version == Apple2gsRomVersion.Rom01 ? Rom01 : Rom00);
        }

        // The second chip's dump has its two banks the other way about: the vectors are at the end of its first half.
        byte[] low = LoadOrSkip(Rom03);
        byte[] high = LoadOrSkip("apple2gs/341-0748");
        return [.. low, .. high.AsSpan(0x1_0000), .. high.AsSpan(0, 0x1_0000)];
    }

    /// <summary>
    ///  Gives a launch the dumps, or the SDK's build without them. Ends the test inconclusive for ROM 00 without its dump.
    /// </summary>
    /// <param name="launch">The launch's options.</param>
    /// <param name="version">The ROM.</param>
    public static void GiveOrSkip(JsonObject launch, Apple2gsRomVersion version)
    {
        if (HasDump(version) || !Apple2gsRomSet.Has(version))
        {
            _ = LoadDumpOrSkip(version);
            launch["romDirectory"] = Directory;
        }
        else
        {
            launch["roms"] = "sdk";
        }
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
        adbFirmware: LoadAdbFirmware(version));

    /// <summary>
    ///  Loads the keyboard microcontroller's firmware: the dump, or else the SDK's build, which is the same.
    /// </summary>
    /// <param name="version">The ROM it goes with. ROM 00's is ROM 01's.</param>
    /// <returns>The firmware.</returns>
    public static byte[] LoadAdbFirmware(Apple2gsRomVersion version)
    {
        string path = Path.Join(Directory, FirmwareDump(version));
        return File.Exists(path) ? File.ReadAllBytes(path) : [.. Built(version).AdbFirmware];
    }

    /// <summary>
    ///  Loads the keyboard microcontroller's firmware from its dump, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="version">The ROM it goes with.</param>
    /// <returns>The firmware.</returns>
    public static byte[] LoadAdbFirmwareDumpOrSkip(Apple2gsRomVersion version) => LoadOrSkip(FirmwareDump(version));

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

    private static string FirmwareDump(Apple2gsRomVersion version) =>
        version == Apple2gsRomVersion.Rom03 ? "apple2gs/341s0632-2.bin" : "apple2gsr1/341s0345.bin";

    private static bool HasDump(Apple2gsRomVersion version) => File.Exists(Path.Join(Directory, version switch
    {
        Apple2gsRomVersion.Rom00 => Rom00,
        Apple2gsRomVersion.Rom01 => Rom01,
        _ => Rom03
    }));

    private static Apple2gsRomSet Built(Apple2gsRomVersion version) =>
        version == Apple2gsRomVersion.Rom03 ? s_rom03.Value : s_rom01.Value;
}
