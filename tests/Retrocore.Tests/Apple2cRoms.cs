// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIc's ROMs and disks for the tests that run them: <c>RETROCORE_IIC_ROMS</c>, a folder with one for each of
///  MAME's sets (<c>apple2c</c>, <c>apple2c0</c>, <c>apple2c3</c>, <c>apple2c4</c> and, for the IIc Plus, <c>apple2cp</c>), and
///  <c>RETROCORE_IIC_DISKS</c>; or <c>apple2c-roms/extract</c> and <c>apple2c-disks</c> under
///  <see cref="ExternalTestData.Root"/>.
/// </summary>
internal static class Apple2cRoms
{
    /// <summary>
    ///  Creates a IIc, or a IIc Plus, with one of its ROMs, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="set">MAME's name for the machine with that ROM.</param>
    /// <returns>The machine.</returns>
    internal static Apple2Machine LoadMachineOrSkip(string set) => new(Model(set), LoadOrSkip(set));

    /// <summary>
    ///  Loads one of the IIc's ROMs, or the IIc Plus's, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="set">MAME's name for the machine with that ROM.</param>
    /// <returns>The ROMs.</returns>
    internal static Apple2Roms LoadOrSkip(string set) =>
        Apple2Roms.LoadFromDirectory(Model(set), Path.Join(FolderOrSkip(set), set));

    private static Apple2Model Model(string set) => set == "apple2cp" ? Apple2Model.IIcPlus : Apple2Model.IIc;

    /// <summary>
    ///  Gets the folder with a folder for each of the IIc's ROMs, or ends the test inconclusive without it.
    /// </summary>
    /// <param name="set">A set that the test needs, or null.</param>
    /// <returns>The folder.</returns>
    internal static string FolderOrSkip(string? set = null)
    {
        string folder = Environment.GetEnvironmentVariable("RETROCORE_IIC_ROMS") ?? Path.Join(ExternalTestData.Root, "apple2c-roms", "extract");
        if (!Directory.Exists(set is null ? folder : Path.Join(folder, set)))
        {
            Assert.Inconclusive(
                $"Set RETROCORE_IIC_ROMS to a folder with the Apple IIc's ROMs, a folder for each MAME set{(set is null ? "" : $", with {set}")}.");
        }

        return folder;
    }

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
