// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's native sources for the ROMs of the TI-99/4A's console, disk controllers, RS232 card and Speech
///  Synthesizer, for the console's three GROMs, for the ROM and GROMs of the TI Extended BASIC cartridge,
///  and for the ROMs and GROMs of the P-Code card, byte-identical to the chips. The console's assemble to the TI-99/4's too.
/// </summary>
internal static class Ti99SdkModules
{
    private const string FolderOfSymbols = "Symbols";

    /// <summary>
    ///  Gets the symbol files of the consoles', the cards' and the cartridge's ROMs: by console, with the cards' for the
    ///  99/4A, and by version for CorComp's.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        FolderOfSymbols,
        ["Ti994A", "Ti994QI", "Ti994", "CorComp1989", "CorComp1986"],
        static directory =>
        [
            .. from source in (string[])
               [
                   ConsoleSource, MonitorSource, BasicSource, DiskSource, CorCompSource, MyarcSource, HfdcSource, Rs232Source,
                   ExtendedBasicRomSource, ExtendedBasicSource, PcodeInterpreterSource
               ]
               select Path.Join(SourceDirectory(directory), source)
        ],
        new() { ["ti99-4a"] = "Ti994A", ["ti99-4qi"] = "Ti994QI", ["ti99-4"] = "Ti994" })
    {
        // The cards are in the 99/4A's files, and the newest CorComp comes before the other.
        Nearness = static (other, _) => other switch
        {
            "Ti994A" => 1,
            "CorComp1989" => 2,
            "CorComp1986" => 3,
            _ => 4
        }
    };

    /// <summary>
    ///  Gets how many bytes a GROM has, of the 8K it takes in the GROMs' address space.
    /// </summary>
    internal const int GromSize = 0x1800;

    /// <summary>
    ///  Gets the source file name of the second and third console GROMs, TI BASIC's.
    /// </summary>
    internal const string BasicSource = "Ti99Basic.asm";

    /// <summary>
    ///  Gets the first address of TI BASIC in the GROMs' address space.
    /// </summary>
    internal const int BasicStart = 0x2000;

    /// <summary>
    ///  Where the memory expansion's low part starts for the console's processor.
    /// </summary>
    internal const int LowExpansionStart = 0x2000;

    /// <summary>
    ///  Gets the first address of TI BASIC's second GROM.
    /// </summary>
    internal const int BasicSecondStart = 0x4000;

    /// <summary>
    ///  Gets the source file name of the first console GROM, the monitor's.
    /// </summary>
    internal const string MonitorSource = "Ti99Monitor.asm";

    /// <summary>
    ///  Gets the console ROM's source file name.
    /// </summary>
    internal const string ConsoleSource = "Ti99Console.asm";

    /// <summary>
    ///  Gets the disk controller's DSR ROM's source file name.
    /// </summary>
    internal const string DiskSource = "Ti99Disk.asm";

    /// <summary>
    ///  Gets the source file name of the DSR ROM of CorComp's disk controller.
    /// </summary>
    internal const string CorCompSource = "Ti99CorComp.asm";

    /// <summary>
    ///  Gets the source file name of the DSR ROM of Myarc's disk controller, the DDCC-1.
    /// </summary>
    internal const string MyarcSource = "Ti99Myarc.asm";

    /// <summary>
    ///  Gets the source file name of the DSR ROM of Myarc's hard and floppy disk controller.
    /// </summary>
    internal const string HfdcSource = "Ti99Hfdc.asm";

    /// <summary>
    ///  Gets the source file name of the Speech Synthesizer's speech ROMs.
    /// </summary>
    internal const string SpeechSource = "Ti99Speech.asm";

    /// <summary>
    ///  Gets the source file name of the TI Extended BASIC cartridge's four GROMs.
    /// </summary>
    internal const string ExtendedBasicSource = "Ti99ExtendedBasic.asm";

    /// <summary>
    ///  Gets the source file name of the TI Extended BASIC cartridge's ROM.
    /// </summary>
    internal const string ExtendedBasicRomSource = "Ti99ExtendedBasicRom.asm";

    // The cartridge's ROM is 12K: the 4K at >6000 that both of its 8K banks have, then each bank's own 4K at >7000.
    private const int ExtendedBasicPart = 0x1000;
    private const int ExtendedBasicGroms = 4;

    /// <summary>
    ///  Gets the size of a bank of the ROM of Myarc's DDCC-1.
    /// </summary>
    internal const int MyarcBank = 0x1000;

    /// <summary>
    ///  Gets the size of a bank of the ROM of Myarc's HFDC.
    /// </summary>
    internal const int HfdcBank = 0x1000;
    private const ushort CartridgeStart = 0x6000;

    /// <summary>
    ///  Gets the source file name of the P-Code card's interpreter: its ROMs, and what it copies to the memory expansion.
    /// </summary>
    internal const string PcodeInterpreterSource = "Ti99PcodeInterpreter.asm";

    /// <summary>
    ///  Gets the source file name of the P-Code card's GROMs, the UCSD p-System's operating system.
    /// </summary>
    internal const string PcodeSystemSource = "Ti99PcodeSystem.asm";

    // The interpreter's image is the card's 12K of ROM, then what its last GROM has for the memory expansion, at
    // G>E804.
    private const int PcodeRomSize = Ti99PcodeCard.RomSize + Ti99PcodeCard.PagedRomSize;
    private const int PcodeRamStart = 0xE804;
    private const int PcodeRamSize = 0xFF8;

    /// <summary>
    ///  Gets the parts of the interpreter that are at the same addresses: the ROM with the first half of the other one, and
    ///  that one's second half. What is copied to the memory expansion is in neither.
    /// </summary>
    internal static (string Name, int First, int Size, int Origin)[] PcodeBanks { get; } =
    [
        ("Ti99PcodeInterpreter.Bank1", 0, 2 * Ti99PcodeCard.RomSize, Ti99PeripheralCard.DsrStart),
        ("Ti99PcodeInterpreter.Bank2", 2 * Ti99PcodeCard.RomSize, Ti99PcodeCard.RomSize, Ti99PeripheralCard.DsrStart + Ti99PcodeCard.RomSize)
    ];

    /// <summary>
    ///  Gets the parts of the Extended BASIC cartridge's ROM that are at the same addresses: the first bank, and the half
    ///  that is the second one's own.
    /// </summary>
    internal static (string Name, int First, int Size, int Origin)[] ExtendedBasicRomBanks { get; } =
    [
        ("Ti99ExtendedBasicRom.Bank1", 0, 2 * ExtendedBasicPart, CartridgeStart),
        ("Ti99ExtendedBasicRom.Bank2", 2 * ExtendedBasicPart, ExtendedBasicPart, CartridgeStart + ExtendedBasicPart)
    ];

    /// <summary>
    ///  Gets the year of the newest of the versions of CorComp's ROM that its source has, a launch's.
    /// </summary>
    internal const int CorCompVersion = 1989;

    /// <summary>
    ///  Gets the years of the versions of CorComp's ROM that its source has, the newest first.
    /// </summary>
    internal static ReadOnlySpan<int> CorCompVersions => [CorCompVersion, 1986];

    /// <summary>
    ///  Gets the RS232 card's DSR ROM's source file name.
    /// </summary>
    internal const string Rs232Source = "Ti99Rs232.asm";

    /// <summary>
    ///  Gets the SDK's TI-99/4A ROM source directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Ti99");

    /// <summary>
    ///  Gets the directory that holds the TI-99/4A's sources: the one given if it holds the console's, else its
    ///  <c>Ti99</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SourceDirectory(string? directory)
    {
        if (directory is null) { return RomDirectory; }
        return SdkFiles.Exists(Path.Join(directory, ConsoleSource))
            || SdkFiles.Exists(Path.Join(directory, FolderOfSymbols, "Ti99Console.Ti994A.asm"))
                ? directory
                : Path.Join(directory, "Ti99");
    }

    /// <summary>
    ///  Assembles the console ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99Console.asm</c> source.</param>
    /// <param name="model">The console. The 99/4QI has the 99/4A's.</param>
    /// <returns>The 8K assembly, each word's even byte first, byte-identical to the console's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleConsole(string path, Ti99Model model = Ti99Model.Ti994A) =>
        Assemble(path, 0, Ti99Bus.RomSize, symbols: Defines(model));

    /// <summary>
    ///  Assembles the first of the console's three GROMs, the monitor's.
    /// </summary>
    /// <param name="path">The <c>Ti99Monitor.asm</c> source.</param>
    /// <param name="model">The console.</param>
    /// <returns>The 6K assembly, in GPL, byte-identical to the GROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMonitor(string path, Ti99Model model = Ti99Model.Ti994A) =>
        Assemble(path, 0, GromSize, GplIsa.Name, Defines(model));

    /// <summary>
    ///  Assembles the second and third of the console's three GROMs, TI BASIC's.
    /// </summary>
    /// <param name="path">The <c>Ti99Basic.asm</c> source.</param>
    /// <param name="model">The console. The 99/4QI has the 99/4A's.</param>
    /// <returns>
    ///  The assembly, in GPL, from <see cref="BasicStart"/>: a GROM's 6K, the 2K of zeros up to
    ///  <see cref="BasicSecondStart"/>, and the other's 6K, each byte-identical to its GROM.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleBasic(string path, Ti99Model model = Ti99Model.Ti994A) =>
        Assemble(path, BasicStart, BasicSecondStart - BasicStart + GromSize, GplIsa.Name, Defines(model));

    /// <summary>
    ///  Builds the console's ROM and its three GROMs.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="model">The console. Of the 99/4QI's, only GROM 0 isn't the 99/4A's.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Ti99Roms BuildConsole(string? directory = null, Ti99Model model = Ti99Model.Ti994A)
    {
        string folder = SourceDirectory(directory);
        ReadOnlyMemory<byte> rom = AssembleConsole(Path.Join(folder, ConsoleSource), model).Sections[0].Bytes;
        ReadOnlyMemory<byte> monitor = AssembleMonitor(Path.Join(folder, MonitorSource), model).Sections[0].Bytes;
        ReadOnlyMemory<byte> basic = AssembleBasic(Path.Join(folder, BasicSource), model).Sections[0].Bytes;
        const int Second = BasicSecondStart - BasicStart;
        byte[] groms = [.. monitor.Span, .. basic.Span[..GromSize], .. basic.Span[Second..]];
        return new Ti99Roms(rom.Span, groms);
    }

    /// <summary>
    ///  Assembles the disk controller's DSR ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99Disk.asm</c> source.</param>
    /// <returns>The 8K assembly, from <c>&gt;4000</c>, byte-identical to the card's two chips.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDisk(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, Ti99PeripheralCard.DsrSpace);

    /// <summary>
    ///  Builds the disk controller's DSR ROM.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM's 8 KB from <c>&gt;4000</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildDisk(string? directory = null) =>
        AssembleDisk(Path.Join(SourceDirectory(directory), DiskSource)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the DSR ROM of CorComp's disk controller.
    /// </summary>
    /// <param name="path">The <c>Ti99CorComp.asm</c> source.</param>
    /// <param name="version">The year of the ROM's version, 1986 or 1989.</param>
    /// <returns>
    ///  The 16K assembly, the first bank and then the second, both for <c>&gt;4000</c>, byte-identical to the card's two
    ///  chips.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCorComp(string path, int version = CorCompVersion) => Assemble(
        path,
        Ti99PeripheralCard.DsrStart,
        Ti99CorCompController.RomSize,
        symbols: new Dictionary<string, long> { ["CORCOMP"] = version });

    /// <summary>
    ///  Builds the DSR ROM of CorComp's disk controller, the version of 1989.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM's 16 KB.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildCorComp(string? directory = null) =>
        AssembleCorComp(Path.Join(SourceDirectory(directory), CorCompSource)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the DSR ROM of Myarc's disk controller.
    /// </summary>
    /// <param name="path">The <c>Ti99Myarc.asm</c> source.</param>
    /// <returns>The assembly, its banks one after the other, byte-identical to the card's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleMyarc(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, Ti99MyarcController.RomSize);

    /// <summary>
    ///  Builds the DSR ROM of Myarc's disk controller.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildMyarc(string? directory = null) =>
        AssembleMyarc(Path.Join(SourceDirectory(directory), MyarcSource)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the DSR ROM of Myarc's hard and floppy disk controller.
    /// </summary>
    /// <param name="path">The <c>Ti99Hfdc.asm</c> source.</param>
    /// <returns>The 16K assembly, its four banks in order, byte-identical to the card's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleHfdc(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, Ti99HfdcController.RomSize);

    /// <summary>
    ///  Builds the DSR ROM of Myarc's hard and floppy disk controller.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM's 16 KB.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildHfdc(string? directory = null) =>
        AssembleHfdc(Path.Join(SourceDirectory(directory), HfdcSource)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the Speech Synthesizer's two speech ROMs, its vocabulary.
    /// </summary>
    /// <param name="path">The <c>Ti99Speech.asm</c> source.</param>
    /// <returns>The 32K assembly, the first chip's 16K first, byte-identical to the chips' dumps.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleSpeech(string path) =>
        Assemble(path, 0, 2 * Ti99SpeechSynthesizer.RomSize);

    /// <summary>
    ///  Builds the Speech Synthesizer's vocabulary.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The vocabulary's 32 KB, the first chip's first.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildSpeech(string? directory = null) =>
        AssembleSpeech(Path.Join(SourceDirectory(directory), SpeechSource)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Assembles the TI Extended BASIC cartridge's ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99ExtendedBasicRom.asm</c> source.</param>
    /// <returns>
    ///  The 12K assembly, from <c>&gt;6000</c>: the 4K both banks have, then the first bank's and the second's 4K, both
    ///  for <c>&gt;7000</c>.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleExtendedBasicRom(string path) =>
        Assemble(path, CartridgeStart, 3 * ExtendedBasicPart);

    /// <summary>
    ///  Assembles the TI Extended BASIC cartridge's four GROMs.
    /// </summary>
    /// <param name="path">The <c>Ti99ExtendedBasic.asm</c> source.</param>
    /// <returns>
    ///  The assembly, in GPL, from G<c>&gt;6000</c>: each GROM's 6K, byte-identical to it, and between them the 2K of
    ///  zeros up to the next.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleExtendedBasic(string path) => Assemble(
        path,
        CartridgeStart,
        ((ExtendedBasicGroms - 1) * Tmc0430.Space) + GromSize,
        GplIsa.Name);

    /// <summary>
    ///  Builds the TI Extended BASIC cartridge, version 110.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The cartridge, on the paged board.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Ti99Cartridge BuildExtendedBasic(string? directory = null)
    {
        string folder = SourceDirectory(directory);
        AssemblyResult rom = AssembleExtendedBasicRom(Path.Join(folder, ExtendedBasicRomSource));
        AssemblyResult groms = AssembleExtendedBasic(Path.Join(folder, ExtendedBasicSource));
        (byte[] first, byte[] second) = ExtendedBasicBanks(rom);
        return new Ti99Cartridge(first, second, groms.Sections[0].Bytes.Span);
    }

    // The two 8K banks of the ROM's 12K.
    private static (byte[] First, byte[] Second) ExtendedBasicBanks(AssemblyResult rom)
    {
        ReadOnlySpan<byte> image = rom.Sections[0].Bytes.Span;
        return (
            image[..(2 * ExtendedBasicPart)].ToArray(),
            [.. image[..ExtendedBasicPart], .. image[(2 * ExtendedBasicPart)..]]);
    }

    /// <summary>
    ///  Assembles the P-Code card's interpreter.
    /// </summary>
    /// <param name="path">The <c>Ti99PcodeInterpreter.asm</c> source.</param>
    /// <returns>
    ///  The assembly: the 4K ROM at <c>&gt;4000</c>, the two halves of the 8K ROM, both for <c>&gt;5000</c>, then what
    ///  the card's last GROM has for the memory expansion.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssemblePcodeInterpreter(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, PcodeRomSize + PcodeRamSize);

    /// <summary>
    ///  Assembles the P-Code card's GROMs, the UCSD p-System's operating system.
    /// </summary>
    /// <param name="path">The <c>Ti99PcodeSystem.asm</c> source.</param>
    /// <returns>
    ///  The assembly, from G<c>&gt;0000</c>: each GROM's 6K, and between them the 2K of zeros up to the next. The last
    ///  GROM has zeros in place of the interpreter's part (<see cref="AssemblePcodeInterpreter"/>).
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssemblePcodeSystem(string path) =>
        Assemble(path, 0, ((Ti99PcodeCard.GromCount - 1) * Tmc0430.Space) + GromSize);

    /// <summary>
    ///  Builds the P-Code card.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The card, its ROMs and GROMs byte-identical to TI's.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static Ti99PcodeCard BuildPcodeCard(string? directory = null)
    {
        string folder = SourceDirectory(directory);
        ReadOnlyMemory<byte> interpreter =
            AssemblePcodeInterpreter(Path.Join(folder, PcodeInterpreterSource)).Sections[0].Bytes;

        byte[] system = AssemblePcodeSystem(Path.Join(folder, PcodeSystemSource)).Sections[0].Bytes.ToArray();
        interpreter[PcodeRomSize..].CopyTo(system.AsMemory(PcodeRamStart));
        return new Ti99PcodeCard(
            interpreter[..Ti99PcodeCard.RomSize],
            interpreter.Span[Ti99PcodeCard.RomSize..PcodeRomSize],
            [.. Enumerable.Range(0, Ti99PcodeCard.GromCount)
                .Select(grom => system.AsSpan(grom * Tmc0430.Space, GromSize).ToArray())]);
    }

    /// <summary>
    ///  Assembles the RS232 card's DSR ROM.
    /// </summary>
    /// <param name="path">The <c>Ti99Rs232.asm</c> source.</param>
    /// <returns>The 4K assembly, from <c>&gt;4000</c>, byte-identical to the card's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleRs232(string path) =>
        Assemble(path, Ti99PeripheralCard.DsrStart, Ti99Rs232Card.DsrRomSize);

    /// <summary>
    ///  Builds the RS232 card's DSR ROM.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The ROM's 4 KB from <c>&gt;4000</c>.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] BuildRs232(string? directory = null) =>
        AssembleRs232(Path.Join(SourceDirectory(directory), Rs232Source)).Sections[0].Bytes.ToArray();

    /// <summary>
    ///  Adds the console ROM's source or its symbol file's listing for the ROM the console has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="rom">The console's ROM.</param>
    /// <param name="model">The console.</param>
    /// <returns>The ROM's assembly, or its symbol file's; null when neither is for that ROM.</returns>
    internal static AssemblyResult? AddConsole(
        DebugInfo debug,
        string? directory,
        ReadOnlySpan<byte> rom,
        Ti99Model model = Ti99Model.Ti994A) => Part(directory, ConsoleSource, rom, 0).Add(
            debug,
            Ti99MemoryArea.Rom,
            path => AssembleConsole(path, model));

    /// <summary>
    ///  Adds the source of the first of the console's GROMs, the monitor's, or its symbol file's listing for the GROM the
    ///  console has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="grom">The console's GROM 0.</param>
    /// <param name="model">The console. A 99/4A may have the 99/4QI's GROM, and the other way round.</param>
    internal static void AddMonitor(
        DebugInfo debug,
        string? directory,
        ReadOnlySpan<byte> grom,
        Ti99Model model = Ti99Model.Ti994A)
    {
        ReadOnlySpan<Ti99Model> models = model == Ti99Model.Ti994
            ? [Ti99Model.Ti994]
            : [Ti99Model.Ti994A, Ti99Model.Ti994QI];

        Func<string, AssemblyResult>[] versions = new Func<string, AssemblyResult>[models.Length];
        for (int index = 0; index < models.Length; index++)
        {
            Ti99Model candidate = models[index];
            versions[index] = path => AssembleMonitor(path, candidate);
        }

        Part(directory, MonitorSource, grom, 0, GplIsa.Name).Add(debug, Ti99GromArea.Grom, versions);
    }

    /// <summary>
    ///  Adds the source of the second and third of the console's GROMs, TI BASIC's, or its symbol file's listing for the GROMs
    ///  the console has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="first">The console's GROM 1.</param>
    /// <param name="second">The console's GROM 2.</param>
    /// <param name="model">The console.</param>
    /// <returns>The GROMs' assembly, or null when nothing here is for them.</returns>
    internal static AssemblyResult? AddBasic(
        DebugInfo debug,
        string? directory,
        ReadOnlySpan<byte> first,
        ReadOnlySpan<byte> second,
        Ti99Model model)
    {
        if (first.Length < GromSize || second.Length < GromSize) { return null; }
        byte[] image = new byte[BasicSecondStart - BasicStart + GromSize];
        first[..GromSize].CopyTo(image);
        second[..GromSize].CopyTo(image.AsSpan(BasicSecondStart - BasicStart));
        return Part(directory, BasicSource, image, BasicStart, GplIsa.Name).Add(
            debug,
            Ti99GromArea.Grom,
            path => AssembleBasic(path, model));
    }

    /// <summary>
    ///  Adds the disk controller's source or its symbol file's listing for the ROM the card has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="card">The card, with its whole DSR ROM.</param>
    /// <remarks>
    ///  <para>
    ///   The banks of the other makers' ROMs are all at <c>&gt;4000</c>, and the source shown at an address is that of a
    ///   bank with the bytes the console reads there.
    ///  </para>
    /// </remarks>
    internal static void AddDisk(DebugInfo debug, string? directory, Ti99DiskCard card)
    {
        ReadOnlySpan<byte> rom = card.RomImage.Span;
        switch (card)
        {
            case Ti99CorCompController:
                Func<string, AssemblyResult>[] versions = new Func<string, AssemblyResult>[CorCompVersions.Length];
                for (int index = 0; index < versions.Length; index++)
                {
                    int version = CorCompVersions[index];
                    versions[index] = path => AssembleCorComp(path, version);
                }

                Add(CorCompSource, Ti99PeripheralCard.DsrSpace, rom, versions);
                break;
            case Ti99MyarcController:
                Add(MyarcSource, MyarcBank, rom, AssembleMyarc);
                break;
            case Ti99HfdcController:
                Add(HfdcSource, HfdcBank, rom, AssembleHfdc);
                break;
            default:
                Add(DiskSource, rom.Length, rom, AssembleDisk);
                break;
        }

        void Add(string source, int bankSize, ReadOnlySpan<byte> rom, params ReadOnlySpan<Func<string, AssemblyResult>> versions)
        {
            RomPart part = Part(directory, source, rom, Ti99PeripheralCard.DsrStart) with
            {
                Banks = bankSize < rom.Length ? BanksOf(source, rom.Length, bankSize) : null
            };

            part.Add(debug, Ti99MemoryArea.DiskDsr, versions);
        }
    }

    /// <summary>
    ///  Adds the RS232 card's source or its symbol file's listing for the ROM the card has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="rom">The card's DSR ROM.</param>
    internal static void AddRs232(DebugInfo debug, string? directory, ReadOnlySpan<byte> rom) =>
        Part(directory, Rs232Source, rom, Ti99PeripheralCard.DsrStart).Add(debug, Ti99MemoryArea.Rs232Dsr, AssembleRs232);

    /// <summary>
    ///  Adds the source of the P-Code card's interpreter or its symbol file's listing for the ROMs the card has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="card">The card.</param>
    /// <remarks>
    ///  <para>
    ///   Both halves of the 8K ROM are at <c>&gt;5000</c>, and the interpreter copies one part after another to the
    ///   memory expansion. The source shown at an address is that of the half or the part with the bytes there. The
    ///   operating system is p-code, which the processor doesn't run, so its source isn't added.
    ///  </para>
    /// </remarks>
    internal static void AddPcodeCard(DebugInfo debug, string? directory, Ti99PcodeCard card)
    {
        byte[] rom = [.. card.DsrRom.Span, .. card.PagedRom.Span];
        RomPart part = Part(directory, PcodeInterpreterSource, rom, Ti99PeripheralCard.DsrStart) with
        {
            Banks = PcodeBanks,
            IsBuildOf = result => result.Sections[0].Bytes.Span.StartsWith(rom),
            AddSource = result =>
            {
                debug.Add(new SourceMapModule(
                    result,
                    Ti99MemoryArea.PcodeDsr,
                    range: (Ti99PeripheralCard.DsrStart, CartridgeStart - 1)));

                debug.Add(new SourceMapModule(
                    result,
                    Ti99MemoryArea.LowExpansion,
                    range: (LowExpansionStart, Ti99PeripheralCard.DsrStart - 1)));
            }
        };

        part.Add(debug, Ti99MemoryArea.PcodeDsr, AssemblePcodeInterpreter);
    }

    /// <summary>
    ///  Adds the source of the TI Extended BASIC cartridge's ROM or its symbol file's listing for the ROM the cartridge has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="cartridge">The cartridge.</param>
    /// <returns>The ROM's assembly, or its symbol file's; null when neither is for that ROM.</returns>
    /// <remarks>
    ///  <para>
    ///   Both banks are at <c>&gt;6000</c>, and the source shown at an address is that of the bank with the bytes the
    ///   console reads there.
    ///  </para>
    /// </remarks>
    internal static AssemblyResult? AddExtendedBasicRom(DebugInfo debug, string? directory, Ti99Cartridge cartridge)
    {
        if (!MayBeExtendedBasic(cartridge)
            || !cartridge.Rom.Span[..ExtendedBasicPart].SequenceEqual(cartridge.Rom2.Span[..ExtendedBasicPart]))
        {
            return null;
        }

        byte[] rom = [.. cartridge.Rom.Span, .. cartridge.Rom2.Span[ExtendedBasicPart..]];
        RomPart part = Part(directory, ExtendedBasicRomSource, rom, CartridgeStart) with
        {
            Banks = ExtendedBasicRomBanks
        };

        return part.Add(debug, Ti99MemoryArea.Cartridge, AssembleExtendedBasicRom);
    }

    /// <summary>
    ///  Adds the source of the TI Extended BASIC cartridge's GROMs or its symbol file's listing for those the cartridge
    ///  has.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <param name="cartridge">The cartridge.</param>
    /// <returns>The GROMs' assembly, or its symbol file's; null when neither is for that ROM.</returns>
    internal static AssemblyResult? AddExtendedBasic(DebugInfo debug, string? directory, Ti99Cartridge cartridge)
    {
        if (!MayBeExtendedBasic(cartridge)) { return null; }
        byte[] image = new byte[((ExtendedBasicGroms - 1) * Tmc0430.Space) + GromSize];
        for (int grom = 0; grom < ExtendedBasicGroms; grom++)
        {
            // An emulated GROM holds its whole space, whose last 2K the source says nothing about.
            ReadOnlySpan<byte> held = cartridge.Groms[grom].Contents;
            if (held.Length < GromSize) { return null; }
            held[..GromSize].CopyTo(image.AsSpan(grom * Tmc0430.Space));
        }

        return Part(directory, ExtendedBasicSource, image, CartridgeStart, GplIsa.Name).Add(
            debug,
            Ti99GromArea.Grom,
            AssembleExtendedBasic);
    }

    // Whether a cartridge has Extended BASIC's chips, so that others aren't compared with its sources.
    private static bool MayBeExtendedBasic(Ti99Cartridge cartridge) =>
        cartridge.Rom.Length == Ti99Cartridge.RomSpace
            && cartridge.Rom2.Length == Ti99Cartridge.RomSpace
            && cartridge.Groms.Count == ExtendedBasicGroms;

    /// <summary>
    ///  Gets the banks of a card's ROM whose banks all have the card's first address.
    /// </summary>
    /// <param name="source">The ROM's source.</param>
    /// <param name="size">The ROM's size.</param>
    /// <param name="bankSize">A bank's size.</param>
    /// <returns>The banks, as <see cref="RomPart.Banks"/> has them.</returns>
    internal static (string Name, int First, int Size, int Origin)[] BanksOf(string source, int size, int bankSize) =>
    [
        .. from bank in Enumerable.Range(0, size / bankSize)
           select ($"{Path.GetFileNameWithoutExtension(source)}.Bank{bank + 1}", bank * bankSize, bankSize, (int)Ti99PeripheralCard.DsrStart)
    ];

    private static RomPart Part(
        string? directory,
        string source,
        ReadOnlySpan<byte> rom,
        int origin,
        string processor = Tms9900Isa.Name) => new(
            Symbols,
            SourceDirectory(directory),
            source,
            Path.GetFileNameWithoutExtension(source),
            rom.ToArray(),
            origin,
            processor)
        {
            Needed = Ti99DebugTarget.RomNames
        };

    private static Dictionary<string, long> Defines(Ti99Model model) => model switch
    {
        Ti99Model.Ti994 => new() { ["TI99_4"] = 1 },
        Ti99Model.Ti994QI => new() { ["QI"] = 1 },
        _ => []
    };

    private static AssemblyResult Assemble(
        string path,
        ushort origin,
        int size,
        string cpu = Tms9900Isa.Name,
        IReadOnlyDictionary<string, long>? symbols = null)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(cpu, origin, size)
        {
            SourceResolver = new SdkSourceResolver(usersFirst: SdkFiles.IsUsers(full)),
            PredefinedSymbols = symbols ?? new Dictionary<string, long>()
        };

        AssemblySource source = new(SdkFiles.ReadAllText(full), full);
        AssemblyResult result = SourceBuild.AssembleForMachine(source, options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(
                Environment.NewLine,
                result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }
}
