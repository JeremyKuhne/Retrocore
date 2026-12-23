// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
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
    private const string PlusHighChip = "342-0341-c.u6d";
    private const string PlusLowChip = "342-0342-b.u8d";

    private static readonly Lazy<byte[]> s_plusRom = Built(MacModel.MacPlus);
    private static readonly Lazy<byte[]> s_rom128K = Built(MacModel.Mac128K);
    private static readonly Lazy<byte[]> s_rom512K = Built(MacModel.Mac512K);

    /// <summary>
    ///  Gets the folder of the sets.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_MAC_ROMS")
        ?? Path.Join(ExternalTestData.Root, "mac-roms", "extract");

    /// <summary>
    ///  Makes a machine with Apple's ROM. For every model but the Macintosh SE the SDK's source gives the same ROM where
    ///  there is no dump; for the SE the test ends inconclusive without it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="ramSize">The size of its memory, or null for what it was sold with.</param>
    /// <returns>The machine at power-up.</returns>
    public static MacintoshMachine LoadMachineOrSkip(MacModel model, int? ramSize = null) => new(
        model,
        model.Id switch
        {
            "mac128k" => Load("mac128k/342-0220-a.u6d", "mac128k/342-0221-a.u8d") ?? s_rom128K.Value,
            "mac512k" when model.RomSize == MacModel.MacPlus.RomSize =>
                Load($"mac512ke/{PlusHighChip}", $"mac512ke/{PlusLowChip}") ?? s_plusRom.Value,
            "mac512k" => Load("mac512k/342-0220-b.u6d", "mac512k/342-0221-b.u8d") ?? s_rom512K.Value,
            "macplus" => Load($"macplus/{PlusHighChip}", $"macplus/{PlusLowChip}") ?? s_plusRom.Value,
            "macse" => LoadFileOrSkip("macse/macse.rom"),
            _ => throw new ArgumentOutOfRangeException(nameof(model), model.Id, message: null)
        },
        ramSize,
        model.IsSE ? LoadTransceiverOrSkip() : default);

    /// <summary>
    ///  Gets which ROMs a launch of a model takes: the dumps, or without them the SDK's build. Ends the test inconclusive
    ///  when there is neither, as for the Macintosh SE.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The launch's <c>roms</c>, for a <c>romDirectory</c> of <see cref="Directory"/>.</returns>
    public static string LaunchRomsOrSkip(MacModel model)
    {
        if (model.IsSE)
        {
            _ = LoadMachineOrSkip(model);
            return "dumps";
        }

        (string set, string high, string low) = MacDebugTarget.RomChips(model);
        return Load($"{set}/{high}", $"{set}/{low}") is null ? "sdk" : "dumps";
    }

    /// <summary>
    ///  Loads the dump of the Macintosh 128K's or 512K's ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="model">Which Macintosh's, 128 or 512.</param>
    /// <returns>The 64K.</returns>
    public static byte[] Load64KDumpOrSkip(int model)
    {
        (string set, string high, string low) =
            MacDebugTarget.RomChips(model == 128 ? MacModel.Mac128K : MacModel.Mac512K);

        return LoadOrSkip($"{set}/{high}", $"{set}/{low}");
    }

    /// <summary>
    ///  Writes a ROM as the Macintosh Plus's two chips, which the 512K enhanced's launch takes too.
    /// </summary>
    /// <param name="rom">The 128K.</param>
    /// <param name="folder">The folder to write them to.</param>
    public static void WritePlusChips(ReadOnlySpan<byte> rom, string folder)
    {
        byte[] high = new byte[rom.Length / 2], low = new byte[rom.Length / 2];
        for (int index = 0; index < rom.Length; index++)
        {
            (index % 2 == 0 ? high : low)[index / 2] = rom[index];
        }

        File.WriteAllBytes(Path.Join(folder, PlusHighChip), high);
        File.WriteAllBytes(Path.Join(folder, PlusLowChip), low);
    }

    /// <summary>
    ///  Loads the dump of the Macintosh Plus's ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="revision">The ROM's revision, 1 to 3.</param>
    /// <returns>The 128K.</returns>
    public static byte[] LoadPlusDumpOrSkip(int revision = 3) => revision switch
    {
        1 => LoadOrSkip("macplus/342-0341-a.u6d", "macplus/342-0342-a.u8d"),
        2 => LoadOrSkip("macplus/342-0341-b.u6d", "macplus/342-0342-a.u8d"),
        _ => LoadOrSkip($"macplus/{PlusHighChip}", $"macplus/{PlusLowChip}")
    };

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

    private static Lazy<byte[]> Built(MacModel model) =>
        new(() => MacDebugTarget.RomBytes(MacDebugTarget.BuildRom(model)).ToArray());

    private static byte[] LoadFileOrSkip(string name)
    {
        string path = Path.Join(Directory, name);
        if (!File.Exists(path)) { Assert.Inconclusive("Set RETROCORE_MAC_ROMS to a folder with MAME's macse set."); }
        return File.ReadAllBytes(path);
    }

    private static byte[] LoadOrSkip(string high, string low)
    {
        if (Load(high, low) is { } rom) { return rom; }
        Assert.Inconclusive($"Set RETROCORE_MAC_ROMS to a folder with MAME's {Path.GetDirectoryName(high)} set.");
        return [];
    }

    // Interleaves the two chips, which hold the high and the low bytes.
    private static byte[]? Load(string high, string low)
    {
        string highPath = Path.Join(Directory, high);
        string lowPath = Path.Join(Directory, low);
        if (!File.Exists(highPath) || !File.Exists(lowPath)) { return null; }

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
