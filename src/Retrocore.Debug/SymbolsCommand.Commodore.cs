// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;

namespace Retrocore.Debug;

// The symbol files of the Commodore machines' ROMs and their drives', in folders laid out as the sources are.
internal static partial class SymbolsCommand
{
    private const int MemoryEnd = 0x10000;

    private static void WriteCommodore(string folder)
    {
        string roms = Path.Join(SdkModules.RomDirectory, "Commodore");
        WriteC64(Writer("C64"), Path.Join(roms, "C64"));
        WriteVic20(Writer("Vic20"), Path.Join(roms, "Vic20"));
        WritePet(Writer(""), roms);
        WriteC128(Writer("C128"), Path.Join(roms, "C128"));
        WriteSerialDrives(Writer("Serial"), Path.Join(roms, "Serial"));
        WriteIeee488Drives(Writer("Ieee488"), Path.Join(roms, "Ieee488"));

        SymbolFileWriter Writer(string machine)
        {
            string symbols = Path.Join(folder, machine, "Symbols");
            Directory.CreateDirectory(symbols);
            return new(symbols, roms)
            {
                HasLineComments = true,
                Shared = ["PetEquates.asm"],
                Include = ("PetEquates.asm", "../PetEquates.asm"),

                // Where BASIC starts its stacks, for the debugger.
                Keep = ["STACK_END", "STKEND", "STKBOT"],

                // Locations in the routines' documents that no instruction addresses by these names.
                Historical = machine switch
                {
                    "C128" => ["COSVAL", "FAC", "XCENTR", "XCORD2", "YCENTR", "YCORD2", "YDEST", "ZERO"],
                    "Serial" => ["ACCUM", "CHNRDY", "HDRS", "RECH", "RECL", "RS"],
                    _ => []
                }
            };
        }
    }

    private static void WriteC64(SymbolFileWriter writer, string folder)
    {
        int[] revisions = [3, 2, 1];

        // The third revision's BASIC ends where the second's does, and the first's sooner.
        foreach (var same in revisions.GroupBy(C64SdkModules.BasicEnd))
        {
            writer.WriteVersions(
                "Basic",
                variants => $"Commodore 64's BASIC, with the kernal {Chips(variants)}",
                [.. same.Select(revision => ($"C64R{revision}", C64SdkModules.AssembleBasic(folder, revision)))],
                C64SdkModules.BasicOrigin,
                same.Key - C64SdkModules.BasicOrigin);

            writer.WriteVersions(
                "Kernal",
                variants => $"Commodore 64's kernal, {Chips(variants)}",
                [.. same.Select(revision => ($"C64R{revision}", C64SdkModules.AssembleKernal(folder, revision)))],
                same.Key,
                MemoryEnd - same.Key);
        }

        static string Chips(string[] variants) => string.Join(" and ", variants.Select(variant => $"901227-0{variant[^1]}"));
    }

    private static void WriteVic20(SymbolFileWriter writer, string folder)
    {
        VicVideoStandard[] standards = [VicVideoStandard.Ntsc, VicVideoStandard.Pal];
        Write("Basic", "BASIC", Vic20SdkModules.AssembleBasic, Vic20SdkModules.BasicOrigin, Vic20SdkModules.KernalOrigin);
        Write("Kernal", "kernal", Vic20SdkModules.AssembleKernal, Vic20SdkModules.KernalOrigin, MemoryEnd);

        void Write(string part, string title, Func<string, VicVideoStandard, AssemblyResult> assemble, int origin, int end) => writer.WriteVersions(
            part,
            variants => $"VIC-20's {title}, {string.Join(" and ", variants.Select(variant => variant[5..].ToUpperInvariant()))}",
            [.. standards.Select(standard => ($"Vic20{standard}", assemble(folder, standard)))],
            origin,
            end - origin);
    }

    private static void WritePet(SymbolFileWriter writer, string folder)
    {
        foreach (PetModel model in (PetModel[])[PetModel.Pet2001, PetModel.Pet2001Basic2, PetModel.Pet4032])
        {
            int version = PetSdkModules.Version(model);
            string variant = $"Pet{version}";
            bool[] originals = version == 2 ? [false] : [false, true];

            // BASIC 1 and 2 end in the editor's chip, where BASIC 1 has a patch after the editor's own code too.
            int editor = PetSdkModules.EditorStart(model);
            int basicEnd = version == 1 ? PetSdkModules.Basic1PatchEnd : editor;

            writer.WriteVersions(
                $"Basic{version}",
                variants => $"PET's BASIC {version}{(variants is [var only] && originals.Length > 1 ? only.EndsWith("Original", StringComparison.Ordinal) ? ", the original" : ", revised" : "")}",
                [.. originals.Select(original => (original ? $"{variant}Original" : variant, PetSdkModules.AssembleBasic(folder, model, original)))],
                PetSdkModules.BasicOrigin(model),
                basicEnd - PetSdkModules.BasicOrigin(model));

            PetModel[] models = version == 4 ? [model, PetModel.Pet4032Business] : [model];
            writer.WriteVersions(
                $"Editor{version}",
                variants => $"PET's screen editor of BASIC {version}{(variants is ["Pet4Business"] ? ", for the business keyboard" : "")}",
                [.. models.Select(each => (each == PetModel.Pet4032Business ? $"{variant}Business" : variant, PetSdkModules.AssembleEditor(folder, each)))],
                editor,
                PetSdkModules.EditorOrigin + PetSdkModules.EditorSize - editor);

            writer.Write(
                $"PET's kernal of BASIC {version}",
                PetSdkModules.AssembleKernal(folder, model),
                PetSdkModules.KernalOrigin,
                PetSdkModules.KernalSize,
                $"Kernal{version}.{variant}.asm");
        }
    }

