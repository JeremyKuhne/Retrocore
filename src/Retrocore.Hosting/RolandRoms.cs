// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Roland;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Finds the ROMs of Roland's sound modules for a launch: a firmware and the sounds, under MAME's names or the usual
///  ones without a version.
/// </summary>
/// <remarks>
///  <para>
///   They are looked for in the launch's <c>romDirectory</c>, the user's ROM folders, <c>RETROCORE_ROLAND_ROMS</c> or
///   without it the cache's <c>roland-roms</c> folder, or in a folder <c>mt32</c>, <c>cm32l</c> or <c>roland-roms</c> of
///   one of them. The firmware is the newest in the first of these that has one. The SDK has no source of them.
///  </para>
/// </remarks>
internal static class RolandRoms
{
    /// <summary>
    ///  The modules' variable.
    /// </summary>
    internal const string Variable = "RETROCORE_ROLAND_ROMS";

    private const string Folder = "roland-roms";

    private static readonly string[] s_folders = ["mt32", "cm32l", Folder];

    private static readonly string[] s_mt32Firmware =
    [
        "mt32_ctrl_1_07.rom",
        "mt32_ctrl_1_06.rom",
        "mt32_ctrl_1_05.rom",
        "mt32_ctrl_1_04.rom",
        "mt32_ctrl_bluer.rom",
        "MT32_CONTROL.ROM"
    ];

    private static readonly string[] s_cm32LFirmware =
        ["cm32l_ctrl_1_02.rom", "cm32l_ctrl_1_00.rom", "cm32ln_ctrl_1_00.rom", "CM32L_CONTROL.ROM"];

    private static readonly string[] s_mt32Sounds = ["mt32_pcm.rom", "MT32_PCM.ROM"];
    private static readonly string[] s_cm32LSounds = ["cm32l_pcm.rom", "CM32L_PCM.ROM"];

    /// <summary>
    ///  Makes a module with the ROMs that a launch has for it.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="model">The module.</param>
    /// <returns>The module.</returns>
    /// <exception cref="ArgumentException">A ROM is missing or can't be read.</exception>
    internal static RolandModule Load(JsonObject args, RolandModel model)
    {
        (string[] firmware, string[] sounds) = model == RolandModel.Cm32L
            ? (s_cm32LFirmware, s_cm32LSounds)
            : (s_mt32Firmware, s_mt32Sounds);

        // The launch's folder is the machine's, so the modules' own come after it.
        JsonObject others = (JsonObject)args.DeepClone();
        others.Remove("romDirectory");
        List<string> folders = LaunchRoms.Folders(others, Variable, Folder);
        if (args.String("romDirectory") is { } named && !string.IsNullOrWhiteSpace(named))
        {
            folders.Insert(0, Path.GetFullPath(named));
        }

        string firmwarePath = Find(firmware);
        string soundsPath = Find(sounds);
        try
        {
            return new(model, File.ReadAllBytes(firmwarePath), File.ReadAllBytes(soundsPath));
        }
        catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
        {
            throw new ArgumentException($"The {NameOf(model)}'s ROMs can't be read: {exception.Message}", exception);
        }

        string Find(string[] names) =>
            folders
                .SelectMany(_ => names, (folder, name) => Trs80Model3DebugTarget.Find(folder, s_folders, name))
                .FirstOrDefault(path => path is not null)
                ?? throw new MissingRomsException(
                    $"The {NameOf(model)} needs Roland's ROMs, and {names[0]} isn't there: put it in {Variable}'s folder, "
                        + $"the cache's {Folder} folder or one of the ROM folders.");
    }

    /// <summary>
    ///  Gets a module's name.
    /// </summary>
    /// <param name="model">The module.</param>
    /// <returns>The name.</returns>
    internal static string NameOf(RolandModel model) => model == RolandModel.Cm32L ? "CM-32L" : "MT-32";
}
