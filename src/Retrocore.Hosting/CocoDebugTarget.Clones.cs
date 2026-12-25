// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The Brazilian and Mexican clones' ROMs.
internal sealed partial class CocoDebugTarget
{
    private const string CloneRomVariable = "RETROCORE_COCO_CLONE_ROMS";
    private const string CloneRomFolder = "coco-clone-roms/extract";

    // MAME's name for the clone's set, or null for Tandy's machines and the Dragons.
    private string? CloneSet => _machine.Configuration.Board.CloneSet;

    /// <summary>
    ///  Loads a clone's ROMs.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   They are MAME's dumps, in <c>romDirectory</c>, <c>RETROCORE_COCO_CLONE_ROMS</c> or the cache's
    ///   <c>coco-clone-roms/extract</c>, or the folder named as the model's set in one of them, else built from the
    ///   SDK's sources.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="model">The model.</param>
    /// <param name="sdk">The directory of the SDK's sources.</param>
    /// <returns>The ROMs and the folder they came from, or null for the SDK's build.</returns>
    /// <exception cref="ArgumentException">An argument is wrong, or a dump is missing or cannot be read.</exception>
    private static (CocoRoms Roms, string? Directory) CloneRoms(JsonObject args, CocoModel model, string sdk)
    {
        CocoBoard board = CocoBoard.For(model);
        string set = $"MAME's {board.CloneSet} set";
        return LaunchRoms.Choose(
            args,
            CloneRomVariable,
            CloneRomFolder,
            dumps => LaunchRoms.Load(() => CocoRoms.Load(model, dumps), set),
            () => CocoSdkModules.BuildClone(sdk, model));
    }

    // The Disk BASIC of the clone maker's own controller, or null for Tandy's when there is none. As a cartridge's, a dump
    // is looked for whichever ROMs the machine runs; the CP 450's and Codimex's are built without one.
    private static byte[]? CloneDiskBasic(JsonObject args, CocoModel model, string sdk)
    {
        byte[]? dump = CartridgeDump(
            args,
            CloneRomVariable,
            LaunchRoms.Folders(args, CloneRomVariable, CloneRomFolder),
            dumps => CocoRoms.LoadCloneDiskBasic(model, dumps),
            DiskBasicSize,
            "The disk controller's dump");

        return dump ?? model switch
        {
            CocoModel.Cp400 => DiskBasicRom(sdk, 11, model),
            CocoModel.Cd6809 => DiskBasicRom(sdk, 10, model),
            _ => null
        };
    }
}
