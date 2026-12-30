// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the MSX's ROMs, byte-identical to them: the BIOS and MSX BASIC of all the models, the
///  CX5MU among them, the extension ROMs of the MSX2s and after, the program of the CX5M's FM unit, the SFG-05's, the
///  Kanji driver, FM music and characters of the Panasonic FS-A1WX and FS-A1ST, and MSX-DOS and Disk BASIC of the disk
///  interfaces of all the models.
/// </summary>
internal static class MsxSdkModules
{
    /// <summary>
    ///  Gets the file name of the source of the BIOS and BASIC, which includes the others.
    /// </summary>
    internal const string Source = "Msx.asm";

    /// <summary>
    ///  Gets the file name of the source of the Panasonics' Kanji driver.
    /// </summary>
    internal const string KanjiDriverSource = "KanjiDriver.asm";

    /// <summary>
    ///  Gets the file name of the source of the Panasonics' FM music.
    /// </summary>
    internal const string MusicSource = "FmMusic.asm";

    /// <summary>
    ///  Gets the file name of the source of the Panasonics' Kanji characters.
    /// </summary>
    internal const string KanjiCharactersSource = "KanjiCharacters.asm";

    /// <summary>
    ///  Gets the FM unit's source file name, which includes the others.
    /// </summary>
    internal const string FmUnitSource = "FmUnit.asm";

    /// <summary>
    ///  Gets the disk interface's source file name, which includes the others.
    /// </summary>
    internal const string DiskSource = "DiskRom.asm";

    /// <summary>
    ///  Gets the extension ROM's source file name, which includes the others.
    /// </summary>
    internal const string ExtensionSource = "ExtensionRom.asm";

    /// <summary>
    ///  Gets the file name of MSX-DOS2's source for the FS-A1ST, which includes the others.
    /// </summary>
    internal const string Dos2Source = "MsxDos2.asm";

    // A disk interface's ROM is at $4000. The FS-A1ST's shows a bank at a time there, and three of the four are MSX-DOS2's, the third its kernel's.
    private const int BankStart = 0x4000;
    private const int BankSize = 0x4000;
    private const int Dos2Banks = 3;
    private const int KernelBank = 2;

    // Each bank starts with 256 bytes that are nearly the same in all. The bank's own code follows, in the third the
    // kernel's.
    private const int BankHeader = 0x100;

    // How much of the start of the kernel tells that it is in page 0.
    private const int KernelMark = 0x40;

    // The BIOS's byte whose bit 7 is set for 50 Hz.
    private const int VersionByte = 0x2B;

    /// <summary>
    ///  Gets the SDK's MSX ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Msx");

