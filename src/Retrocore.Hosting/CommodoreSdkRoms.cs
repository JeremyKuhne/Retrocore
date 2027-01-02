// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Hosting;

/// <summary>
///  Builds the ROM library's Commodore ROMs from the SDK's sources.
/// </summary>
internal static class CommodoreSdkRoms
{
    private static readonly string[] s_hardware = ["c64", "vic20", "c128", "c1540", "c1541", "c1571", "c1581"];

    private static readonly string[] s_c128Board = ["Basic7.asm", "MachineLanguageMonitor.asm", "ScreenEditor.asm", "Z80Bios.asm", "Kernal.asm"];

    /// <summary>
    ///  Gets whether a ROM is one of these.
    /// </summary>
    /// <param name="name">The name the ROM's entry has, such as <c>c64/kernal-3</c>.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Has(string name) => name.IndexOf('/') is > 0 and int slash && s_hardware.Contains(name[..slash]);

    /// <summary>
    ///  Gets whether the SDK has the sources that one of them is built from: a machine's are built together, but for its
    ///  characters.
    /// </summary>
    /// <param name="name">The name the ROM's entry has, such as <c>c64/kernal-3</c>.</param>
    /// <param name="sources">Where they are, or null for the SDK's own.</param>
    /// <returns>Whether it can be built.</returns>
    internal static bool HasSources(string name, CommodoreSources? sources = null)
    {
        sources ??= new();
        string hardware = name[..name.IndexOf('/')];
        (string directory, string[] files) = (hardware, name) switch
        {
            (_, "c128/c64") => (sources.C64, ["Basic.asm", "Kernal.asm", "CharacterGenerator.asm"]),
            (_, "c64/characters") => (sources.C64, ["CharacterGenerator.asm"]),
            (_, "vic20/characters") => (sources.Vic20, ["CharacterGenerator.asm"]),
            (_, "c128/characters") => (sources.C128, ["CharacterGenerator.asm"]),
            ("c64", _) => (sources.C64, ["Basic.asm", "Kernal.asm", "CharacterGenerator.asm"]),
            ("vic20", _) => (sources.Vic20, ["Basic.asm", "Kernal.asm", "CharacterGenerator.asm"]),
            ("c128", _) => (sources.C128, s_c128Board),
            ("c1571", _) => (sources.Drives, ["Dos1571.asm"]),
            ("c1581", _) => (sources.Drives, ["Dos1581.asm"]),
            _ => (sources.Drives, (string[])["Dos1541.asm"]),
        };

        return files.All(file => SdkFiles.Exists(Path.Join(directory, file)));
    }

    /// <summary>
    ///  Gets what builds them.
    /// </summary>
    /// <param name="given">Where the sources are, or null for the SDK's own.</param>
    /// <returns>
    ///  Builds a ROM by the name its entry has, such as <c>c64/kernal-3</c>: what is after the last dash is its revision, or
    ///  on the 128 its year.
    /// </returns>
    internal static Func<string, byte[]> Builder(CommodoreSources? given = null)
    {
        CommodoreSources sources = given ?? new();
        Dictionary<int, C64Roms> sixtyFours = [];
        Dictionary<int, Vic20Roms> vics = [];
        Dictionary<int, C128ProgramRoms> boards = [];
        Dictionary<int, Cbm1541Roms> drives = [];
        return Build;

        byte[] Build(string name)
        {
            int dash = name.LastIndexOf('-');
            bool isRevised = int.TryParse(name.AsSpan(dash + 1), NumberStyles.None, CultureInfo.InvariantCulture, out int revision) && dash > 0;
            return (isRevised ? name[..dash] : name) switch
            {
                // A chip that is the same in every revision comes from one that is built already.
                "c64/basic" => SixtyFour(sixtyFours.Keys.FirstOrDefault(3)).Basic.ToArray(),
                "c64/kernal" => SixtyFour(revision).Kernal.ToArray(),
                "c64/characters" => C64SdkModules.AssembleCharacters(sources.C64),
                "vic20/basic" => Vic(vics.Keys.FirstOrDefault(6)).Basic.ToArray(),
                "vic20/kernal" => Vic(revision).Kernal.ToArray(),
                "vic20/characters" => Vic20SdkModules.AssembleCharacters(sources.Vic20).Sections[0].Bytes.ToArray(),
                "c128/basic-low" => Board(revision).BasicLow,
                "c128/basic-high" => Board(revision).BasicHigh,
                "c128/kernal" => Board(revision).Kernal,
                "c128/characters" => C128SdkModules.AssembleCharacters(sources.C128),
                "c128/c64" => [.. SixtyFour(3).Basic, .. SixtyFour(3).Kernal],
                "c1540/e000" => Drive(Cbm1541SdkModules.Revision1540).High.ToArray(),
                "c1541/c000" => Drive(drives.Keys.FirstOrDefault(6)).Low.ToArray(),
                "c1541/e000" => Drive(revision).High.ToArray(),
                "c1571/dos" => C128SdkModules.BuildDriveRoms(revision, sources.Drives).Rom.ToArray(),
                "c1581/dos" => Cbm1581Drives.BuildRoms(revision, sources.Drives).Rom.ToArray(),
                _ => throw new InvalidDataException($"The SDK builds no ROM named {name}."),
            };
        }

        C64Roms SixtyFour(int revision) => Once(sixtyFours, revision, () => C64SdkModules.BuildRoms(revision, sources.C64));

        // The kernal's revision is 6 for NTSC, and 7 for PAL.
        Vic20Roms Vic(int revision) => Once(
            vics,
            revision,
            () => Vic20SdkModules.BuildRoms(revision == 7 ? VicVideoStandard.Pal : VicVideoStandard.Ntsc, sources.Vic20));

        C128ProgramRoms Board(int year) => Once(boards, year, () => C128SdkModules.BuildBoard(year, sources.C128));

        Cbm1541Roms Drive(int revision) => Once(
            drives,
            revision,
            () => revision == Cbm1541SdkModules.Revision1540
                ? Cbm1541SdkModules.BuildRoms("1540", directory: sources.Drives)
                : Cbm1541SdkModules.BuildRoms("1541", revision, sources.Drives));

        static TRoms Once<TRoms>(Dictionary<int, TRoms> built, int revision, Func<TRoms> build)
        {
            if (!built.TryGetValue(revision, out TRoms? roms)) { built[revision] = roms = build(); }
            return roms;
        }
    }
}
