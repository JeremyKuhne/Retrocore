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
    private const string FdhdDump = "macsefd/be06e171.rom";
    private const string ClassicDump = "macclasc/341-0813__=c=1983-90_apple__japan__910d_d.27c4096_be.ue1";
    private const string TransceiverDump = "macse/342s0440-b.bin";

    private static readonly Lazy<byte[]> s_plusRom = Built(MacModel.MacPlus);
    private static readonly Lazy<byte[]> s_rom128K = Built(MacModel.Mac128K);
    private static readonly Lazy<byte[]> s_rom512K = Built(MacModel.Mac512K);
    private static readonly Lazy<byte[]> s_seRom = Built(MacModel.MacSE);
    private static readonly Lazy<byte[]> s_fdhdRom = Built(MacModel.MacSEFdhd);
    private static readonly Lazy<byte[]> s_classicRom = Built(MacModel.MacClassic);

    private static readonly Lazy<byte[]> s_transceiver =
        new(() => MacDebugTarget.RomBytes(MacDebugTarget.BuildTransceiver()).ToArray());

    /// <summary>
    ///  Gets the folder of the sets.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_MAC_ROMS")
        ?? Path.Join(ExternalTestData.Root, "mac-roms", "extract");

    /// <summary>
    ///  Gets the path of a System disk.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its path, which may not be a file.</returns>
    public static string Disk(string name) => TestMedia.PathIn("RETROCORE_MAC_DISKS", "mac-disks", name);

    /// <summary>
    ///  Makes a machine with Apple's ROM. The SDK's source gives the same one where there is no dump, but for the
    ///  Macintosh Classic's startup disk.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="ramSize">The size of its memory, or null for what it was sold with.</param>
    /// <returns>The machine at power-up.</returns>
    public static MacintoshMachine LoadMachine(MacModel model, int? ramSize = null) => new(
        model,
        model.Id switch
        {
            "mac128k" => Load("mac128k/342-0220-a.u6d", "mac128k/342-0221-a.u8d") ?? s_rom128K.Value,
            "mac512k" when model.RomSize == MacModel.MacPlus.RomSize =>
                Load($"mac512ke/{PlusHighChip}", $"mac512ke/{PlusLowChip}") ?? s_plusRom.Value,
            "mac512k" => Load("mac512k/342-0220-b.u6d", "mac512k/342-0221-b.u8d") ?? s_rom512K.Value,
            "macplus" => Load($"macplus/{PlusHighChip}", $"macplus/{PlusLowChip}") ?? s_plusRom.Value,
            "macse" when model.IsClassic => LoadFile(ClassicDump) ?? s_classicRom.Value,
            "macse" when model.HasSuperDrives => LoadFile(FdhdDump) ?? s_fdhdRom.Value,
            "macse" => LoadFile("macse/macse.rom") ?? s_seRom.Value,
            _ => throw new ArgumentOutOfRangeException(nameof(model), model.Id, message: null)
        },
        ramSize,
        model.IsSE ? LoadTransceiver() : default);

    /// <summary>
    ///  Gets which ROMs a launch of a model takes: the dumps, or without them the SDK's build.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The launch's <c>roms</c>, for a <c>romDirectory</c> of <see cref="Directory"/>.</returns>
    public static string LaunchRoms(MacModel model)
    {
        (string set, string first, string second) = MacDebugTarget.RomChips(model);
        return LoadFile($"{set}/{first}") is null || LoadFile($"{set}/{second}") is null ? "sdk" : "dumps";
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
    ///  <c>RETROCORE_MAC_DISKS</c> or <c>mac-disks</c> (<see cref="TestMedia"/>), or ends the test inconclusive without it.
    /// </summary>
    /// <param name="name">The image's file name.</param>
    /// <returns>The disk.</returns>
    public static DiskCopyImage LoadDiskOrSkip(string name)
    {
        const int DoubleSided = 1600 * DiskCopyImage.SectorSize;
        string path = Disk(name);
        if (!File.Exists(path)) { Assert.Inconclusive($"Set RETROCORE_MAC_DISKS to a folder with {name}."); }
        byte[] data = File.ReadAllBytes(path);
        return DiskCopyImage.Create("", data, [], data.Length == DoubleSided ? (byte)0x22 : (byte)0x02);
    }

    /// <summary>
    ///  Loads the dump of the Macintosh SE's, SE FDHD's or Classic's ROM, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="model">Which of the three.</param>
    /// <returns>The 256K, or the Classic's 512K.</returns>
    public static byte[] LoadSeDumpOrSkip(MacModel model) =>
        LoadFileOrSkip(model.IsClassic ? ClassicDump : model.HasSuperDrives ? FdhdDump : "macse/macse.rom");

    /// <summary>
    ///  Loads the firmware of the Macintosh SE's Apple Desktop Bus transceiver. The SDK's source gives the same one where
    ///  there is no dump.
    /// </summary>
    /// <returns>The 1K of firmware.</returns>
    public static byte[] LoadTransceiver() => LoadFile(TransceiverDump) ?? s_transceiver.Value;

    /// <summary>
    ///  Loads the dump of the transceiver's firmware, or ends the test inconclusive without it.
    /// </summary>
    /// <returns>The 1K of firmware.</returns>
    public static byte[] LoadTransceiverDumpOrSkip() => LoadFileOrSkip(TransceiverDump);

    /// <summary>
    ///  Creates a Macintosh SE/30 with the dumps of MAME's macse30 set, or ends the test inconclusive without them.
    /// </summary>
    /// <param name="megabytes">The size of its memory.</param>
    /// <returns>The machine, at power-up.</returns>
    public static MacSe30Machine LoadSe30OrSkip(int megabytes = 4) => new(
        LoadFileOrSkip("macse30/97221136.rom"),
        LoadFileOrSkip("macse30/se30vrom.uk6"),
        LoadTransceiver(),
        megabytes << 20);

    private static Lazy<byte[]> Built(MacModel model) =>
        new(() => MacDebugTarget.RomBytes(MacDebugTarget.BuildRom(model)).ToArray());

    private static byte[] LoadFileOrSkip(string name)
    {
        if (LoadFile(name) is { } file) { return file; }
        Assert.Inconclusive("Set RETROCORE_MAC_ROMS to a folder with MAME's macse, macsefd, macclasc and macse30 sets.");
        return [];
    }

    private static byte[]? LoadFile(string name)
    {
        string path = Path.Join(Directory, name);
        return File.Exists(path) ? File.ReadAllBytes(path) : null;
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
