// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;
using Retrocore.Media;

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
    /// <param name="ramSize">The size of its memory, or null for what it was sold with.</param>
    /// <returns>The machine at power-up.</returns>
    public static MacintoshMachine LoadMachineOrSkip(MacModel model, int? ramSize = null) => new(
        model,
        model.Id switch
        {
            "mac128k" => LoadOrSkip("mac128k/342-0220-a.u6d", "mac128k/342-0221-a.u8d"),
            "mac512k" when model.RomSize == MacModel.MacPlus.RomSize =>
                LoadOrSkip("mac512ke/342-0341-c.u6d", "mac512ke/342-0342-b.u8d"),
            "mac512k" => LoadOrSkip("mac512k/342-0220-b.u6d", "mac512k/342-0221-b.u8d"),
            "macplus" => LoadOrSkip("macplus/342-0341-c.u6d", "macplus/342-0342-b.u8d"),
            "macse" => LoadFileOrSkip("macse/macse.rom"),
            _ => throw new ArgumentOutOfRangeException(nameof(model), model.Id, message: null)
        },
        ramSize,
        model.IsSE ? LoadTransceiverOrSkip() : default);

    /// <summary>
    ///  Loads a System disk's raw image (the plans repository's <c>RetroCore/assets/mac-disks</c>) from
    ///  <c>RETROCORE_MAC_DISKS</c> or the test cache's <c>mac-disks</c>, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="name">The image's file name.</param>
    /// <returns>The disk.</returns>
    public static DiskCopyImage LoadDiskOrSkip(string name)
    {
        const int DoubleSided = 1600 * DiskCopyImage.SectorSize;
        string folder = Environment.GetEnvironmentVariable("RETROCORE_MAC_DISKS")
            ?? Path.Join(ExternalTestData.Root, "mac-disks");

        string path = Path.Join(folder, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"Set RETROCORE_MAC_DISKS to a folder with {name}."); }
        byte[] data = File.ReadAllBytes(path);
        return DiskCopyImage.Create("", data, [], data.Length == DoubleSided ? (byte)0x22 : (byte)0x02);
    }

    /// <summary>
    ///  Loads the firmware of the Macintosh SE's Apple Desktop Bus transceiver, or ends the test inconclusive without
    ///  it.
    /// </summary>
    /// <returns>The 1K of firmware.</returns>
    public static byte[] LoadTransceiverOrSkip() => LoadFileOrSkip("macse/342s0440-b.bin");

    private static byte[] LoadFileOrSkip(string name)
    {
        string path = Path.Join(Directory, name);
        if (!File.Exists(path)) { Assert.Inconclusive("Set RETROCORE_MAC_ROMS to a folder with MAME's macse set."); }
        return File.ReadAllBytes(path);
    }

    // Interleaves the two chips, which hold the high and the low bytes.
    private static byte[] LoadOrSkip(string high, string low)
    {
        string highPath = Path.Join(Directory, high);
        string lowPath = Path.Join(Directory, low);
        if (!File.Exists(highPath) || !File.Exists(lowPath))
        {
            Assert.Inconclusive(
                "Set RETROCORE_MAC_ROMS to a folder with MAME's mac128k, mac512k, mac512ke and macplus sets.");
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