    private static void WriteC128(SymbolFileWriter writer, string folder)
    {
        (string Variant, int Basic, int Kernal)[] years = [("C128Year1986", 4, 5), ("C128Year1985", 2, 3)];
        Write("Basic7", "BASIC 7.0", year => C128SdkModules.AssembleBasicSource(folder, year.Basic), C128SdkModules.BasicOrigin, C128SdkModules.BasicSize);
        Write("MachineLanguageMonitor", "monitor", year => C128SdkModules.AssembleMonitorSource(folder, year.Basic), C128SdkModules.MonitorOrigin, C128SdkModules.MonitorSize);
        Write("ScreenEditor", "screen editor", year => C128SdkModules.AssembleScreenEditorSource(folder, year.Kernal), C128SdkModules.ScreenEditorOrigin, C128SdkModules.ScreenEditorSize);
        Write("Kernal", "kernal", year => C128SdkModules.AssembleKernalSource(folder, year.Kernal), C128SdkModules.KernalOrigin, C128SdkModules.KernalSize);

        // Its equates in $0000-$0FFF are of the RAM that its 8502 code uses, and no places in it.
        writer.Write(
            "Commodore 128's Z80 BIOS",
            C128SdkModules.AssembleZ80BiosSource(folder),
            origin: 0,
            C128SdkModules.Z80BiosSize,
            "Z80Bios.C128Year1986.asm",
            banked: true);

        void Write(string part, string title, Func<(string Variant, int Basic, int Kernal), AssemblyResult> assemble, int origin, int size) => writer.WriteVersions(
            part,
            variants => $"Commodore 128's {title}, {string.Join(" and ", variants.Select(variant => variant[^4..]))}",
            [.. years.Select(year => (year.Variant, assemble(year)))],
            origin,
            size);
    }

    // The newest DOS of each drive.
    private static void WriteSerialDrives(SymbolFileWriter writer, string folder)
    {
        int size = 2 * Cbm1541SdkModules.ChipSize;
        writer.Write("1541's DOS, 901229-06", Cbm1541SdkModules.Assemble(folder, 6), Cbm1541SdkModules.Origin, size, "Dos1541.Cbm1541.asm");
        writer.Write(
            "1540's DOS, 325303-01",
            Cbm1541SdkModules.Assemble(folder, Cbm1541SdkModules.Revision1540),
            Cbm1541SdkModules.Origin,
            size,
            "Dos1541.Cbm1540.asm");

        writer.Write("1571's DOS, 310654-05", C128SdkModules.AssembleDosSource(folder, 5), C128SdkModules.DosOrigin, C128SdkModules.DosSize, "Dos1571.Cbm1571.asm");
        writer.Write("1581's DOS, 318045-02", Cbm1581Drives.AssembleDos(folder, 2), Cbm1581Drives.Origin, Cbm1581Drives.Size, "Dos1581.Cbm1581.asm");
    }

    private static void WriteIeee488Drives(SymbolFileWriter writer, string folder)
    {
        writer.Write("4040's DOS 2, revision 2", Cbm4040SdkModules.AssembleDos(folder, 2), Cbm4040SdkModules.DosOrigin, Cbm4040SdkModules.DosSize, "Dos4040.Cbm4040.asm");
        writer.Write("2040's DOS 1", Cbm4040SdkModules.AssembleDos12(folder), Cbm4040SdkModules.Dos12Origin, Cbm4040SdkModules.Dos12Size, "Dos2040.Cbm2040.asm");
        foreach (int model in (int[])[4040, 2040])
        {
            writer.Write(
                $"{model}'s disk controller",
                Cbm4040SdkModules.AssembleController(folder, model),
                Cbm4040SdkModules.ControllerOrigin,
                Cbm4040SdkModules.ControllerSize,
                $"Controller.Cbm{model}.asm");
        }
    }
}
