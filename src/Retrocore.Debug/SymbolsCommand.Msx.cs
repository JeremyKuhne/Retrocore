// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Msx;

namespace Retrocore.Debug;

// The symbol files of the ColecoVision's and the Adam's ROMs, and of the MSX computers'.
internal static partial class SymbolsCommand
{
    // The 6801s' registers and RAM, and what the drives have on their buses. As the Adam's ROMs name locations in capitals,
    // and many are only put in a register, these are told from numbers by name, as their addresses are small.
    private static readonly string[] s_firmwareLocations =
    [
        "P1DDR", "P2DDR", "P3DDR", "P4DDR", "P2DATA", "P3DATA", "RMCR", "RAM_START", "RAM_END", "STACK_TOP", "INIT_PCB_ADDR",
        "MODIFIERS", "PRESSED_ROWS", "RELEASED_ROWS", "KEY_IMAGE", "KEY_BUFFER", "TEXT_BUFFER", "RECEIVE_BUFFER", "FDC_STATUS", "FDC_COMMAND", "FDC_TRACK",
        "FDC_SECTOR", "FDC_DATA", "BLOCK_BUFFER", "BUFFER_READ", "DATA_TO_RAM", "RAM_TO_DATA"
    ];

    // The MSX's sources name most locations in PascalCase. These are in capitals, as constants are.
    private static readonly string[] s_msxLocations =
    [
        "CARTRIDGE_SONGS", "BASIC_PLAY_RETURN", "SUB_ROM_KANA_KEY", "DISK_REGISTERS", "BOOT_CODE", "BOOT_NAME", "BOOT_SECTOR", "BOOT_STACK", "START_STACK",
        "FIND_TAPE_FILE", "DISK_MOTORS_OFF", "BASIC_STORAGE", "BASIC_VOICES", "BASIC_EVENTS", "TRANSFER_ENTRY", "CHANGED_ENTRY",
        "TABLE_ENTRY", "CHOICES_ENTRY", "FORMAT_ENTRY", "KERNEL_IMAGE", "KERNEL_WINDOW", "OLD_START", "HEAP_TOP"
    ];

    // Values that the documents of routines in other files give the meaning of.
    private static readonly string[] s_msxValues =
    [
        "ROMAJI_SECOND", "SEARCH_DIFFERS", "SEARCH_END", "SEARCH_ENTRY", "SEARCH_ENTRY_LENGTH", "SEARCH_FOUND", "SEARCH_LENGTH",
        "SEARCH_START", "Midb::CARTRIDGE_SIZE"
    ];

    private static void WriteColeco(string folder)
    {
        string roms = ColecoSdkModules.RomDirectory;

        // The PAL OS7 has the same names.
        string os7 = Path.Join(roms, ColecoSdkModules.Os7Source);
        Write(
            "ColecoVision's OS7",
            "Os7.ColecoRom.asm",
            [ColecoSdkModules.AssembleOs7(os7), ColecoSdkModules.AssembleOs7(os7, pal: true)],
            origin: 0,
            ColecoRoms.Os7Size,
            (0x7000, 0x8024));

        Adam("EOS", ColecoSdkModules.EosSource, ColecoSdkModules.AssembleEos, ColecoSdkModules.EosOrigin, ColecoSdkModules.EosSize, (0xC800, 0xFEFF));
        Adam(
            "SmartWriter",
            ColecoSdkModules.SmartWriterSource,
            ColecoSdkModules.AssembleSmartWriter,
            origin: 0,
            ColecoSdkModules.SmartWriterImageSize,
            (0x6000, 0x6000),
            (0x8000, 0xFEFF));

        Firmware("ADAMnet master 6801's firmware", ColecoSdkModules.MasterSource, ColecoSdkModules.AssembleMaster);
        Firmware("keyboard 6801's firmware", ColecoSdkModules.KeyboardSource, ColecoSdkModules.AssembleKeyboard);
        Firmware("printer 6801's firmware", ColecoSdkModules.PrinterSource, ColecoSdkModules.AssemblePrinter);
        Firmware("Data Pack drives' 6801's firmware", ColecoSdkModules.DataPackSource, ColecoSdkModules.AssembleDataPack);
        Adam(
            "disk drive 6801's firmware",
            ColecoSdkModules.DiskSource,
            ColecoSdkModules.AssembleDisk,
            ColecoSdkModules.DiskFirmwareOrigin,
            AdamRoms.DiskSize);

        void Firmware(string title, string source, Func<string, AssemblyResult> assemble) =>
            Adam(title, source, assemble, ColecoSdkModules.FirmwareOrigin, AdamRoms.MicrocontrollerSize);

        void Adam(
            string title,
            string source,
            Func<string, AssemblyResult> assemble,
            int origin,
            int size,
            params (int First, int Last)[] ram) => Write(
            $"Adam's {title}",
            $"{Path.GetFileNameWithoutExtension(source)}.AdamRom.asm",
            [assemble(Path.Join(roms, source))],
            origin,
            size,
            ram);

        void Write(
            string title,
            string file,
            AssemblyResult[] versions,
            int origin,
            int size,
            params (int First, int Last)[] ram) => new SymbolFileWriter(folder, roms)
            {
                Historical = ram.Length == 0 ? s_firmwareLocations : Locations(versions, ram)
            }.Write(title, versions[0], origin, size, file, versions[1..], banked: true);
    }

