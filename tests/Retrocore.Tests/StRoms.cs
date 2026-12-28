// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.IO.Compression;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's ROM dumps for the tests: MAME's sets unzipped, each in its folder (the plans repository's
///  <c>RetroCore/assets/atarist-roms/extract</c>), in <c>RETROCORE_ATARIST_ROMS</c> or the test cache's
///  <c>atarist-roms\extract</c>.
/// </summary>
internal static class StRoms
{
    private const string EvenChip = "megaste/atari mega ste 205 018 tms27c010.bin";
    private const string OddChip = "megaste/atari mega ste 205 019 tms27c010.bin";

    private static readonly ConcurrentDictionary<string, byte[]> s_tos = [];
    private static readonly Lazy<byte[]> s_keyboard = new(() => StSdkModules.BuildKeyboard(directory: null));

    /// <summary>
    ///  Gets the folder of the sets.
    /// </summary>
    public static string Directory => Environment.GetEnvironmentVariable("RETROCORE_ATARIST_ROMS")
        ?? Path.Join(ExternalTestData.Root, "atarist-roms", "extract");

    /// <summary>
    ///  Gets the path of a disk, in <c>RETROCORE_ATARIST_DISKS</c> or <c>atarist-disks</c> (<see cref="TestMedia"/>).
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its path, which may not be a file.</returns>
    public static string Disk(string name) => TestMedia.PathIn("RETROCORE_ATARIST_DISKS", "atarist-disks", name);

    /// <summary>
    ///  Gets the keyboard's ROM, as the SDK's source builds it: byte for byte the dump
    ///  (<see cref="StKeyboardRomSourceTests"/>).
    /// </summary>
    public static byte[] Keyboard => (byte[])s_keyboard.Value.Clone();

    /// <summary>
    ///  Makes an ST with one of Atari's ROMs, and the keyboard's, or ends the test inconclusive when
    ///  <see cref="LoadOrSkip"/> does.
    /// </summary>
    /// <param name="tos">
    ///  The ROM: <c>tos100.bin</c>, <c>tos102.bin</c>, <c>tos104.bin</c> or the boot ROM's, or for the STE
    ///  <c>tos106.bin</c> or <c>tos162.bin</c>, or for the Mega STE <c>tos205</c>, in two chips, or
    ///  <c>tos206.bin</c>.
    /// </param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="ramSize">The size of its memory, or null for the model's own.</param>
    /// <param name="model">The model, or null for the ST.</param>
    /// <returns>The machine at power-up.</returns>
    public static StMachine LoadMachineOrSkip(
        string tos,
        StMonitor monitor,
        int? ramSize = null,
        StModel? model = null) => new(
            model ?? StModel.St,
            tos == "tos205"
                ? LoadTos205()
                : LoadOrSkip($"{SetOf(model)}/{tos}"),
            Keyboard,
            monitor,
            ramSize);

    /// <summary>
    ///  Loads a hard disk that Atari's HDX 3.5 formatted and HINSTALL put its driver on, version 4.02, from
    ///  <c>RETROCORE_ATARIST_DISKS</c> (the plans repository's <c>RetroCore/assets/atarist-disks</c>) or
    ///  <c>atarist-disks</c> (<see cref="TestMedia"/>), or ends the test inconclusive without it.
    /// </summary>
    /// <returns>Its 20 MB.</returns>
    public static byte[] LoadHardDiskOrSkip()
    {
        using GZipStream packed = new(new MemoryStream(LoadDiskOrSkip("hard-disk-ahdi-4.02.img.gz")), CompressionMode.Decompress);
        using MemoryStream image = new();
        packed.CopyTo(image);
        return image.ToArray();
    }

    /// <summary>
    ///  Loads a file of the folder that <see cref="LoadHardDiskOrSkip"/> reads, or ends the test inconclusive without
    ///  it.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its bytes.</returns>
    public static byte[] LoadDiskOrSkip(string name)
    {
        string path = Disk(name);
        if (!File.Exists(path)) { Assert.Inconclusive($"Set RETROCORE_ATARIST_DISKS to a folder with {name}."); }
        return File.ReadAllBytes(path);
    }

    private static string SetOf(StModel? model) =>
        model is not { IsEnhanced: true } ? "st" : model.IsAccelerated ? "megaste" : "ste";

    // TOS 2.05's chips, the even bytes' and the odd bytes', or without them the SDK's build.
    private static byte[] LoadTos205() => HasTos205Dump ? LoadTos205DumpOrSkip() : Tos("2.05");

    private static bool HasTos205Dump => File.Exists(Path.Join(Directory, EvenChip)) && File.Exists(Path.Join(Directory, OddChip));

    /// <summary>
    ///  Loads TOS 2.05 from the dumps of its two chips, or ends the test inconclusive without them.
    /// </summary>
    /// <returns>Its bytes.</returns>
    public static byte[] LoadTos205DumpOrSkip()
    {
        byte[] even = LoadDumpOrSkip(EvenChip);
        byte[] odd = LoadDumpOrSkip(OddChip);
        byte[] rom = new byte[even.Length * 2];
        for (int i = 0; i < even.Length; i++) { (rom[i * 2], rom[(i * 2) + 1]) = (even[i], odd[i]); }
        return rom;
    }

    /// <summary>
    ///  Loads one of the ROMs: its dump, or without it the SDK's build of TOS or the boot ROM, byte for byte the
    ///  same (<see cref="StTosSourceTests"/>, <see cref="StBootRomSourceTests"/>), or ends the test inconclusive.
    /// </summary>
    /// <param name="name">The file's name, with its set's folder.</param>
    /// <returns>Its bytes.</returns>
    public static byte[] LoadOrSkip(string name) => File.Exists(Path.Join(Directory, name))
        ? LoadDumpOrSkip(name)
        : name switch
        {
            "st/tos100.bin" => Tos("1.00"),
            "st/tos102.bin" => Tos("1.02"),
            "st/tos104.bin" => Tos("1.04"),
            "ste/tos106.bin" => Tos("1.06"),
            "ste/tos162.bin" => Tos("1.62"),
            "megaste/tos205.bin" => LoadTos205(),
            "megaste/tos206.bin" => Tos("2.06"),
            "st/tos099.bin" => StSdkModules.BuildBootRom(directory: null),
            _ => LoadDumpOrSkip(name)
        };

    private static byte[] Tos(string version) =>
        (byte[])s_tos.GetOrAdd(version, key => StSdkModules.BuildTos(directory: null, key)).Clone();

    /// <summary>
    ///  Loads one of the dumps, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="name">The file's name, with its set's folder.</param>
    /// <returns>Its bytes.</returns>
    public static byte[] LoadDumpOrSkip(string name)
    {
        string path = Path.Join(Directory, name);
        if (!File.Exists(path)) { Assert.Inconclusive("Set RETROCORE_ATARIST_ROMS to a folder with MAME's st set."); }
        return File.ReadAllBytes(path);
    }
}
