// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using System.Collections.Concurrent;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer's ROMs for tests: the dumps in <c>RETROCORE_COCO_ROMS</c> or
///  <c>%USERPROFILE%\Retrocore\coco-roms\extract</c> when they are there, and otherwise the ROMs built from the SDK's
///  sources, which are byte-identical to them, so the machine tests run with nothing external.
/// </summary>
internal static class CocoTestRoms
{
    private static readonly ConcurrentDictionary<(string Source, int Version), Lazy<byte[]>> s_built = new();
    private static readonly Lazy<byte[]> s_coco3 = new(() => CocoSdkModules.AssembleCoco3(SourceDirectory).Image);
    private static readonly ConcurrentDictionary<CocoModel, Lazy<CocoRoms>> s_dragons = new();
    private static readonly Lazy<byte[]> s_dragonDos = new(
        () => CocoSdkModules.AssembleDragonDos(Path.Join(SourceDirectory, "Dragon", "DragonDos.asm")).Sections[0].Bytes.ToArray());

    private static readonly Lazy<byte[]> s_rs232Pak = new(
        () => CocoSdkModules.AssembleRs232Pak(Path.Join(SourceDirectory, "Rs232Pak.asm")).Sections[0].Bytes.ToArray());

    /// <summary>
    ///  Gets the directory of the dumps, or null when there is none.
    /// </summary>
    internal static string? Dumps
    {
        get
        {
            string directory = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS")
                ?? Path.Join(ExternalTestData.Root, "coco-roms", "extract");

            return Directory.Exists(directory) ? directory : null;
        }
    }

    /// <summary>
    ///  Gets the machine's ROMs.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="color">Color BASIC's version, for a CoCo 1 or 2.</param>
    /// <param name="extended">Extended Color BASIC's version, or 0 for none, for a CoCo 1 or 2.</param>
    /// <returns>The ROMs.</returns>
    internal static CocoRoms Load(CocoModel model, int color = 12, int extended = 11)
    {
        CocoBoard board = CocoBoard.For(model);
        if (board.IsDragon) { return Dragon(model); }
        if (board.CloneSet is not null) { return Clone(model); }
        if (Dumps is { } directory) { return CocoRoms.Load(model, directory, color, extended); }
        if (model == CocoModel.Coco3) { return CocoRoms.ForCoco3(s_coco3.Value); }
        byte[] colorBasic = Built("ColorBasic.asm", color);
        byte[] extendedBasic = extended == 0 ? [] : Built("ExtendedBasic.asm", extended);
        return CocoRoms.ForCoco12(colorBasic, extendedBasic);
    }

    /// <summary>
    ///  Gets the folder of the Dragons' ROM dumps, <c>RETROCORE_DRAGON_ROMS</c> or the cache's
    ///  <c>dragon-roms/extract</c>, whether or not it is there.
    /// </summary>
    internal static string DragonDumps => Environment.GetEnvironmentVariable("RETROCORE_DRAGON_ROMS")
        ?? Path.Join(ExternalTestData.Root, "dragon-roms", "extract");

    /// <summary>
    ///  Gets a Dragon's BASIC from the dumps, or the SDK's build when they are not there.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs.</returns>
    internal static CocoRoms Dragon(CocoModel model = CocoModel.Dragon32) =>
        Dump(directory => CocoRoms.Load(model, directory))
            ?? s_dragons.GetOrAdd(model, key => new(() => CocoSdkModules.BuildDragon(SourceDirectory, key))).Value;

    /// <summary>
    ///  Gets the DOS of a Dragon's disk controller. Without its dump DragonDOS is built, and SuperDOS, which has no
    ///  source, ends the test as inconclusive.
    /// </summary>
    /// <param name="superDos">Whether it is SuperDOS for the Color Computer's controller.</param>
    /// <returns>The 8 KB ROM.</returns>
    internal static byte[] DragonDos(bool superDos = false)
    {
        if (Dump(directory => CocoRoms.LoadDragonDos(directory, superDos)) is { } rom) { return rom; }
        if (superDos) { Assert.Inconclusive("SuperDOS has no source, and its dump, sdtandy.rom, is missing."); }
        return s_dragonDos.Value;
    }

