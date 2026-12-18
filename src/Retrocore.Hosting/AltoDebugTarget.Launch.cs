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
    ///  write them), the first in drive 0, which the boot reads.
    /// </param>
    /// <returns>The target.</returns>
    /// <exception cref="ArgumentException">There are more than two images, or one is not a pack image.</exception>
    /// <remarks>
    ///  <para>
    ///   The packs are read into memory; what the machine writes to them is not saved to their files.
    ///  </para>
    /// </remarks>
    internal static AltoDebugTarget Launch(JsonObject args)
    {
        string?[] disks = args.ImagePaths("disks", "diags.dsk");
        AltoMachine machine = new();
        if (disks.Length > machine.Disk.Drives.Length)
        {
            throw new ArgumentException("The Alto has two disk drives: disks takes at most two images.");
        }

        for (int number = 0; number < disks.Length; number++)
        {
            if (disks[number] is not { } path)
            {
                continue;
            }

            path = Path.GetFullPath(path);
            byte[] image = File.ReadAllBytes(path);
            if (image.Length != DiabloPack.ImageBytes)
            {
                throw new ArgumentException(
                    $"disks[{number}], {path}, is {image.Length} bytes; a Diablo pack image is "
                        + $"{DiabloPack.ImageBytes}.");
            }

            machine.Disk.Drives[number].Pack = DiabloPack.FromImage(image);
        }

        machine.Boot();
        return new AltoDebugTarget(machine);
    }
}
