// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using System.Collections.Concurrent;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIc's ROMs and disks for the tests that run them: <c>RETROCORE_IIC_ROMS</c>, a folder with one for each of
///  MAME's sets (<c>apple2c</c>, <c>apple2c0</c>, <c>apple2c3</c>, <c>apple2c4</c> and, for the IIc Plus, <c>apple2cp</c>), and
///  <c>RETROCORE_IIC_DISKS</c>; or <c>apple2c-roms/extract</c> and <c>apple2c-disks</c> under
///  <see cref="ExternalTestData.Root"/>. Without a dump, the tests that run a machine run the SDK's build of its ROM.
/// </summary>
internal static class Apple2cRoms
{
    private static readonly ConcurrentDictionary<string, Lazy<Apple2Roms>> s_built = [];

    /// <summary>
    ///  Creates a IIc, or a IIc Plus, with one of its ROMs: the dump, or without it the SDK's build.
    /// </summary>
    /// <param name="set">MAME's name for the machine with that ROM.</param>
    /// <returns>The machine.</returns>
    internal static Apple2Machine LoadMachine(string set) =>
        new(Model(set), Directory.Exists(Path.Join(Folder, set)) ? LoadOrSkip(set) : Build(set));

    /// <summary>
    ///  Gives a launch the dumps' folder, or without them the SDK's build.
    /// </summary>
    /// <param name="args">The launch's arguments, which are changed.</param>
    /// <param name="set">MAME's name for the machine with the ROM that the launch runs.</param>
    /// <returns>The arguments.</returns>
    internal static JsonObject WithRoms(JsonObject args, string set)
    {
        args["sdkRoms"] = BasicNames.Inputs;
        if (Directory.Exists(Path.Join(Folder, set))) { args["romDirectory"] = Folder; }
        else { args["roms"] = "sdk"; }
        return args;
    }

    /// <summary>
    ///  Builds one of the IIc's ROMs, or the IIc Plus's, from the SDK's sources, once for all the tests.
    /// </summary>
    /// <param name="set">MAME's name for the machine with that ROM.</param>
    /// <returns>The ROMs.</returns>
    internal static Apple2Roms Build(string set) => s_built.GetOrAdd(
        set,
        name => new(() => SdkModules.BuildApple2cRoms(Version(name), BasicNames.Inputs))).Value;

    private static byte Version(string set) => set switch
    {
        "apple2c" => 0xFF,
        "apple2c0" => 0,
        "apple2c3" => 3,
        "apple2c4" => 4,
        "apple2cp" => 5,
        _ => throw new ArgumentOutOfRangeException(nameof(set), set, "There is no such set.")
    };

    /// <summary>
    ///  Loads one of the IIc's ROMs, or the IIc Plus's, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="set">MAME's name for the machine with that ROM.</param>
    /// <returns>The ROMs.</returns>
    internal static Apple2Roms LoadOrSkip(string set) =>
        Directory.Exists(Path.Join(Folder, set))
            ? Apple2Roms.LoadFromDirectory(Model(set), Path.Join(Folder, set))
            : throw new AssertInconclusiveException(
                $"Set RETROCORE_IIC_ROMS to a folder with the Apple IIc's ROMs, a folder for each MAME set, with {set}.");

    private static Apple2Model Model(string set) => set == "apple2cp" ? Apple2Model.IIcPlus : Apple2Model.IIc;

    private static string Folder =>
        Environment.GetEnvironmentVariable("RETROCORE_IIC_ROMS") ?? Path.Join(ExternalTestData.Root, "apple2c-roms", "extract");

    /// <summary>
    ///  Reads one of the IIc's disks, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="file">The disk's file name.</param>
    /// <returns>Its bytes.</returns>
    internal static byte[] LoadDiskOrSkip(string file)
    {
        string path = Path.Join(
            Environment.GetEnvironmentVariable("RETROCORE_IIC_DISKS") ?? Path.Join(ExternalTestData.Root, "apple2c-disks"),
            file);

        if (!File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_IIC_DISKS to a folder with Apple's disks for the IIc.");
        }

        return File.ReadAllBytes(path);
    }
}