    /// <summary>
    ///  Gets the folder of the clones' ROM dumps, <c>RETROCORE_COCO_CLONE_ROMS</c> or the cache's
    ///  <c>coco-clone-roms/extract</c>, or null when a model's are not there and the SDK builds them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The folder.</returns>
    internal static string? CloneDirectory(CocoModel model)
    {
        string directory = CloneDumps;
        try
        {
            _ = CocoRoms.Load(model, directory);
            return directory;
        }
        catch (FileNotFoundException)
        {
            return null;
        }
    }

    private static CocoRoms Clone(CocoModel model) => CloneDirectory(model) is { } directory
        ? CocoRoms.Load(model, directory)
        : CocoSdkModules.BuildClone(SourceDirectory, model);

    private static string CloneDumps => Environment.GetEnvironmentVariable("RETROCORE_COCO_CLONE_ROMS")
        ?? Path.Join(ExternalTestData.Root, "coco-clone-roms", "extract");

    /// <summary>
    ///  Gets the Disk BASIC a clone runs: its maker's own, or Tandy's 1.1 where it has none. Without its dump, the CP
    ///  450's is built from its source, and the CD-6809's, which has none, ends the test as inconclusive.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The 8 KB ROM.</returns>
    internal static byte[] CloneDiskBasic(CocoModel model)
    {
        if (CocoRoms.LoadCloneDiskBasic(model, CloneDumps) is { } rom) { return rom; }
        if (model == CocoModel.Cd6809) { Assert.Inconclusive("The CD-6809's Disk BASIC has no source."); }
        string path = Path.Join(SourceDirectory, "DiskBasic.asm");
        return model == CocoModel.Cp400
            ? CocoSdkModules.AssembleDiskBasic(path, 11, model).Sections[0].Bytes.ToArray()
            : DiskBasic();
    }

    // One of the Dragons' dumps, or null when it is not there.
    private static TRom? Dump<TRom>(Func<string, TRom> load) where TRom : class
    {
        try
        {
            return load(DragonDumps);
        }
        catch (FileNotFoundException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets Disk Extended Color BASIC's ROM, for the disk controller.
    /// </summary>
    /// <param name="version">The version, 10 or 11.</param>
    /// <returns>The 8 KB ROM.</returns>
    internal static byte[] DiskBasic(int version = 11) =>
        Dumps is { } directory ? CocoRoms.LoadDiskBasic(directory, version) : Built("DiskBasic.asm", version);

    /// <summary>
    ///  Gets the Deluxe RS-232 Program Pak's terminal ROM: the dump when it is with the others, and otherwise built
    ///  from <c>Rs232Pak.asm</c>.
    /// </summary>
    /// <returns>The 4 KB ROM.</returns>
    internal static byte[] Rs232Pak() =>
        (Dumps is { } directory ? CocoRoms.LoadRs232Pak(directory) : null) ?? s_rs232Pak.Value;

    private static string SourceDirectory => Path.Join(AppContext.BaseDirectory, "Inputs", "Coco");

    // One of the 8 KB BASICs, built from its source once for each version, even when tests ask for it in parallel:
    // GetOrAdd may make more than one Lazy, but only the one it keeps is evaluated.
    private static byte[] Built(string source, int version) =>
        s_built.GetOrAdd((source, version), key => new(() => Assemble(key.Source, key.Version))).Value;

    private static byte[] Assemble(string source, int version)
    {
        string path = Path.Join(SourceDirectory, source);
        return (source switch
        {
            "ColorBasic.asm" => CocoSdkModules.AssembleColorBasic(path, version),
            "ExtendedBasic.asm" => CocoSdkModules.AssembleExtendedBasic(path, version),
            _ => CocoSdkModules.AssembleDiskBasic(path, version)
        }).Sections[0].Bytes.ToArray();
    }
}
