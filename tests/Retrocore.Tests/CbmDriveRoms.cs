// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Tests;

/// <summary>
///  The 1541's and 1540's ROMs for the machines' disk tests: MAME's set when it is there, else the SDK's
///  byte-identical build of the chips (<see cref="Cbm1541SdkModules"/>, whose digests <c>Dos1541SourceTests</c> pin).
/// </summary>
internal static class CbmDriveRoms
{
    private static readonly ConcurrentDictionary<string, Cbm1541Roms> s_sdkRoms = new();

    /// <summary>
    ///  Gets a drive's ROMs.
    /// </summary>
    /// <param name="directory">The folder of MAME's <c>c1541</c> or <c>c1540</c> set.</param>
    /// <param name="model">The drive, <c>1541</c> (its -06 DOS) or <c>1540</c>.</param>
    /// <returns>The ROMs, which nothing writes.</returns>
    internal static Cbm1541Roms Load(string directory, string model = "1541")
    {
        string[] chips = model == "1540" ? ["325302-01.uab4", "325303-01.uab5"] : ["325302-01.uab4", "901229-06 aa.uab5"];
        if (chips.All(chip => File.Exists(Path.Join(directory, chip))))
        {
            return model == "1540"
                ? Cbm1541Roms.Load1540FromDirectory(directory)
                : Cbm1541Roms.Load1541FromDirectory(directory);
        }

        return s_sdkRoms.GetOrAdd(model, static drive => Cbm1541SdkModules.BuildRoms(drive));
    }
}
