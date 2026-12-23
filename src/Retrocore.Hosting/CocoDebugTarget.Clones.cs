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
    ///   <c>coco-clone-roms/extract</c>, or the folder named as the model's set in one of them. The SDK has no source
    ///   for them yet, so there is no build to fall back to.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="model">The model.</param>
    /// <returns>The ROMs and the folder they came from.</returns>
    /// <exception cref="ArgumentException">An argument is wrong, or a dump is missing or cannot be read.</exception>
    private static (CocoRoms Roms, string? Directory) CloneRoms(JsonObject args, CocoModel model)
    {
        CocoBoard board = CocoBoard.For(model);
        string set = $"MAME's {board.CloneSet} set";
        return LaunchRoms.Choose(
            args,
            CloneRomVariable,
            CloneRomFolder,
            dumps => LaunchRoms.Load(() => CocoRoms.Load(model, dumps), set),
            () => throw new MissingRomsException(
                $"The {board.Name}'s BASIC has no SDK build yet: set romDirectory or {CloneRomVariable} to the folder of {set}, "
                    + $"or put it in the cache's {CloneRomFolder}."));
    }

    // The Disk BASIC of the clone maker's own controller, or null for Tandy's when there is none or no dump of it.
    private static byte[]? CloneDiskBasic(CocoModel model, string? directory)
    {
        if (directory is null) { return null; }
        byte[]? rom = LaunchRoms.Load(() => CocoRoms.LoadCloneDiskBasic(model, directory), "the disk controller's dump");
        return rom is null || rom.Length == DiskBasicSize
            ? rom
            : throw new ArgumentException($"The disk controller's dump is {rom.Length} bytes, not {DiskBasicSize}.");
    }

    /// <summary>
    ///  Says why a clone's launch would find no ROM. Another fault, such as one of the wrong size, is still an exception.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROMs are there or the model is Tandy's.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the dump cannot be read.</exception>
    internal static string? MissingCloneRoms(JsonObject args)
    {
        CocoModel model = Model(args);
        if (CocoBoard.For(model).CloneSet is null) { return null; }
        try
        {
            CloneRoms(args, model);
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }
}
