// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class AltoDebugTarget
{
    /// <summary>
    ///  Launches the Alto: an Alto II XM, its microcode built from the SDK's ROM0 source, with the launch's disk packs
    ///  in its drives, booted as the boot button boots it.
    /// </summary>
    /// <param name="args">
    ///  The launch: <c>disks</c>, up to two Diablo pack images (Alto <c>.dsk</c> files, as ContrAlto and Salto
    ///  write them), the first in drive 0, which the boot reads; and <c>diabloModel</c>, the Diablo drives' model:
    ///  <c>31</c>, two drives, or <c>44</c>, one drive whose removable pack is drive 0 and fixed pack drive 1. Without
    ///  it, or with <c>auto</c>, the drives are the model the images are for, 31 when there are none.
    /// </param>
    /// <returns>The target.</returns>
    /// <exception cref="ArgumentException">
    ///  There are more than two images, one is not a pack image or is the other model's, or <c>diabloModel</c> names no
    ///  model.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   What the machine writes to a pack stays in memory until a save (the Drives view's Save) writes it back to its
    ///   file.
    ///  </para>
    /// </remarks>
    internal static AltoDebugTarget Launch(JsonObject args)
    {
        string?[] disks = args.ImagePaths("disks", "diags.dsk");
        AltoMachine machine = new(diskModel: DiskModel(args, disks));
        if (disks.Length > machine.Disk.Drives.Length)
        {
            throw new ArgumentException("The Alto has two disk drives: disks takes at most two images.");
        }

        AltoDebugTarget target = new(machine);
        for (int number = 0; number < disks.Length; number++)
        {
            if (disks[number] is { } path)
            {
                try
                {
                    Insert(machine.Disk.Drives[number], path);
                }
                catch (ArgumentException e)
                {
                    throw new ArgumentException($"disks[{number}]: {e.Message}", e);
                }
            }
        }

        machine.Boot();
        return target;
    }

    // The drives' model: the launch's, or a Model 44 when an image is one of its packs.
    private static DiabloModel DiskModel(JsonObject args, string?[] disks) => args.String("diabloModel") switch
    {
        "31" => DiabloModel.Model31,
        "44" => DiabloModel.Model44,
        null or "auto" => disks.Any(disk => disk is not null && IsModel44(disk)) ? DiabloModel.Model44 : DiabloModel.Model31,
        { } other => throw new ArgumentException($"diabloModel is \"auto\", \"31\" or \"44\", not \"{other}\".")
    };

    private static bool IsModel44(string path)
    {
        FileInfo file = new(path);
        return file.Exists && DiabloModel.ForImage(file.Length) == DiabloModel.Model44;
    }
}
