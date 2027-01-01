// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug;

// The symbol files of the IBM PC's, PC XT's, PC AT's and PCjr's ROMs, of their cards', and of the Tandy 1000's and 1000 SX's.
internal static partial class SymbolsCommand
{
    private static void WritePc(string folder)
    {
        string roms = PcSdkModules.SourceDirectory(directory: null);
        SymbolFileWriter writer = new(folder, roms);
        WriteRom(
            writer,
            "PcBios",
            variants => $"IBM PC's BIOS of {string.Join(" and ", variants.Select(DateOf))}",
            [.. from version in (int[])[3, 2, 1] select ($"Pc{version}", PcSdkModules.AssembleBios(roms, version))]);

        WriteRom(
            writer,
            "PcBios",
            variants => $"IBM PC XT's BIOS of {string.Join(" and ", variants.Select(DateOf))}",
            [("Xt2", PcSdkModules.AssembleBios(roms, PcSdkModules.XtBios)), ("Xt1", PcSdkModules.AssembleBios(roms, 4))]);

        WriteRom(
            writer,
            "CassetteBasic",
            variants => $"Cassette BASIC C1.{variants[0][^2..]}",
            [
                ("BasicC110", PcSdkModules.AssembleBasic(roms)),
                ("BasicC120", PcSdkModules.AssembleBasic(roms, PcSdkModules.PcjrBasic)),
                ("BasicC100", PcSdkModules.AssembleBasic(roms, 1))
            ]);

        WriteRom(writer, "EgaBios", _ => "Enhanced Graphics Adapter's BIOS", [("PcCard", PcSdkModules.AssembleEgaBios(roms))]);
        WriteRom(writer, "VgaBios", _ => "PS/2 Display Adapter's BIOS", [("PcCard", PcSdkModules.AssembleVgaBios(roms))]);
        WriteRom(writer, "HardDiskBios", _ => "hard disk card's BIOS", [("PcCard", PcSdkModules.AssembleHardDisk(roms))]);
        WriteRom(
            writer,
            "FixedDiskBios",
            _ => "IBM Fixed Disk Adapter's BIOS",
            [("PcCard", PcSdkModules.AssembleFixedDisk(roms))]);

        WriteRom(
            writer,
            "FixedDiskBios1985",
            _ => "IBM Fixed Disk Adapter's BIOS of 1985",
            [("PcCard", PcSdkModules.AssembleFixedDisk1985(roms))]);

        // These have Cassette BASIC in them, which has files of its own.
        SymbolFileWriter around = new(folder, roms) { HasGaps = true, OtherGaps = [PcSdkModules.BasicAddresses] };
        WriteRom(
            around,
            "AtBios",
            variants => $"PC AT's BIOS of {string.Join(" and ", variants.Select(DateOf))}",
            [.. from version in (int[])[3, 2, 1] select ($"At{version}", PcSdkModules.AssembleAtBios(roms, version))]);

        WriteRom(
            around,
            "AtBios",
            _ => "PC AT's BIOS of November 15, 1985 for a clone of any speed",
            [("AtClone", PcSdkModules.AssembleAtBios(roms, anySpeed: true))]);

        WriteRom(
            around,
            "XtBios",
            variants => $"IBM PC XT's BIOS of {string.Join(" and ", variants.Select(DateOf))}",
            [("Xt4", PcSdkModules.AssembleXtBios1986(roms)), ("Xt3", PcSdkModules.AssembleXtBios1986(roms, 1))]);

        WriteRom(around, "PcjrBios", _ => "IBM PCjr's BIOS", [("Pcjr", PcSdkModules.AssemblePcjrBios(roms))]);

        static string DateOf(string variant) => variant switch
        {
            "Pc1" => "April 24, 1981",
            "Pc2" => "October 19, 1981",
            "Pc3" => "October 27, 1982",
            "Xt1" => "August 16, 1982",
            "Xt2" => "November 8, 1982",
            "Xt3" => "January 10, 1986",
            "Xt4" => "May 9, 1986",
            "At1" => "January 10, 1984",
            "At2" => "June 10, 1985",
            _ => "November 15, 1985"
        };
    }

    private static void WriteTandy1000(string folder)
    {
        string roms = Tandy1000SdkModules.SourceDirectory(directory: null);
        WriteRom(
            new(folder, roms),
            "Tandy1000Bios",
            variants => $"{string.Join(" and ", variants.Select(variant => variant == "Tandy1000" ? "Tandy 1000" : "Tandy 1000 SX"))}'s BIOS",
            [
                ("Tandy1000", Tandy1000SdkModules.AssembleBios(roms, 1)),
                ("Tandy1000Sx", Tandy1000SdkModules.AssembleBios(roms, 2))
            ]);
    }

    // Writes the files of a part whose source builds the whole of it.
    private static void WriteRom(
        SymbolFileWriter writer,
        string part,
        Func<string[], string> title,
        (string, AssemblyResult Result)[] versions)
    {
        AssemblySection section = versions[0].Result.Sections[0];

        // A constant can have an address in the ROM without being a place of it, as the end of another model's ROM.
        writer.WriteVersions(part, title, versions, section.Origin, section.Bytes.Length, banked: true);
    }
}
