// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The symbol files of the Atari 8-bit computers' ROMs and of their disk drives' firmware.
internal static partial class SymbolsCommand
{
    // The sums, times, dividers and the line number that the sources write in four hex digits, as they do an address.
    private static readonly string[] s_atariNumbers =
    [
        "CASSETTE_READ_WAIT", "CASSETTE_WRITE_LEADER", "CHECKSUM_E000", "IMMEDIATE_LINE", "ROM_1_SUM", "ROM_2_SUM",
        "SIO_BUS_DIVIDER", "SIO_CASSETTE_DIVIDER"
    ];

    private static void WriteAtari(string folder)
    {
        string roms = AtariSdkModules.SdkDirectory(directory: null);
        (string Variant, AssemblyResult Result)[] os =
        [
            .. from build in ((string, int)[])
               [
                   ("AtariA", AtariSdkModules.OsRevisionA),
                   ("AtariB", AtariSdkModules.OsRevisionB),
                   ("AtariPal", AtariSdkModules.OsPal)
               ]
               select (build.Item1, AtariSdkModules.AssembleOs(roms, build.Item2))
        ];

        (string Variant, AssemblyResult Result)[] xl =
        [
            .. from version in (int[])
               [
                   AtariSdkModules.Os600XL,
                   AtariSdkModules.Os800XL,
                   AtariSdkModules.Os800XE,
                   AtariSdkModules.Os1200XLFirst,
                   AtariSdkModules.Os1200XL
               ]
               select ($"AtariXl{version}", AtariSdkModules.AssembleXlOs(roms, version))
        ];

        (string Variant, AssemblyResult Result)[] basic =
        [
            .. from build in ((string, int)[])
               [
                   ("AtariA", AtariSdkModules.BasicRevisionA),
                   ("AtariB", AtariSdkModules.BasicRevisionB),
                   ("AtariC", AtariSdkModules.BasicRevisionC)
               ]
               select (build.Item1, AtariSdkModules.AssembleBasic(roms, build.Item2))
        ];

        (string Variant, AssemblyResult Result)[] atari810 =
            [.. from revision in "BC" select ($"Atari{revision}", AtariSdkModules.Assemble810(roms, revision))];

        (string Variant, AssemblyResult Result)[] atari1050 =
            [.. from revision in "HJKL" select ($"Atari{revision}", AtariSdkModules.Assemble1050(roms, revision))];

        AssemblyResult floatingPoint = AtariSdkModules.AssembleFloatingPoint(roms);
        SymbolFileWriter writer = new(folder, roms)
        {
            Shared = ["OsEquates.asm", "ascii.inc"],
            Entries = [("OsEntries.asm", "Os"), ("FloatingPointEntries.asm", "FloatingPoint")],
            Include = ("OsEquates.asm", "../OsEquates.asm"),
            Choices = ["XL", "OS_1200XL"],

            // A device on the parallel bus covers the ROM with its own, and the last is the place of rev. A's SET_VBLANK_VECTOR.
            Elsewhere =
            [
                "PARALLEL_ID", "PARALLEL_SIO", "PARALLEL_INTERRUPT", "PARALLEL_ID_2", "PARALLEL_VECTORS",
                "PARALLEL_DEVICE_INIT", "SETVBV_REV_A"
            ],
            HasIndexBases = true,
            HasLineComments = true,
            Keep = AtariSdkModules.BasicNames,
            Historical =
            [
                .. IndexedLocations(
                    [],
                    [
                        .. from rom in ((string Variant, AssemblyResult Result)[])[.. os, .. xl, .. basic, .. atari810, .. atari1050]
                           select rom.Result,
                        floatingPoint
                    ]).Except(s_atariNumbers)
            ]
        };

        writer.WriteVersions("Os", _ => "Atari 400's and 800's OS", os, AtariSdkModules.OsOrigin, AtariSdkModules.OsSize);
        writer.WriteVersions("OsXl", _ => "Atari XL's and XE's OS", xl, AtariSdkModules.XlOsOrigin, Machines.Atari.AtariRoms.XlSize);
        writer.WriteVersions("AtariBasic", _ => "Atari BASIC", basic, AtariSdkModules.BasicOrigin, AtariSdkModules.BasicSize);
        writer.Write(
            "Atari 400's and 800's floating point package",
            floatingPoint,
            AtariSdkModules.FloatingPointOrigin,
            AtariSdkModules.FloatingPointSize,
            "FloatingPoint.AtariA.asm");

        writer.WriteVersions(
            "Atari810",
            _ => "Atari 810 disk drive's firmware",
            atari810,
            AtariSdkModules.DriveOrigin,
            AtariSdkModules.DriveSize);

        writer.WriteVersions(
            "Atari1050",
            _ => "Atari 1050 disk drive's firmware",
            atari1050,
            AtariSdkModules.Drive1050Origin,
            Machines.Atari.Atari1050.RomSize);
    }
}
