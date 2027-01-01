// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Hosting;

/// <summary>
///  Builds the ROM library's Commodore ROMs from the SDK's sources.
/// </summary>
internal static class CommodoreSdkRoms
{
    /// <summary>
    ///  Gets whether the SDK has the sources that one of them is built from: a 64's are built together.
    /// </summary>
    /// <param name="name">The name the ROM's entry has, such as <c>c64/kernal-3</c>.</param>
    /// <param name="sdk">The 64's sources' directory, or null for the SDK's own.</param>
    /// <param name="dos">The drives' sources' directory, or null for the SDK's own.</param>
    /// <returns>Whether it can be built.</returns>
    internal static bool HasSources(string name, string? sdk = null, string? dos = null)
    {
        string board = sdk ?? C64SdkModules.RomDirectory;
        string drives = dos ?? Cbm1541SdkModules.RomDirectory;
        string[] paths = name switch
        {
            "c64/characters" => [Path.Join(board, "CharacterGenerator.asm")],
            _ when name.StartsWith("c64/", StringComparison.Ordinal) =>
                [Path.Join(board, "Basic.asm"), Path.Join(board, "Kernal.asm"), Path.Join(board, "CharacterGenerator.asm")],
            _ when name.StartsWith("c1581/", StringComparison.Ordinal) => [Path.Join(drives, "Dos1581.asm")],
            _ => [Path.Join(drives, "Dos1541.asm")],
        };

        return paths.All(SdkFiles.Exists);
    }

    /// <summary>
    ///  Gets what builds the 64's, the 1541's and the 1581's ROMs.
    /// </summary>
    /// <param name="sdk">The 64's sources' directory, or null for the SDK's own.</param>
    /// <param name="dos">The drives' sources' directory, or null for the SDK's own.</param>
    /// <returns>
    ///  Builds a ROM by the name its entry has, such as <c>c64/kernal-3</c>: what is after the dash is its revision.
    /// </returns>
    internal static Func<string, byte[]> Builder(string? sdk = null, string? dos = null)
    {
        Dictionary<int, C64Roms> boards = [];
        Dictionary<int, Cbm1541Roms> drives = [];
        return Build;

        byte[] Build(string name)
        {
            int dash = name.IndexOf('-');
            string socket = dash < 0 ? name : name[..dash];
            int? revision = dash < 0 ? null : int.Parse(name.AsSpan(dash + 1), CultureInfo.InvariantCulture);
            return socket switch
            {
                // BASIC's chip and the 1541's lower one are the same in every revision.
                "c64/basic" => Board(revision ?? boards.Keys.FirstOrDefault(3)).Basic.ToArray(),
                "c64/kernal" => Board(revision ?? 3).Kernal.ToArray(),
                "c64/characters" => C64SdkModules.AssembleCharacters(sdk ?? C64SdkModules.RomDirectory),
                "c1541/c000" => Drive(revision ?? drives.Keys.FirstOrDefault(6)).Low.ToArray(),
                "c1541/e000" => Drive(revision ?? 6).High.ToArray(),
                "c1581/dos" => Cbm1581Drives.BuildRoms(revision ?? 2, dos).Rom.ToArray(),
                _ => throw new InvalidDataException($"The SDK builds no ROM named {name}."),
            };
        }

        C64Roms Board(int revision)
        {
            if (!boards.TryGetValue(revision, out C64Roms? board))
            {
                boards[revision] = board = C64SdkModules.BuildRoms(revision, sdk);
            }

            return board;
        }

        Cbm1541Roms Drive(int revision)
        {
            if (!drives.TryGetValue(revision, out Cbm1541Roms? drive))
            {
                drives[revision] = drive = Cbm1541SdkModules.BuildRoms("1541", revision, dos);
            }

            return drive;
        }
    }
}
