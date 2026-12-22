// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's ROM dumps for the tests: MAME's sets unzipped, each in its folder (the plans repository's
///  <c>RetroCore/assets/mac-roms/extract</c>), in <c>RETROCORE_MAC_ROMS</c> or the test cache's
///  <c>mac-roms\extract</c>.
/// </summary>
internal static class MacRoms
{
    /// <summary>
    ///  Gets the folder of the sets.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_MAC_ROMS")
        ?? Path.Join(ExternalTestData.Root, "mac-roms", "extract");

    /// <summary>
    ///  Makes a machine with Apple's ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The machine at power-up.</returns>
    public static MacintoshMachine LoadMachineOrSkip(MacModel model) => new(
        model,
        model == MacModel.Mac128K
            ? LoadOrSkip("mac128k/342-0220-a.u6d", "mac128k/342-0221-a.u8d")
            : LoadOrSkip("mac512k/342-0220-b.u6d", "mac512k/342-0221-b.u8d"));

    // Interleaves the two chips, which hold the high and the low bytes.
    private static byte[] LoadOrSkip(string high, string low)
    {
        string highPath = Path.Join(Directory, high);
        string lowPath = Path.Join(Directory, low);
        if (!File.Exists(highPath) || !File.Exists(lowPath))
        {
            Assert.Inconclusive("Set RETROCORE_MAC_ROMS to a folder with MAME's mac128k and mac512k sets unzipped.");
        }

        byte[] highBytes = File.ReadAllBytes(highPath);
        byte[] lowBytes = File.ReadAllBytes(lowPath);
        byte[] rom = new byte[highBytes.Length * 2];
        for (int i = 0; i < highBytes.Length; i++)
        {
            rom[2 * i] = highBytes[i];
            rom[(2 * i) + 1] = lowBytes[i];
        }

        return rom;
    }
}