    private static void WriteMsx(string folder)
    {
        string roms = MsxSdkModules.RomDirectory;
        (string Variant, string Name, MsxModel Model, bool Pal)[] computers =
        [
            ("MsxSvi728", "SVI-728", MsxModel.Svi728, false),
            ("MsxCx5mu", "CX5MU", MsxModel.Cx5m, false),
            ("MsxCx5m", "CX5M", MsxModel.Cx5m, true),
            ("MsxNms8250", "NMS 8250", MsxModel.Nms8250, false),
            ("MsxFsA1wx", "FS-A1WX", MsxModel.FsA1wx, false),
            ("MsxFsA1st", "FS-A1ST", MsxModel.FsA1st, false)
        ];

        Write("BIOS and BASIC", MsxSdkModules.Source, 0, origin: 0, MsxRoms.BiosSize, (path, model, pal) => MsxSdkModules.Assemble(path, model, pal));
        Write(
            "extension ROM",
            MsxSdkModules.ExtensionSource,
            3,
            origin: 0,
            MsxRoms.SubRomSize,
            (path, model, _) => MsxSdkModules.AssembleExtensionRom(path, model));

        Write(
            "Kanji driver",
            MsxSdkModules.KanjiDriverSource,
            4,
            origin: 0x4000,
            MsxRoms.KanjiDriverSize,
            (path, model, _) => MsxSdkModules.AssembleKanjiDriver(path, model));

        Write(
            "FM music",
            MsxSdkModules.MusicSource,
            4,
            origin: 0x4000,
            MsxRoms.MusicSize,
            (path, model, _) => MsxSdkModules.AssembleMusic(path, model));

        // The CX5Ms have the SVI-728's disk interface.
        Write(
            "disk interface's ROM",
            MsxSdkModules.DiskSource,
            0,
            origin: 0x4000,
            MsxDiskInterface.RomSize,
            (path, model, _) => MsxSdkModules.AssembleDiskRom(path, model));

        SymbolFileWriter writer = new(folder, roms)
        {
            Historical = s_msxLocations,
            Keep = s_msxValues
        };

        writer.Write(
            "CX5M's FM unit's program",
            MsxSdkModules.AssembleFmUnit(Path.Join(roms, MsxSdkModules.FmUnitSource)),
            origin: 0,
            MsxFmUnit.LargeRomSize,
            "FmUnit.MsxCx5m.asm",
            banked: true);

        AssemblyResult dos2 = MsxSdkModules.AssembleDos2(Path.Join(roms, MsxSdkModules.Dos2Source));
        writer.Write(
            "FS-A1ST's MSX-DOS2",
            dos2,
            origin: 0x4000,
            dos2.Sections[0].Bytes.Length,
            "MsxDos2.MsxFsA1st.asm",
            banked: true);

        void Write(string title, string source, int first, int origin, int size, Func<string, MsxModel, bool, AssemblyResult> assemble) =>
            new SymbolFileWriter(folder, roms)
            {
                Historical = s_msxLocations,
                Keep = s_msxValues
            }.WriteVersions(
                Path.GetFileNameWithoutExtension(source),
                variants => $"{Array.Find(computers, computer => computer.Variant == variants[0]).Name}'s {title}",
                [
                    .. computers[first..].Select(computer =>
                        (computer.Variant, assemble(Path.Join(roms, source), computer.Model, computer.Pal)))
                ],
                origin,
                size,
                banked: true);
    }
}