    /// <summary>
    ///  Gets the directory that holds the MSX's source: the one given if it holds it, else its <c>Msx</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, Source)) ? directory : Path.Join(directory, "Msx");
    }

    /// <summary>
    ///  Assembles the BIOS and BASIC.
    /// </summary>
    /// <param name="path">The <c>Msx.asm</c> source.</param>
    /// <param name="model">The computer.</param>
    /// <param name="pal">Whether a CX5M is the PAL one, not the CX5MU; another model has one ROM for both.</param>
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult Assemble(string path, MsxModel model = MsxModel.Svi728, bool pal = false) =>
        AssembleSource(path, "Z80", origin: 0, MsxRoms.BiosSize, "MODEL", ModelNumber(model, pal));

    /// <summary>
    ///  Assembles the FM unit's program.
    /// </summary>
    /// <param name="path">The <c>FmUnit.asm</c> source.</param>
    /// <returns>The 32K assembly at <c>$0000</c>, byte-identical to the SFG-05's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleFmUnit(string path) =>
        AssembleSource(path, "Z80", origin: 0, MsxFmUnit.LargeRomSize);

    /// <summary>
    ///  Assembles the disk interface's ROM.
    /// </summary>
    /// <param name="path">The <c>DiskRom.asm</c> source.</param>
    /// <param name="model">
    ///  The computer: the SVI-728 and the CX5M have National's FS-CF351, and the FS-A1ST's is the last of its ROM's four
    ///  banks, which has MSX-DOS 1.
    /// </param>
    /// <returns>The 16K assembly at <c>$4000</c>, byte-identical to the interface's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDiskRom(string path, MsxModel model) =>
        AssembleSource(path, "Z80", BankStart, MsxDiskInterface.RomSize, "DRIVER", DriverNumber(model));

    /// <summary>
    ///  Assembles the FS-A1WX's or the FS-A1ST's Kanji driver.
    /// </summary>
    /// <param name="path">The <see cref="KanjiDriverSource"/>.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 32K assembly at <c>$4000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKanjiDriver(string path, MsxModel model) =>
        AssembleSource(path, "Z80", origin: 0x4000, MsxRoms.KanjiDriverSize, "MODEL", ModelNumber(model, pal: false));

    /// <summary>
    ///  Assembles the FS-A1WX's or the FS-A1ST's MSX-MUSIC ROM.
    /// </summary>
    /// <param name="path">The <see cref="MusicSource"/>.</param>
    /// <param name="model">The computer.</param>
    /// <returns>The 16K assembly at <c>$4000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMusic(string path, MsxModel model) =>
        AssembleSource(path, "Z80", origin: 0x4000, MsxRoms.MusicSize, "MODEL", ModelNumber(model, pal: false));

    /// <summary>
    ///  Assembles the Kanji ROM, which the FS-A1WX and the FS-A1ST have in common.
    /// </summary>
    /// <param name="path">The <see cref="KanjiCharactersSource"/>.</param>
    /// <returns>The 256K assembly, byte-identical to the ROM. It is data alone.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleKanjiCharacters(string path) =>
        AssembleSource(path, "I8086", origin: 0, MsxKanjiRom.Size);

    /// <summary>
    ///  Assembles the extension ROM of an MSX2 or later: the rest of its BIOS and BASIC.
    /// </summary>
    /// <param name="path">The <c>ExtensionRom.asm</c> source.</param>
    /// <param name="model">The computer: the NMS 8250, the FS-A1WX or the FS-A1ST.</param>
    /// <returns>The 16K assembly at <c>$0000</c>, byte-identical to the computer's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or the computer has no extension ROM.</exception>
    internal static AssemblyResult AssembleExtensionRom(string path, MsxModel model) =>
        AssembleSource(path, "Z80", origin: 0, MsxRoms.SubRomSize, "MODEL", ModelNumber(model, pal: false));

    /// <summary>
    ///  Builds a computer's ROMs from the SDK's sources: all but the Panasonics' built-in programs, which have no source,
    ///  and the disk interface's, of which it builds the FS-A1ST's and <see cref="BuildDiskRom"/> the others.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer, as for <see cref="Assemble"/>.</param>
    /// <param name="pal">Whether a CX5M is the PAL one.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static MsxRoms Build(string? directory, MsxModel model = MsxModel.Svi728, bool pal = false)
    {
        string folder = SourceDirectory(directory);

        // The characters take longer than all the rest together, so they are built beside it.
        Task<AssemblyResult>? kanji = model is MsxModel.FsA1wx or MsxModel.FsA1st
            ? Task.Run(() => AssembleKanjiCharacters(Path.Join(folder, KanjiCharactersSource)))
            : null;

        ReadOnlySpan<byte> bios = Bytes(Assemble(Path.Join(folder, Source), model, pal));
        if (model is MsxModel.Svi728 or MsxModel.Cx5m) { return new(bios); }

        ReadOnlySpan<byte> extension = Bytes(AssembleExtensionRom(Path.Join(folder, ExtensionSource), model));
        if (kanji is null) { return new(bios, extension); }

        ReadOnlySpan<byte> kanjiDriver = Bytes(AssembleKanjiDriver(Path.Join(folder, KanjiDriverSource), model));
        ReadOnlySpan<byte> music = Bytes(AssembleMusic(Path.Join(folder, MusicSource), model));
        if (model == MsxModel.FsA1wx)
        {
            return MsxRoms.CreateFsA1wxWithoutPrograms(
                bios,
                extension,
                kanjiDriver,
                music,
                Bytes(kanji.GetAwaiter().GetResult()));
        }

        // MSX-DOS2's three banks, then MSX-DOS 1's.
        ReadOnlySpan<byte> diskRom =
        [
            .. Bytes(AssembleDos2(Path.Join(folder, Dos2Source))),
            .. Bytes(AssembleDiskRom(Path.Join(folder, DiskSource), model))
        ];

        ReadOnlySpan<byte> characters = Bytes(kanji.GetAwaiter().GetResult());
        return MsxRoms.CreateFsA1stWithoutPrograms(bios, extension, kanjiDriver, music, diskRom, characters);

        static ReadOnlySpan<byte> Bytes(AssemblyResult result) => result.Sections[0].Bytes.Span;
    }

    /// <summary>
    ///  Builds the CX5M's FM unit with the ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The unit.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static MsxFmUnit BuildFmUnit(string? directory) =>
        new(AssembleFmUnit(Path.Join(SourceDirectory(directory), FmUnitSource)).Sections[0].Bytes.Span);

    /// <summary>
    ///  Builds a disk interface's ROM from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer, as for <see cref="AssembleDiskRom"/>, but for the FS-A1ST.</param>
    /// <returns>The 16K ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildDiskRom(string? directory, MsxModel model) =>
        AssembleDiskRom(Path.Join(SourceDirectory(directory), DiskSource), model).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Adds the disk interface's source to a session's debug information when its ROM is the one it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="model">The computer.</param>
    /// <param name="rom">The interface's ROM, of which the FS-A1ST's is 64K.</param>
    internal static void AddDiskRom(DebugInfo debug, string? directory, MsxModel model, ReadOnlySpan<byte> rom)
    {
        string source = Path.Join(SourceDirectory(directory), DiskSource);
        if (rom.Length < MsxDiskInterface.RomSize || !SdkFiles.Exists(source)) { return; }
        AssemblyResult result = AssembleDiskRom(source, model);
        if (result.Sections[0].Bytes.Span.SequenceEqual(rom[^MsxDiskInterface.RomSize..]))
        {
            // In the FS-A1ST's ROM it is the last bank, and tells itself from the others as they do: see AddDos2.
            byte mark = rom[rom.Length - MsxDiskInterface.RomSize + BankHeader - 1];
            debug.Add(new SourceMapModule(
                result,
                MsxMemoryArea.DiskInterface,
                condition: rom.Length == MsxDiskInterface.RomSize
                    ? null
                    : (memory, _) => memory.Peek(BankStart + BankHeader - 1) == mark));
        }
    }

    /// <summary>
    ///  Assembles MSX-DOS2 for the FS-A1ST's disk interface.
    /// </summary>
    /// <param name="path">The <c>MsxDos2.asm</c> source.</param>
    /// <returns>The three banks in order, byte-identical to the first 48K of the disk ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDos2(string path) => AssembleSource(path, "Z80", BankStart, Dos2Banks * BankSize);

    /// <summary>
    ///  Adds MSX-DOS2's source to a session's debug information when the disk interface's ROM has it.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="rom">The disk interface's ROM.</param>
    internal static void AddDos2(DebugInfo debug, string? directory, ReadOnlySpan<byte> rom)
    {
        const int Length = Dos2Banks * BankSize;
        string source = Path.Join(SourceDirectory(directory), Dos2Source);
        if (rom.Length <= Length || !SdkFiles.Exists(source)) { return; }
        AssemblyResult result = AssembleDos2(source);
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        if (!rom[..Length].SequenceEqual(built)) { return; }
        byte[] kernel = built.Slice((KernelBank * BankSize) + BankHeader, KernelMark).ToArray();
        string?[] scopes = [null, "SecondBank", "KernelBank"];
        for (int bank = 0; bank < Dos2Banks; bank++)
        {
            int number = bank;
            string? scope = scopes[bank];
            string[] others = [.. scopes.OfType<string>().Where(other => other != scope)];
            debug.Add(new SourceMapModule(
                result,
                area: null,
                condition: Shows,
                bank: new(bank * BankSize, BankSize, scope, others)));

            // The last of a bank's first 256 bytes is its number, and the kernel runs from a segment of RAM in page 0. Above
            // page 1 there are only the boot sectors' programs, which are the bank's wherever their bytes are. The code that
            // MSX-DOS2 moves to the top of RAM is assembled as offsets from 0, so it isn't shown there.
            bool Shows(IDebugMemory memory, uint address)
            {
                if (address >= BankStart)
                {
                    return address >= BankStart + BankSize || memory.Peek(BankStart + BankHeader - 1) == number;
                }

                if (number != KernelBank) { return false; }
                for (int index = 0; index < kernel.Length; index++)
                {
                    if (memory.Peek((uint)index) != kernel[index]) { return false; }
                }

                return true;
            }
        }
    }

    /// <summary>
    ///  Adds the sources of the computer's own ROMs to a session's debug information where the machine runs what they
    ///  assemble to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="bus">The machine's bus, with the ROMs it runs.</param>
    internal static void Add(DebugInfo debug, string? directory, MsxBus bus)
    {
        string folder = SourceDirectory(directory);
        MsxModel model = bus.Model;
        bool pal = (bus.Bios[VersionByte] & 0x80) != 0;
        Add(debug, folder, Source, source => Assemble(source, model, pal), bus.Bios, MsxMemoryArea.Rom);
        if (!bus.SubRom.IsEmpty)
        {
            Add(
                debug,
                folder,
                ExtensionSource,
                source => AssembleExtensionRom(source, model),
                bus.SubRom,
                MsxMemoryArea.SubRom);
        }

        if (model is MsxModel.FsA1wx or MsxModel.FsA1st)
        {
            Add(
                debug,
                folder,
                KanjiDriverSource,
                source => AssembleKanjiDriver(source, model),
                bus.KanjiDriver,
                MsxMemoryArea.KanjiDriver);

            Add(debug, folder, MusicSource, source => AssembleMusic(source, model), bus.Music, MsxMemoryArea.Music);
        }
    }

    // Adds one source when the machine runs what it assembles to.
    private static void Add(
        DebugInfo debug,
        string folder,
        string name,
        Func<string, AssemblyResult> assemble,
        ReadOnlySpan<byte> rom,
        MsxMemoryArea area)
    {
        string source = Path.Join(folder, name);
        if (!SdkFiles.Exists(source)) { return; }
        AssemblyResult result = assemble(source);
        if (result.Sections[0].Bytes.Span.SequenceEqual(rom)) { debug.Add(new SourceMapModule(result, area)); }
    }

    /// <summary>
    ///  Adds the FM unit's source to a session's debug information when the unit has the ROM it assembles to.
    /// </summary>
    /// <param name="debug">The session's debug information.</param>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <param name="unit">The machine's FM unit.</param>
    internal static void AddFmUnit(DebugInfo debug, string? directory, MsxFmUnit unit)
    {
        string source = Path.Join(SourceDirectory(directory), FmUnitSource);
        if (!SdkFiles.Exists(source)) { return; }
        AssemblyResult result = AssembleFmUnit(source);
        if (result.Sections[0].Bytes.Span.SequenceEqual(unit.Rom))
        {
            debug.Add(new SourceMapModule(result, MsxMemoryArea.FmRom));
        }
    }

    private static AssemblyResult AssembleSource(
        string path,
        string cpu,
        int origin,
        int size,
        string? symbol = null,
        long value = 0)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> symbols = [];
        if (symbol is not null) { symbols[symbol] = value; }
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new SdkSourceResolver(),
            PredefinedSymbols = symbols
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new(SdkFiles.ReadAllText(full), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(
                string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    // The disk interface's source's DRIVER for a computer.
    private static long DriverNumber(MsxModel model) => model switch
    {
        MsxModel.Nms8250 => 1,
        MsxModel.FsA1wx => 2,
        MsxModel.FsA1st => 3,
        _ => 0
    };

    // The sources' MODEL for a computer.
    private static long ModelNumber(MsxModel model, bool pal) => model switch
    {
        MsxModel.Svi728 => 0,
        MsxModel.Cx5m => pal ? 2 : 1,
        MsxModel.Nms8250 => 3,
        MsxModel.FsA1wx => 4,
        MsxModel.FsA1st => 5,
        _ => throw new ArgumentOutOfRangeException(nameof(model))
    };
}
