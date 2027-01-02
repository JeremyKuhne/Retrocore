// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  Builds debug modules from the SDK's ROM sources, shipped beside the host.
/// </summary>
/// <remarks>
///  <para>
///   Each source is assembled in-process, so stepping uses its source map directly. Today the SDK has the
///   Retrocore Block Controller's firmware, AppleSoft II, the Monitor and the internal $C100-$CFFF
///   firmware, each faithful to the launched model; the manifest of ROMs and variants comes later.
///  </para>
/// </remarks>
internal static class SdkModules
{
    /// <summary>
    ///  Gets AppleSoft II's first address.
    /// </summary>
    internal const int AppleSoftOrigin = 0xD000;

    /// <summary>
    ///  Gets AppleSoft II's size: $D000-$F7FF.
    /// </summary>
    internal const int AppleSoftSize = 0x2800;

    /// <summary>
    ///  Gets the Monitor's first address.
    /// </summary>
    internal const int MonitorOrigin = 0xF800;

    /// <summary>
    ///  Gets the Monitor's size: $F800-$FFFF.
    /// </summary>
    internal const int MonitorSize = 0x800;

    /// <summary>
    ///  Gets the internal firmware's first address.
    /// </summary>
    internal const int FirmwareOrigin = 0xC100;

    /// <summary>
    ///  Gets the internal firmware's size: $C100-$CFFF.
    /// </summary>
    internal const int FirmwareSize = 0xF00;

    /// <summary>
    ///  Gets the video ROM's size: the 4 KiB character generator.
    /// </summary>
    internal const int CharacterGeneratorSize = 0x1000;

    /// <summary>
    ///  Gets the Disk II boot ROM's first address, in slot six.
    /// </summary>
    internal const int DiskIIOrigin = 0xC600;

    /// <summary>
    ///  Gets where the EPROM of Apple's 3.5 controller starts in its card's address space.
    /// </summary>
    internal const int SuperDriveOrigin = 0x8000;

    /// <summary>
    ///  Where the Super Serial Card's ROM is assembled, the start of the slots' shared ROM space.
    /// </summary>
    internal const int SuperSerialOrigin = 0xC800;

    /// <summary>
    ///  Where the Videoterm's firmware runs, but for the card's own page.
    /// </summary>
    internal const int VideotermOrigin = 0xC800;

    /// <summary>
    ///  Where both banks of the Grappler+'s firmware are assembled, the start of the slots' shared ROM space.
    /// </summary>
    internal const int GrapplerOrigin = 0xC800;

    // The size of one of them.
    private const int GrapplerBankSize = 0x800;

    /// <summary>
    ///  Where each bank of the Apple II SCSI Card's firmware is assembled, the upper half of the slots' shared ROM space.
    /// </summary>
    internal const int ScsiOrigin = 0xCC00;

    // The size of one of them.
    private const int ScsiBankSize = 0x400;

    // The sources of the ROM's banks, in their order. The first is there twice: the card's page comes from bank 0 or 8.
    private static readonly string[] s_scsiBanks = [
        "ScsiProDos", "ScsiTransfer", "ScsiSmartPort", "ScsiCommands", "ScsiStatus", "ScsiVolumes", "ScsiFormat",
        "ScsiPartitions", "ScsiProDos", "ScsiReadWrite", "ScsiDeviceStatus", "ScsiDeviceControl", "ScsiBlocks",
        "ScsiDeviceEntry", "ScsiCdControl", "ScsiBus"];

    /// <summary>
    ///  Gets the size of each Disk II ROM: the boot ROM and the sequencer.
    /// </summary>
    internal const int DiskIIRomSize = 0x100;

    /// <summary>
    ///  Gets DOS 3.3's first address where it runs, on a IIe with 48K or more.
    /// </summary>
    internal const int DosOrigin = 0x9D00;

    /// <summary>
    ///  Gets the size of DOS 3.3 where it runs: $9D00-$BFFF.
    /// </summary>
    internal const int DosSize = 0x2300;

    /// <summary>
    ///  Gets the first address of the DOS 3.3 System Master's image: the relocator, then DOS a page later.
    /// </summary>
    internal const int DosMasterOrigin = 0x1B00;

    /// <summary>
    ///  Gets the size of the DOS 3.3 System Master's image: $1B00-$3FFF.
    /// </summary>
    internal const int DosMasterSize = 0x2500;

    /// <summary>
    ///  The first address of the Apple II's Integer BASIC ROM, with its floating point, Mini-Assembler and SWEET16.
    /// </summary>
    internal const int IntegerBasicOrigin = 0xE000;

    /// <summary>
    ///  The size of the Integer BASIC ROM, $E000-$F7FF.
    /// </summary>
    internal const int IntegerBasicSize = 0x1800;

    /// <summary>
    ///  The first address of Programmer's Aid #1, in a II's D0 socket or a language card.
    /// </summary>
    internal const int ProgrammersAidOrigin = 0xD000;

    /// <summary>
    ///  The size of Programmer's Aid #1, $D000-$D7FF.
    /// </summary>
    internal const int ProgrammersAidSize = 0x800;

    /// <summary>
    ///  The size of the II and II Plus's character generator, 7341-0036.
    /// </summary>
    internal const int BoardCharacterGeneratorSize = 0x800;

    // The II and II Plus's system ROM, $D000-$FFFF.
    private const int BoardRomOrigin = 0xD000;
    private const int BoardRomSize = 0x3000;

    private const int AddressSpaceSize = 0x10000;
    private const int SystemRomOrigin = 0xC000;
    private const int SystemRomSize = 0x4000;

    /// <summary>
    ///  Gets or sets the SDK's ROM source directory when it is not the one beside the host.
    /// </summary>
    internal static string? DefaultDirectory { get; set; }

    /// <summary>
    ///  Gets the SDK's ROM source directory: <see cref="DefaultDirectory"/>, or the one beside the host.
    /// </summary>
    internal static string RomDirectory => DefaultDirectory ?? Path.Join(AppContext.BaseDirectory, "Sdk", "Roms");

    /// <summary>
    ///  Gets the directory of the Apple II's ROM sources: a directory's <c>Apple2</c> folder, or the directory itself
    ///  when it holds them, as the repository's does.
    /// </summary>
    /// <param name="directory">The ROM source directory, or null for the copy beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string Apple2Directory(string? directory)
    {
        string root = directory ?? RomDirectory;
        string apple2 = Path.Join(root, "Apple2");
        return SdkFiles.DirectoryExists(apple2) ? apple2 : root;
    }

    /// <summary>
    ///  Gets the SDK directory beside the host, which <c>.include &lt;file&gt;</c> searches: its
    ///  <c>Pascal/Pcode.asm</c> holds p-code's macros.
    /// </summary>
    internal static string SdkDirectory => Path.Join(AppContext.BaseDirectory, "Sdk");

    /// <summary>
    ///  Adds the modules for every SDK ROM source present.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="model">The emulated model, which selects each ROM's faithful variant.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM.</param>
    /// <param name="basicSource">The AppleSoft listing used for debugger source maps.</param>
    /// <returns>
    ///  The AppleSoft assembly, or its symbol file's, for BASIC's addresses; null when there is neither.
    /// </returns>
    internal static AssemblyResult? AddTo(
        DebugInfo debug,
        Apple2Model model,
        string? directory = null,
        bool autostart = false,
        BasicSourceKind basicSource = BasicSourceKind.Native)
    {
        return AddTo(debug, model, directory, out _, out _, out _, autostart, basicSource);
    }

    /// <summary>
    ///  Adds the modules for every SDK ROM source present, and gives Integer BASIC's assembly too.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="model">The emulated model, which selects each ROM's faithful variant.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="integer">
    ///  Integer BASIC's assembly, or its symbol file's, for its addresses; null when there is neither.
    /// </param>
    /// <param name="monitorImage">The assembly of the II/Plus Monitor, when available.</param>
    /// <param name="firmwareImage">The assembly of the IIe firmware, when available.</param>
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM.</param>
    /// <param name="basicSource">The AppleSoft listing used for debugger source maps.</param>
    /// <param name="launchSources">The launch's system ROM assembly handoffs.</param>
    /// <param name="systemRom">
    ///  The machine's installed system ROM, $C000-$FFFF, for the symbol files of parts with no source.
    /// </param>
    /// <param name="cardRom">
    ///  The ROM of a II or II Plus's firmware card, $D000-$FFFF, for the same; empty with no card.
    /// </param>
    /// <returns>
    ///  The AppleSoft assembly, or its symbol file's, for BASIC's addresses; null when there is neither.
    /// </returns>
    internal static AssemblyResult? AddTo(
        DebugInfo debug,
        Apple2Model model,
        string? directory,
        out AssemblyResult? integer,
        out AssemblyResult? monitorImage,
        out AssemblyResult? firmwareImage,
        bool autostart = false,
        BasicSourceKind basicSource = BasicSourceKind.Native,
        Apple2LaunchRomSources? launchSources = null,
        ReadOnlyMemory<byte> systemRom = default,
        ReadOnlyMemory<byte> cardRom = default)
    {
        AssemblyResult? basic = null;
        monitorImage = firmwareImage = null;
        string roms = Apple2Directory(directory);
        RomParts parts = new(
            debug,
            Apple2Symbols,
            roms,
            Apple2MemoryArea.SystemRom,
            model == Apple2Model.IIeEnhanced ? nameof(ProcessorVariant.Wdc65C02) : nameof(ProcessorVariant.Mos6502),
            (systemRom, SystemRomOrigin),
            (cardRom, BoardRomOrigin));

        if (launchSources?.Matches(roms, model, autostart, basicSource) != true) { launchSources = null; }
        string[] cards = ["Mouse.rom.asm", "ProFile.rom.asm", "Disk35.rom.asm"];
        int[] sectors = [16, 13];
        string appleSoft = AppleSoftPath(roms, basicSource);
        string monitor = Path.Join(roms, "System", "Monitor.asm");
        string firmware = FirmwarePath(model, roms);
        AssemblyResult?[] built = ParallelRomBuild.InOrder<AssemblyResult?>(
        [
            Optional(Path.Join(roms, "BlockController.rom.asm"), AssembleRom),
            .. cards.Select(card => Optional(Path.Join(roms, card), AssembleRom)),
            .. sectors.Select(count => Optional(DiskIIPath($"Boot{count}.asm", roms), path => AssembleDiskII(path, DiskIIOrigin))),
            parts.Build(appleSoft, path => AssembleAppleSoft(path, model, launchSources?.AppleSoft)),
            parts.Build(monitor, path => AssembleSystem(path, MonitorOrigin, MonitorSize, model, autostart, launchAssembly: launchSources?.Monitor)),
            .. LoadedBuilds(roms, launchSources),
            UsersBoardPart(IntegerBasicPath(roms), path => AssembleIntegerBasic(path)),
            UsersBoardPart(ProgrammersAidPath(roms), path => AssembleProgrammersAid(path)),
            model.IsIIe() ? parts.Build(firmware, path => AssembleSystem(path, FirmwareOrigin, FirmwareSize, model)) : () => null
        ]);

        int index = 0;
        if (built[index++] is { } controller)
        {
            debug.Add(new SourceMapModule(controller, Apple2MemoryArea.Slot7Rom));
        }

        // The mouse, ProFile and 3.5 controller cards' firmware reaches nothing inside itself by an absolute address, so
        // it works in any slot: one assembly maps each slot's page, wherever the card's whole ROM is the one installed (a
        // Disk II's boot ROM starts with the same LDX #$20 as the ProFile's and the 3.5 controller's).
        foreach (string _ in cards)
        {
            if (built[index++] is not { } firmwareRom) { continue; }
            for (int slot = 1; slot <= 7; slot++)
            {
                int page = 0xC000 | (slot << 8);
                debug.Add(new SourceMapModule(
                    firmwareRom,
                    Apple2MemoryArea.Slot1Rom + (slot - 1),
                    relocation: page - firmwareRom.Sections[0].Origin,
                    wholeImage: true));
            }
        }

        // Either boot ROM may be in slot six; each maps only where its bytes are the ones installed.
        foreach (int _ in sectors)
        {
            if (built[index++] is { } boot)
            {
                debug.Add(new SourceMapModule(boot, Apple2MemoryArea.Slot6Rom));
            }
        }

        // A source line applies only where the running bytes match it, so dumps of other revisions show disassembly.
        basic = built[index++];
        if (basic is not null)
        {
            debug.Add(new SourceMapModule(basic, Apple2MemoryArea.SystemRom, collapseSingleStatementMacros: true));
        }
        else
        {
            basic = parts.AddSymbols("AppleSoft");
        }

        monitorImage = built[index++];
        if (monitorImage is not null)
        {
            debug.Add(new SourceMapModule(monitorImage, Apple2MemoryArea.SystemRom));
        }
        else
        {
            parts.AddSymbols("Monitor");
        }

        ReadOnlySpan<AssemblyResult?> loaded = built.AsSpan(index..^3);
        integer = AddLoadedTo(debug, loaded);

        // The II and II Plus have no built-in firmware. Integer BASIC is in the II's ROM, or a II Plus's
        // firmware card's, and Programmer's Aid #1 can be in the II's D0 socket or on the card.
        if (!model.IsIIe())
        {
            if ((built[^3] ?? loaded[3]) is { } integerRom)
            {
                debug.Add(new SourceMapModule(integerRom, Apple2MemoryArea.SystemRom));

                // The user's addresses are for an installed ROM that it builds, not for the copy a disk loads.
                (int same, int different) = parts.Agreement(integerRom);
                if (integer is null || same > different) { integer = integerRom; }
            }
            else
            {
                integer = parts.AddSymbols("IntegerBasic");
            }

            if ((built[^2] ?? loaded[5]) is { } aid)
            {
                debug.Add(new SourceMapModule(aid, Apple2MemoryArea.SystemRom));
            }
            else
            {
                parts.AddSymbols("ProgrammersAid");
            }

            return basic;
        }

        firmwareImage = built[^1];
        if (firmwareImage is not null)
        {
            debug.Add(new SourceMapModule(firmwareImage, Apple2MemoryArea.SystemRom));
        }
        else
        {
            parts.AddSymbols("Firmware");
        }

        return basic;

        // The user's source of a part of the II's ROM that a disk also loads into RAM, for which the SDK's is built anyway.
        Func<AssemblyResult?> UsersBoardPart(string path, Func<string, AssemblyResult> assemble) =>
            !model.IsIIe() && SdkFiles.IsUsers(SdkFiles.Chosen(path)) ? parts.Build(path, assemble) : () => null;
    }

    /// <summary>
    ///  Adds the modules for the SDK's sources of what a disk loads into RAM on any model: DOS, Integer BASIC and
    ///  Programmer's Aid #1.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="launchSources">The launch's assembly handoffs.</param>
    /// <returns>Integer BASIC's assembly, for its addresses; null when its source is missing.</returns>
    internal static AssemblyResult? AddLoadedTo(
        DebugInfo debug,
        string? directory = null,
        Apple2LaunchRomSources? launchSources = null)
    {
        return AddLoadedTo(debug, ParallelRomBuild.InOrder(LoadedBuilds(Apple2Directory(directory), launchSources)));
    }

    private static Func<AssemblyResult?>[] LoadedBuilds(string roms, Apple2LaunchRomSources? launchSources)
    {
        string dos = DosPath("Dos33.asm", roms);
        string dos32 = DosPath("Dos32.asm", roms);
        string integer = IntegerBasicPath(roms);
        string aid = ProgrammersAidPath(roms);
        return
        [
            Optional(dos, path => AssembleDos(path, master: false, year: 1983, launchAssembly: launchSources?.Dos33From1983)),
            Optional(dos, path => AssembleDos(path, master: false, year: 1980, launchAssembly: launchSources?.Dos33From1980)),
            Optional(dos32, path => AssembleDos(path, master: false, launchAssembly: launchSources?.Dos32)),
            Optional(integer, path => AssembleIntegerBasic(path)),
            Optional(integer, path => AssembleIntegerBasic(path, forFix: true)),
            Optional(aid, path => AssembleProgrammersAid(path)),
            Optional(aid, path => AssembleProgrammersAid(path, ramTestFix: true))
        ];
    }

    private static AssemblyResult? AddLoadedTo(DebugInfo debug, ReadOnlySpan<AssemblyResult?> built)
    {
        // DOS runs from RAM, so each build maps only while memory holds the bytes it assembles to.
        foreach (AssemblyResult? dos in built[..3])
        {
            if (dos is not null)
            {
                debug.Add(new SourceMapModule(dos, Apple2MemoryArea.MainRam));
            }
        }

        // Integer BASIC is the II's ROM and a II Plus's firmware card's, and DOS 3.3's INT loads it into a language
        // card on any model: the 1980 System Master's INTBASIC as the ROM is, the 1983 master's with FORFIX. Each
        // maps only where its bytes are the ones in memory.
        AssemblyResult? integer = built[3];
        if (integer is not null)
        {
            debug.Add(new SourceMapModule(integer, Apple2MemoryArea.MainLanguageCard));
        }

        if (built[4] is { } fixedInteger)
        {
            debug.Add(new SourceMapModule(fixedInteger, Apple2MemoryArea.MainLanguageCard));
        }

        // Programmer's Aid #1 is a chip for the II's D0 socket, and comes with Integer BASIC in the System Masters'
        // INTBASIC: the 1980 masters' as the chip is, the 1983 master's with RAMTESTFIX.
        if (built[5] is { } chip)
        {
            debug.Add(new SourceMapModule(chip, Apple2MemoryArea.MainLanguageCard));
        }

        if (built[6] is { } fixedAid)
        {
            debug.Add(new SourceMapModule(fixedAid, Apple2MemoryArea.MainLanguageCard));
        }

        return integer;
    }

    private static Func<AssemblyResult?> Optional(string path, Func<string, AssemblyResult> assemble) =>
        () => SdkFiles.Exists(path) ? assemble(path) : null;

    /// <summary>
    ///  Builds a model's system and video ROMs from the SDK's sources, byte-identical to its chips.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The IIe's system ROM is the internal firmware ($C100-$CFFF), AppleSoft II ($D000-$F7FF) and the Monitor
    ///   ($F800-$FFFF); $C000-$C0FF is soft switches and never reads as ROM, so it is zero. The II and II Plus's is
    ///   <see cref="BuildBoardSystem"/>'s 12 KiB, with their own character generator.
    ///  </para>
    /// </remarks>
    /// <param name="model">The model.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM.</param>
    /// <param name="basicSource">The AppleSoft listing used to build the ROM.</param>
    /// <param name="launchSources">The launch's system ROM assembly handoffs.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    /// <exception cref="FileNotFoundException">A source is missing.</exception>
    internal static Apple2Roms BuildRoms(
        Apple2Model model,
        string? directory = null,
        bool autostart = false,
        BasicSourceKind basicSource = BasicSourceKind.Native,
        Apple2LaunchRomSources? launchSources = null)
    {
        string roms = Apple2Directory(directory);
        if (launchSources?.Matches(roms, model, autostart, basicSource) != true) { launchSources = null; }
        if (!model.IsIIe())
        {
            AssemblyResult glyphs = AssembleCharacterGenerator(CharacterGeneratorPath(roms), model);
            return Apple2Roms.FromBoardChips(
                BuildBoardSystem(model, autostart, roms, basicSource: basicSource, launchSources: launchSources),
                glyphs.Sections[0].Bytes.Span);
        }

        string[] paths = IIePaths(model, roms, basicSource);
        AssemblyResult[] built = ParallelRomBuild.InOrder(
            () => AssembleSystem(paths[0], FirmwareOrigin, FirmwareSize, model),
            () => AssembleSystem(paths[1], MonitorOrigin, MonitorSize, model, launchAssembly: launchSources?.Monitor),
            () => AssembleAppleSoft(paths[2], model, launchSources?.AppleSoft),
            () => AssembleCharacterGenerator(paths[3], model));

        byte[] system = new byte[SystemRomSize];
        Place(system, built[0]);
        Place(system, built[1]);
        AppleSoftImage(built[2]).Span.CopyTo(system.AsSpan(AppleSoftOrigin - SystemRomOrigin));
        return new(system, built[3].Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Gets the sources an IIe's ROMs are built from: the internal firmware's, the Monitor's, AppleSoft's and the character
    ///  generator's.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="basicSource">The AppleSoft listing used to build the ROM.</param>
    /// <returns>The four paths.</returns>
    internal static string[] IIePaths(Apple2Model model, string? directory, BasicSourceKind basicSource)
    {
        string roms = Apple2Directory(directory);
        return [FirmwarePath(model, roms), Path.Join(roms, "System", "Monitor.asm"), AppleSoftPath(roms, basicSource), CharacterGeneratorPath(roms)];
    }

    /// <summary>
    ///  Builds the 12 KiB system ROM of an Apple II or II Plus, $D000-$FFFF, from the SDK's sources, as its chips
    ///  hold it: AppleSoft and the Autostart Monitor for the II Plus; Integer BASIC and the original or Autostart
    ///  Monitor for the II, whose $D000-$DFFF sockets are empty ($FF). A firmware card holds the other model's.
    /// </summary>
    /// <param name="model">The II or II Plus.</param>
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="programmersAid">For the II, whether its D0 socket holds Programmer's Aid #1.</param>
    /// <param name="basicSource">The AppleSoft listing used to build the ROM.</param>
    /// <param name="launchSources">The launch's system ROM assembly handoffs.</param>
    /// <returns>The 12 KiB.</returns>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static byte[] BuildBoardSystem(
        Apple2Model model,
        bool autostart,
        string? directory = null,
        bool programmersAid = false,
        BasicSourceKind basicSource = BasicSourceKind.Native,
        Apple2LaunchRomSources? launchSources = null)
    {
        string roms = Apple2Directory(directory);
        if (launchSources?.Matches(roms, model, autostart, basicSource) != true) { launchSources = null; }
        byte[] system = new byte[BoardRomSize];
        system.AsSpan().Fill(0xFF);
        if (model == Apple2Model.IIPlus)
        {
            AppleSoftImage(AssembleAppleSoft(AppleSoftPath(roms, basicSource), model, launchSources?.AppleSoft))
                .Span
                .CopyTo(system.AsSpan(AppleSoftOrigin - BoardRomOrigin));
        }
        else
        {
            AssembleIntegerBasic(IntegerBasicPath(roms)).Sections[0].Bytes.Span
                .CopyTo(system.AsSpan(IntegerBasicOrigin - BoardRomOrigin));

            if (programmersAid)
            {
                AssembleProgrammersAid(ProgrammersAidPath(roms)).Sections[0].Bytes.Span
                    .CopyTo(system.AsSpan(ProgrammersAidOrigin - BoardRomOrigin));
            }
        }

        string monitorPath = Path.Join(roms, "System", "Monitor.asm");
        AssemblyResult monitor = AssembleSystem(monitorPath, MonitorOrigin, MonitorSize, model, autostart, launchAssembly: launchSources?.Monitor);
        monitor.Sections[0].Bytes.Span.CopyTo(system.AsSpan(MonitorOrigin - BoardRomOrigin));
        return system;
    }

    /// <summary>
    ///  Gets the root of the Apple II's Integer BASIC ROM source.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>IntegerBasic.asm</c>.</returns>
    internal static string IntegerBasicPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "IntegerBasic", "IntegerBasic.asm");

    /// <summary>
    ///  Gets the symbol files of the II, II Plus, IIe, IIc and IIgs's system ROMs.
    /// </summary>
    internal static RomSymbolSet Apple2Symbols { get; } = new(
        Path.Join("System", "Symbols"),
        ["II", "IIPlus", "Original", "Enhanced", "IIc255", "IIc0", "IIc3", "IIc4", "IIcPlus", "IIgs0", "IIgs1", "IIgs3", "IIgs"],
        static directory =>
        [
            Path.Join(Apple2Directory(directory), "System", "Monitor.asm"),
            FirmwarePath(Apple2Model.IIe, directory),
            FirmwarePath(Apple2Model.IIeEnhanced, directory),
            AppleSoftPath(directory),
            IntegerBasicPath(directory),
            ProgrammersAidPath(directory),
            Apple2cFirmwarePath(directory),
            Apple2cSecondBankPath(directory),

            // ROM 03 has all that the others have.
            .. Apple2gsRomSource.For(Apple2gsRomVersion.Rom03, directory).Select(source => source.Path)
        ],
        new()
        {
            ["apple2-ii"] = "II",
            ["apple2-iiplus"] = "IIPlus",
            ["apple2-iie"] = "Original",
            ["apple2-iie-enhanced"] = "Enhanced",
            ["apple2-iic"] = "IIc4",
            ["apple2-iic-plus"] = "IIcPlus",
            ["apple2gs"] = "IIgs1",
            ["apple2gs-rom03"] = "IIgs3"
        })
    {
        // The original IIe's AppleSoft is the II Plus's too, and the IIc's version 4's Monitor is version 3's too.
        Nearness = static (other, variant) => other switch
        {
            "Original" when variant is "II" or "IIPlus" => 1,
            "IIc4" when variant.StartsWith("IIc", StringComparison.Ordinal) => 1,
            "IIgs" when variant.StartsWith("IIgs", StringComparison.Ordinal) => 1,
            _ when other.StartsWith("IIgs", StringComparison.Ordinal) && variant.StartsWith("IIgs", StringComparison.Ordinal) => 2,
            _ when other.StartsWith("IIc", StringComparison.Ordinal) && variant.StartsWith("IIc", StringComparison.Ordinal) => 2,
            _ => 3
        }
    };

    /// <summary>
    ///  Gets the native AppleSoft source or the selectable MACRO-10 overlay.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <param name="source">Which AppleSoft source to use.</param>
    /// <returns>The source path.</returns>
    internal static string AppleSoftPath(string? directory = null, BasicSourceKind source = BasicSourceKind.Native)
    {
        string file;
        if (source == BasicSourceKind.Native)
        {
            file = "AppleSoft.asm";
        }
        else if (source == BasicSourceKind.Macro10)
        {
            file = "applesoft.mac";
        }
        else
        {
            throw new ArgumentOutOfRangeException(nameof(source));
        }

        return Path.Join(Apple2Directory(directory), "AppleSoft", file);
    }

    /// <summary>
    ///  Assembles the Apple II's Integer BASIC ROM, $E000-$F7FF, byte-identical to its chips 341-0001 to 341-0003.
    /// </summary>
    /// <param name="path">The <c>IntegerBasic.asm</c> source.</param>
    /// <param name="forFix">
    ///  Whether to build the 1983 DOS 3.3 System Master's Integer BASIC, given to the source as <c>FORFIX</c>, which
    ///  fixes FOR's removal of an older loop for the same variable.
    /// </param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleIntegerBasic(string path, bool forFix = false)
    {
        Dictionary<string, long> symbols = new() { ["FORFIX"] = forFix ? 1 : 0 };
        return AssembleSystem(path, IntegerBasicOrigin, IntegerBasicSize, Apple2Model.II, symbols: symbols);
    }

    /// <summary>
    ///  Gets the root of Programmer's Aid #1's source.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>ProgrammersAid.asm</c>.</returns>
    internal static string ProgrammersAidPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "ProgrammersAid", "ProgrammersAid.asm");

    /// <summary>
    ///  Assembles Programmer's Aid #1, $D000-$D7FF, byte-identical to its chip, 341-0016.
    /// </summary>
    /// <param name="path">The <c>ProgrammersAid.asm</c> source.</param>
    /// <param name="ramTestFix">
    ///  Whether to build the 1983 DOS 3.3 System Master's, given to the source as <c>RAMTESTFIX</c>, whose RAM test
    ///  prints a byte where the chip jumps to $02CB.
    /// </param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleProgrammersAid(string path, bool ramTestFix = false)
    {
        Dictionary<string, long> symbols = new() { ["RAMTESTFIX"] = ramTestFix ? 1 : 0 };
        return AssembleSystem(path, ProgrammersAidOrigin, ProgrammersAidSize, Apple2Model.II, symbols: symbols);
    }

    /// <summary>
    ///  Builds the Disk II controller's ROMs from the SDK's sources, byte-identical to its chips.
    /// </summary>
    /// <param name="sectors">16 for the 341-0027 and 341-0028 chips, 13 for 341-0009 and 341-0010.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The firmware.</returns>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="sectors"/> is not 13 or 16.</exception>
    /// <exception cref="InvalidDataException">A source has errors.</exception>
    internal static DiskIIFirmware BuildDiskII(int sectors, string? directory = null)
    {
        if (sectors is not (13 or 16)) { throw new ArgumentOutOfRangeException(nameof(sectors)); }
        AssemblyResult[] built = ParallelRomBuild.InOrder(
            () => AssembleDiskII(DiskIIPath($"Boot{sectors}.asm", directory), DiskIIOrigin),
            () => AssembleDiskII(DiskIIPath($"Sequencer{sectors}.asm", directory), origin: 0));

        return new(built[0].Sections[0].Bytes.Span, built[1].Sections[0].Bytes.Span, P6PromLayout.Raw);
    }

    /// <summary>
    ///  Builds one of the Disk II controller's chips from its source.
    /// </summary>
    /// <param name="sectors">16 or 13.</param>
    /// <param name="boot">Whether it is the boot ROM (P5) rather than the sequencer (P6).</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>Its 256 bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] AssembleDiskIIChip(int sectors, bool boot, string? directory = null) =>
        AssembleDiskII(DiskIIChipPath(sectors, boot, directory), boot ? DiskIIOrigin : 0)
            .Sections[0]
            .Bytes
            .ToArray();

    /// <summary>
    ///  Gets the path of the source of one of the Disk II card's chips.
    /// </summary>
    /// <param name="sectors">16 or 13.</param>
    /// <param name="boot">Whether it is the boot ROM rather than the sequencer's.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path.</returns>
    internal static string DiskIIChipPath(int sectors, bool boot, string? directory = null) =>
        DiskIIPath($"{(boot ? "Boot" : "Sequencer")}{sectors}.asm", directory);

    /// <summary>
    ///  Builds the EPROM of Apple's 3.5 controller (341-0438-A), from the source that assembles to the same bytes.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The assembly, whose one section is the EPROM, at $8000 in the card's address space.</returns>
    internal static AssemblyResult AssembleSuperDrive(string? directory = null)
    {
        string path = Path.Join(Apple2Directory(directory), "Disk35", "Disk35Controller.asm");
        AssemblyOptions options = new(ProcessorVariant.Wdc65C02, SuperDriveOrigin, Apple2SuperDriveCard.RomSize)
        {
            SourceResolver = new SdkSourceResolver()
        };

        // Not AssembleForMachine, which refuses 65816 source: the slot firmware has a IIgs's transfers in it, which only
        // the Apple IIgs reaches.
        AssemblyResult result = AssembleAnyCpu(new AssemblySource(SdkFiles.ReadAllText(path), path), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Builds the Super Serial Card's ROM (341-0065-A), from the source that assembles to the same bytes.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>
    ///  The assembly, whose one section is the ROM: the seven pages that run at $C800 and the card's page, for $C700.
    /// </returns>
    internal static AssemblyResult AssembleSuperSerial(string? directory = null)
    {
        string path = Path.Join(Apple2Directory(directory), "SuperSerial", "SuperSerialCard.asm");
        AssemblyOptions options = new(ProcessorVariant.Mos6502, SuperSerialOrigin, Apple2SuperSerialCard.RomSize)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = AssembleAnyCpu(new AssemblySource(SdkFiles.ReadAllText(path), path), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Adds the source of the Super Serial Card's firmware: its seven shared pages, and its own page in every slot.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="firmware">What <see cref="AssembleSuperSerial"/> built.</param>
    internal static void AddSuperSerial(DebugInfo debug, AssemblyResult firmware)
    {
        const int Page = 0xC700;
        debug.Add(new SourceMapModule(
            firmware,
            Apple2MemoryArea.CardRom,
            wholeImage: true,
            range: (SuperSerialOrigin, SuperSerialOrigin + 0x6FF)));

        for (int slot = 1; slot <= 7; slot++)
        {
            debug.Add(new SourceMapModule(
                firmware,
                Apple2MemoryArea.Slot1Rom + (slot - 1),
                relocation: (0xC000 | (slot << 8)) - Page,
                wholeImage: true,
                range: (Page, Page + 0xFF)));
        }
    }

    /// <summary>
    ///  Builds the Videoterm's firmware, version 2.4, and its character generator, from the sources that assemble to the
    ///  same bytes as Videx's.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>
    ///  The assemblies. The firmware's one section is the three pages that run at $C800 and the card's page, for $C300.
    /// </returns>
    internal static (AssemblyResult Firmware, AssemblyResult Characters) AssembleVideoterm(string? directory = null)
    {
        return (
            Assemble("VideotermCard.asm", VideotermOrigin, Apple2VideotermCard.RomSize),
            Assemble("VideotermCharacters.asm", 0, Apple2VideotermCard.CharacterRomSize));

        AssemblyResult Assemble(string file, int origin, int size)
        {
            string path = Path.Join(Apple2Directory(directory), "Videoterm", file);
            AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
            {
                SourceResolver = new SdkSourceResolver()
            };

            AssemblyResult result = AssembleAnyCpu(new AssemblySource(SdkFiles.ReadAllText(path), path), options);
            return result.Success
                ? result
                : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        }
    }

    /// <summary>
    ///  Adds the source of the Videoterm's firmware: its three shared pages, and its own page, which answers in slot 3 and
    ///  after them too.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="firmware">The firmware that <see cref="AssembleVideoterm"/> built.</param>
    internal static void AddVideoterm(DebugInfo debug, AssemblyResult firmware)
    {
        const int Page = 0xC300;
        const int SharedPage = 0xCB00;
        debug.Add(new SourceMapModule(
            firmware,
            Apple2MemoryArea.CardRom,
            wholeImage: true,
            range: (VideotermOrigin, SharedPage - 1)));

        debug.Add(new SourceMapModule(
            firmware,
            Apple2MemoryArea.Slot3Rom,
            wholeImage: true,
            range: (Page, Page + 0xFF)));
    }

    /// <summary>
    ///  Builds the SDK's own firmware for the Grappler+.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The assembly of each of the ROM's two banks, which run at the same addresses.</returns>
    internal static (AssemblyResult Bank1, AssemblyResult Bank2) AssembleGrappler(string? directory = null)
    {
        return (Assemble("GrapplerCard.asm"), Assemble("GrapplerBank2.asm"));

        AssemblyResult Assemble(string file)
        {
            string path = Path.Join(Apple2Directory(directory), "Grappler", file);
            AssemblyOptions options = new(ProcessorVariant.Mos6502, GrapplerOrigin, GrapplerBankSize)
            {
                SourceResolver = new SdkSourceResolver()
            };

            AssemblyResult result = AssembleAnyCpu(new AssemblySource(SdkFiles.ReadAllText(path), path), options);
            return result.Success
                ? result
                : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        }
    }

    /// <summary>
    ///  Gets the Grappler+'s 4K ROM, one bank after the other.
    /// </summary>
    /// <param name="firmware">What <see cref="AssembleGrappler"/> built.</param>
    /// <returns>The ROM.</returns>
    internal static byte[] GrapplerRom((AssemblyResult Bank1, AssemblyResult Bank2) firmware) =>
        [.. firmware.Bank1.Sections[0].Bytes.Span, .. firmware.Bank2.Sections[0].Bytes.Span];

    /// <summary>
    ///  Adds the source of the Grappler+'s firmware: each of its banks in the shared space while the card shows that one
    ///  there, and the first 256 bytes of bank 1 as the card's page in every slot.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="firmware">What <see cref="AssembleGrappler"/> built.</param>
    internal static void AddGrappler(DebugInfo debug, (AssemblyResult Bank1, AssemblyResult Bank2) firmware)
    {
        debug.Add(new SourceMapModule(firmware.Bank1, Apple2MemoryArea.CardRom, wholeImage: true));
        debug.Add(new SourceMapModule(firmware.Bank2, Apple2MemoryArea.CardRom, wholeImage: true));
        for (int slot = 1; slot <= 7; slot++)
        {
            debug.Add(new SourceMapModule(
                firmware.Bank1,
                Apple2MemoryArea.Slot1Rom + (slot - 1),
                relocation: (0xC000 | (slot << 8)) - GrapplerOrigin,
                wholeImage: true,
                range: (GrapplerOrigin, GrapplerOrigin + 0xFF)));
        }
    }

    /// <summary>
    ///  Builds the firmware of Apple's Apple II SCSI Card, revision C (341-0437-A).
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The assembly of each of the ROM's sixteen banks, which run at the same addresses.</returns>
    internal static IReadOnlyList<AssemblyResult> AssembleScsi(string? directory = null)
    {
        SdkSourceResolver resolver = new();
        return ParallelRomBuild.InOrder<AssemblyResult>([.. s_scsiBanks.Select((name, bank) => (Func<AssemblyResult>)(() => Assemble(name, bank)))]);

        AssemblyResult Assemble(string name, int bank)
        {
            string path = Path.Join(Apple2Directory(directory), "Scsi", $"{name}.asm");
            AssemblyOptions options = new("W65C816", ScsiOrigin, ScsiBankSize)
            {
                SourceResolver = resolver,
                PredefinedSymbols = new Dictionary<string, long> { ["SECOND_COPY"] = bank == 8 ? 1 : 0 }
            };

            AssemblyResult result = AssembleAnyCpu(new AssemblySource(SdkFiles.ReadAllText(path), path), options);
            return result.Success
                ? result
                : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        }
    }

    /// <summary>
    ///  Gets the Apple II SCSI Card's 16K ROM, its banks one after the other.
    /// </summary>
    /// <param name="firmware">What <see cref="AssembleScsi"/> built.</param>
    /// <returns>The ROM.</returns>
    internal static byte[] ScsiRom(IReadOnlyList<AssemblyResult> firmware) =>
        [.. firmware.SelectMany(bank => bank.Sections[0].Bytes.ToArray())];

    /// <summary>
    ///  Adds the source of the Apple II SCSI Card's firmware: each of its banks in the shared space while the card shows
    ///  that one there, and the first 256 bytes of bank 0 as the card's page in every slot.
    /// </summary>
    /// <param name="debug">The debug information.</param>
    /// <param name="firmware">What <see cref="AssembleScsi"/> built.</param>
    internal static void AddScsi(DebugInfo debug, IReadOnlyList<AssemblyResult> firmware)
    {
        const int Page = 0xC700;
        const int RestOfBank0 = 0xCD00;
        debug.Add(new SourceMapModule(
            firmware[0],
            Apple2MemoryArea.CardRom,
            wholeImage: true,
            range: (RestOfBank0, ScsiOrigin + ScsiBankSize - 1)));

        // Bank 8, bank 0's second copy, has only the page to give.
        foreach (AssemblyResult bank in firmware.Skip(1).Where((_, index) => index != 7))
        {
            debug.Add(new SourceMapModule(bank, Apple2MemoryArea.CardRom, wholeImage: true));
        }

        for (int slot = 1; slot <= 7; slot++)
        {
            debug.Add(new SourceMapModule(
                firmware[0],
                Apple2MemoryArea.Slot1Rom + (slot - 1),
                relocation: (0xC000 | (slot << 8)) - Page,
                wholeImage: true,
                range: (Page, Page + 0xFF)));
        }
    }

    /// <summary>
    ///  Gets a Disk II ROM source.
    /// </summary>
    /// <param name="file">The file, such as <c>Boot16.asm</c>.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path.</returns>
    internal static string DiskIIPath(string file, string? directory = null) =>
        Path.Join(Apple2Directory(directory), "DiskII", file);

    /// <summary>
    ///  Gets a DOS 3.3 source.
    /// </summary>
    /// <param name="file">The file, such as <c>Dos33.asm</c> or <c>Dos32.asm</c>.</param>
    /// <param name="directory">The SDK source directory; by default the copy beside the host.</param>
    /// <returns>The path, in the <c>Dos</c> folder, which holds both versions' sources.</returns>
    internal static string DosPath(string file, string? directory = null) =>
        Path.Join(Apple2Directory(directory), "Dos", file);

    /// <summary>
    ///  Assembles DOS 3.3: the System Master's image at $1B00, or DOS where it runs at $9D00.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   1983 is the DOS on the 680-0210-A System Master; 1980 is the one on the 680-0051 masters. DOS 3.2's
    ///   source (<c>Dos32.asm</c>) builds the same way and ignores the year.
    ///  </para>
    /// </remarks>
    /// <param name="path">The <c>Dos33.asm</c> source.</param>
    /// <param name="master">
    ///  Whether to build the master's image, with its relocator, rather than the running copy.
    /// </param>
    /// <param name="year">1983 or 1980: which DOS 3.3 to build.</param>
    /// <param name="launchAssembly">The launch's handoff for this assembly.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDos(string path, bool master, int year = 1983, PackagedRomAssembly? launchAssembly = null)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> predefined = new() { ["MASTER"] = master ? 1 : 0, ["YEAR"] = year };
        return AssembleRomText(
            full,
            master ? DosMasterOrigin : DosOrigin,
            master ? DosMasterSize : DosSize,
            new SdkSourceResolver(),
            predefined,
            launchAssembly);
    }

    /// <summary>
    ///  Assembles a part of Microsoft's CP/M for the Z-80 SoftCard, from the <c>SoftCard</c> folder: the boot sector
    ///  (<c>CpmBootSector.asm</c>) at $0800, the 6502's half of the BIOS (<c>CpmLoader.asm</c>) at $0A00, or the Z80's
    ///  (<c>CpmBios.asm</c>) at the Z80's $AA00.
    /// </summary>
    /// <param name="part">Which part.</param>
    /// <param name="version220B">Whether to build version 2.20B rather than 2.20; the boot sector is the same.</param>
    /// <param name="directory">The SDK source directory; by default the copy beside the host.</param>
    /// <returns>The assembly, one section that fills the part's sectors.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or doesn't fill the part's sectors.</exception>
    internal static AssemblyResult AssembleSoftCardCpm(SoftCardCpmPart part, bool version220B, string? directory = null)
    {
        (string file, int origin, int size) = part switch
        {
            SoftCardCpmPart.BootSector => ("CpmBootSector.asm", 0x0800, 0x0100),
            SoftCardCpmPart.Loader => ("CpmLoader.asm", 0x0A00, 0x0A00),
            SoftCardCpmPart.Bios => ("CpmBios.asm", 0xAA00, 0x0600),
            _ => throw new ArgumentOutOfRangeException(nameof(part), part, "Unknown part of the SoftCard's CP/M.")
        };

        string path = Path.GetFullPath(Path.Join(Apple2Directory(directory), "SoftCard", file));
        Dictionary<string, long> predefined = new() { ["VERSION_220B"] = version220B ? 1 : 0 };
        AssemblyResult result = AssembleRomText(path, origin, size, new SdkSourceResolver(), predefined, launchAssembly: null);
        return result.Sections is [AssemblySection section] && section.Origin == origin && section.Size == size
            ? result
            : throw new InvalidDataException($"{file} must fill ${origin:X4}-${origin + size - 1:X4}.");
    }

    /// <summary>
    ///  Assembles a Disk II ROM source: a boot ROM at $C600 or a sequencer at 0.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="origin">Its first address.</param>
    /// <returns>The 256-byte assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleDiskII(string path, int origin)
    {
        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, DiskIIRomSize)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(SdkFiles.ReadAllText(full), full), options);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Gets the video ROM's source, which builds either model's chip.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path.</returns>
    internal static string CharacterGeneratorPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "CharacterGenerator.asm");

    /// <summary>
    ///  Assembles the character generator for a model: 342-0133 for the original IIe, 342-0265 for the Enhanced
    ///  IIe, 7341-0036 for the II and II Plus.
    /// </summary>
    /// <param name="path">The <c>CharacterGenerator.asm</c> source.</param>
    /// <param name="model">The model, given to the source as <c>IIBOARD</c> and <c>ENHANCED</c>.</param>
    /// <returns>The assembly: 4 KiB for the IIe, 2 KiB for the II and II Plus.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleCharacterGenerator(string path, Apple2Model model) =>
        AssembleSystem(path, origin: 0, model.IsIIe() ? CharacterGeneratorSize : BoardCharacterGeneratorSize, model);

    /// <summary>
    ///  Assembles the Apple IIgs's character generator, byte-identical to its 344S0047.
    /// </summary>
    /// <param name="path">The <c>CharacterGenerator.asm</c> source.</param>
    /// <returns>The assembly: 16 KiB, 2 KiB for each language.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsCharacterGenerator(string path) =>
        AssembleSystem(
            path,
            origin: 0,
            Apple2gsVideo.CharacterRomSize,
            Apple2Model.IIeEnhanced,
            symbols: new Dictionary<string, long> { ["IIGS"] = 1 });

    /// <summary>
    ///  Gets the internal firmware source for a model; the Enhanced IIe rewrote nearly all of it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path.</returns>
    internal static string FirmwarePath(Apple2Model model, string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", model.IsEnhanced() ? "Firmware.Enhanced.asm" : "Firmware.Original.asm");

    /// <summary>
    ///  Assembles one of the SDK's native system ROM sources for a model.
    /// </summary>
    /// <param name="path">The source.</param>
    /// <param name="origin">Its first address.</param>
    /// <param name="size">Its size.</param>
    /// <param name="model">
    ///  The model, given to the source as <c>ENHANCED</c> (the Enhanced IIe), <c>IIBOARD</c> (the II and II Plus) and
    ///  <c>MONITOR</c> (0 for the II's original Monitor, 1 for the Autostart Monitor, 2 for the IIe's).
    /// </param>
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM; the II Plus's always is.</param>
    /// <param name="symbols">More predefined symbols, such as <c>FORFIX</c> for Integer BASIC.</param>
    /// <param name="launchAssembly">The launch's handoff for this assembly.</param>
    /// <returns>The assembly, byte-identical to that part of the model's ROM.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleSystem(
        string path,
        int origin,
        int size,
        Apple2Model model,
        bool autostart = false,
        IReadOnlyDictionary<string, long>? symbols = null,
        PackagedRomAssembly? launchAssembly = null)
    {
        string full = Path.GetFullPath(path);
        int monitor = model.IsIIe() ? 2 : model == Apple2Model.IIPlus || autostart ? 1 : 0;
        Dictionary<string, long> predefined = new()
        {
            ["ENHANCED"] = model == Apple2Model.IIeEnhanced ? 1 : 0,
            ["IIBOARD"] = model.IsIIe() ? 0 : 1,
            ["MONITOR"] = monitor
        };

        foreach ((string name, long value) in symbols ?? new Dictionary<string, long>())
        {
            predefined[name] = value;
        }

        return AssembleRomText(full, origin, size, new SdkSourceResolver(SdkFiles.IsUsers(full)), predefined, launchAssembly);
    }

    /// <summary>
    ///  Assembles an Apple IIc's Monitor, or the IIc Plus's, byte-identical to $F800-$FFFF of the ROM's first bank.
    /// </summary>
    /// <param name="path">The <c>Monitor.asm</c> source.</param>
    /// <param name="romVersion">
    ///  The ROM's version byte, as <see cref="Apple2Roms.Version"/> gives it, given to the source as <c>ROM_VERSION</c>.
    /// </param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2cMonitor(string path, byte romVersion)
    {
        Dictionary<string, long> predefined = new()
        {
            ["MONITOR"] = 3,
            ["ROM_VERSION"] = romVersion
        };

        return AssembleRomText(
            Path.GetFullPath(path),
            MonitorOrigin,
            MonitorSize,
            new SdkSourceResolver(SdkFiles.IsUsers(path)),
            predefined,
            launchAssembly: null);
    }

    /// <summary>
    ///  Gets the root of the Apple IIc firmware's source.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2cFirmware.asm</c>.</returns>
    internal static string Apple2cFirmwarePath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2cFirmware.asm");

    /// <summary>
    ///  Assembles the firmware of an Apple IIc or the IIc Plus, byte-identical to $C100-$CFFF of the ROM, of its first
    ///  bank from the second ROM on (<see cref="AssembleApple2cSecondBank"/> has the second).
    /// </summary>
    /// <param name="path">The <c>Apple2cFirmware.asm</c> source.</param>
    /// <param name="romVersion">
    ///  The ROM's version byte, as <see cref="Apple2Roms.Version"/> gives it, given to the source as <c>ROM_VERSION</c>.
    /// </param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or there is no such ROM.</exception>
    internal static AssemblyResult AssembleApple2cFirmware(string path, byte romVersion) =>
        AssembleRomText(
            Path.GetFullPath(path),
            FirmwareOrigin,
            FirmwareSize,
            new SdkSourceResolver(SdkFiles.IsUsers(path)),
            new Dictionary<string, long> { ["ROM_VERSION"] = romVersion },
            launchAssembly: null);

    /// <summary>
    ///  Gets the root of the source of the later Apple IIc ROMs' second bank.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2cSecondBank.asm</c>.</returns>
    internal static string Apple2cSecondBankPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2cSecondBank.asm");

    /// <summary>
    ///  Assembles the second bank of an Apple IIc ROM that has two, byte-identical to its $C100-$FFFF.
    /// </summary>
    /// <param name="path">The <c>Apple2cSecondBank.asm</c> source.</param>
    /// <param name="romVersion">
    ///  The ROM's version byte, as <see cref="Apple2Roms.Version"/> gives it, given to the source as <c>ROM_VERSION</c>.
    /// </param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors, or it has no second bank for that ROM.</exception>
    internal static AssemblyResult AssembleApple2cSecondBank(string path, byte romVersion) =>
        AssembleRomText(
            Path.GetFullPath(path),
            FirmwareOrigin,
            Apple2cSecondBankSize,
            new SdkSourceResolver(SdkFiles.IsUsers(path)),
            new Dictionary<string, long> { ["ROM_VERSION"] = romVersion },
            launchAssembly: null);

    /// <summary>
    ///  Builds an Apple IIc's ROMs, or the IIc Plus's, from the SDK's sources.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Everything a program can read is as the chips have it. The first bank's <c>$C000-$C0FF</c>, whose addresses are the
    ///   switches', is zero, though the IIc's chips have Apple's copyright there. The character generator is the Enhanced
    ///   IIe's.
    ///  </para>
    /// </remarks>
    /// <param name="romVersion">The ROM's version byte, as <see cref="Apple2Roms.Version"/> gives it.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The ROMs, with a second bank but for the first ROM's.</returns>
    /// <exception cref="InvalidDataException">A source has errors, or there is no such ROM.</exception>
    /// <exception cref="FileNotFoundException">A source is missing.</exception>
    internal static Apple2Roms BuildApple2cRoms(byte romVersion, string? directory = null)
    {
        (AssemblyResult firmware, AssemblyResult appleSoft, AssemblyResult monitor, AssemblyResult? second) =
            AssembleApple2c(romVersion, directory);

        AssemblyResult characters = AssembleCharacterGenerator(CharacterGeneratorPath(directory), Apple2Model.IIeEnhanced);
        byte[] system = new byte[second is null ? SystemRomSize : 2 * SystemRomSize];
        Place(system, firmware);
        Place(system, monitor);
        AppleSoftImage(appleSoft).Span.CopyTo(system.AsSpan(AppleSoftOrigin - SystemRomOrigin));
        second?.Sections[0].Bytes.Span.CopyTo(system.AsSpan(SystemRomSize + FirmwareOrigin - SystemRomOrigin));
        return new(system, characters.Sections[0].Bytes.Span);
    }

    /// <summary>
    ///  Assembles the parts of an Apple IIc's system ROM, or the IIc Plus's.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte, as <see cref="Apple2Roms.Version"/> gives it.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The first bank's three parts, and the second bank, or null for the first ROM, which has one.</returns>
    /// <exception cref="InvalidDataException">A source has errors, or there is no such ROM.</exception>
    /// <exception cref="FileNotFoundException">A source is missing.</exception>
    internal static (AssemblyResult Firmware, AssemblyResult AppleSoft, AssemblyResult Monitor, AssemblyResult? SecondBank) AssembleApple2c(
        byte romVersion,
        string? directory = null)
    {
        Func<AssemblyResult>[] first =
        [
            () => AssembleApple2cFirmware(Apple2cFirmwarePath(directory), romVersion),
            () => AssembleApple2cAppleSoft(AppleSoftPath(directory), romVersion),
            () => AssembleApple2cMonitor(Path.Join(Apple2Directory(directory), "System", "Monitor.asm"), romVersion)
        ];

        // The first ROM alone has one bank.
        AssemblyResult[] built = romVersion == 0xFF
            ? ParallelRomBuild.InOrder(first)
            : ParallelRomBuild.InOrder([.. first, () => AssembleApple2cSecondBank(Apple2cSecondBankPath(directory), romVersion)]);

        return (built[0], built[1], built[2], built.Length > first.Length ? built[^1] : null);
    }

    /// <summary>
    ///  Checks that the SDK has every source <see cref="BuildApple2cRoms"/> needs, without building the ROMs.
    /// </summary>
    /// <param name="romVersion">The ROM's version, at $FBBF.</param>
    /// <param name="directory">The SDK ROM directory, or null for the copy beside the host.</param>
    /// <exception cref="MissingSourceException">The SDK lacks one.</exception>
    /// <exception cref="ArgumentException">The folder that <paramref name="directory"/> names lacks one.</exception>
    internal static void RequireApple2cSources(byte romVersion, string? directory = null)
    {
        List<string> paths =
        [
            Apple2cFirmwarePath(directory),
            AppleSoftPath(directory),
            Path.Join(Apple2Directory(directory), "System", "Monitor.asm"),
            CharacterGeneratorPath(directory)
        ];

        if (romVersion != 0xFF) { paths.Add(Apple2cSecondBankPath(directory)); }
        if (paths.Find(path => !SdkFiles.Exists(path)) is { } missing)
        {
            throw SdkFiles.NoSource(missing, $"The SDK's {Path.GetFileName(missing)} is missing: set sdkRoms or roms.");
        }
    }

    /// <summary>
    ///  The size of the later Apple IIc ROMs' second bank, $C100-$FFFF.
    /// </summary>
    internal const int Apple2cSecondBankSize = 0x3F00;

    /// <summary>
    ///  Gets the root of the Apple IIgs Monitor's source.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsMonitor.asm</c>.</returns>
    internal static string Apple2gsMonitorPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsMonitor.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's Monitor, byte-identical to $F800-$FFFF of the ROM's bank $FF, which bank $00 shows
    ///  too.
    /// </summary>
    /// <param name="path">The <c>Apple2gsMonitor.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the Monitor's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsMonitor(string path, Apple2gsRomVersion version) =>
        AssembleApple2gsRom(path, version, MonitorOrigin, MonitorSize);

    /// <summary>
    ///  Gets the root of the Apple IIgs 80-column firmware's source.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsFirmware.asm</c>.</returns>
    internal static string Apple2gsFirmwarePath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsFirmware.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's 80-column firmware, byte-identical to $C300-$C3FF and $C800-$CFFF of the ROM's bank
    ///  $FF, which bank $00 shows too, with zeros in the pages between them.
    /// </summary>
    /// <param name="path">The <c>Apple2gsFirmware.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the firmware's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsFirmware(string path, Apple2gsRomVersion version) =>
        AssembleApple2gsRom(path, version, origin: 0xC300, size: 0x0D00);

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs firmware's functions.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsFunctions.asm</c>.</returns>
    internal static string Apple2gsFunctionsPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsFunctions.asm");

    /// <summary>
    ///  Assembles the Apple IIgs firmware's functions, byte-identical to $86BB-$C0FF of bank $FF of ROM 01, to
    ///  $86CC-$C0FF of ROM 00's, or to $7600-$C0FF of ROM 03's.
    /// </summary>
    /// <param name="path">The <c>Apple2gsFunctions.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>
    ///  The assembly, at the functions' addresses in bank $00; they run in bank $FF, the only one that has them.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsFunctions(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x86CC, size: 0x3A34),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0x7600, size: 0x4B00),
            _ => AssembleApple2gsRom(path, version, origin: 0x86BB, size: 0x3A45)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's serial firmware.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsSerial.asm</c>.</returns>
    internal static string Apple2gsSerialPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsSerial.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's serial firmware, byte-identical to $4800-$55FF and $C100-$C2FF of bank $FF of ROM
    ///  01, to $4B00-$58FF and $C100-$C2FF of ROM 00's, or to $0000-$0F12 and $C100-$C2FF of ROM 03's, with zeros between
    ///  the two.
    /// </summary>
    /// <param name="path">The <c>Apple2gsSerial.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>
    ///  The assembly, at the firmware's addresses in bank $00, which shows slots 1 and 2's ROM pages; the rest is in
    ///  bank $FF alone.
    /// </returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsSerial(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x4B00, size: 0x7800),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0x0000, size: 0xC300),
            _ => AssembleApple2gsRom(path, version, origin: 0x4800, size: 0x7B00)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's 3.5-inch disk firmware.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsDisk35.asm</c>.</returns>
    internal static string Apple2gsDisk35Path(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsDisk35.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's 3.5-inch disk firmware, byte-identical to $5600-$653F of bank $FF of ROM 01, to
    ///  $6500-$73FF of ROM 00's, or to $3C00-$55FF of ROM 03's.
    /// </summary>
    /// <param name="path">The <c>Apple2gsDisk35.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the firmware's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsDisk35(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x6500, size: 0xF00),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0x3C00, size: 0x1A00),
            _ => AssembleApple2gsRom(path, version, origin: 0x5600, size: 0xF40)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's SmartPort firmware.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsSmartPort.asm</c>.</returns>
    internal static string Apple2gsSmartPortPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsSmartPort.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's SmartPort firmware, byte-identical to $6540-$713F of bank $FF of ROM 01, to
    ///  $5900-$64FF of ROM 00's, or to $5600-$63FF of ROM 03's.
    /// </summary>
    /// <param name="path">The <c>Apple2gsSmartPort.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the firmware's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsSmartPort(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x5900, size: 0xC00),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0x5600, size: 0xE00),
            _ => AssembleApple2gsRom(path, version, origin: 0x6540, size: 0xC00)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's self-test.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsSelfTest.asm</c>.</returns>
    internal static string Apple2gsSelfTestPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsSelfTest.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's self-test, byte-identical to $7140-$7FFF of bank $FF of ROM 01, to $7400-$7FFF of
    ///  ROM 00's, or to $6400-$75FF of ROM 03's.
    /// </summary>
    /// <param name="path">The <c>Apple2gsSelfTest.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the self-test's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsSelfTest(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x7400, size: 0xC00),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0x6400, size: 0x1200),
            _ => AssembleApple2gsRom(path, version, origin: 0x7140, size: 0xEC0)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's Memory Manager, RAM disk and Memory Peeker.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsMemory.asm</c>.</returns>
    internal static string Apple2gsMemoryPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsMemory.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's Memory Manager, RAM disk and Memory Peeker, byte-identical to $0000-$1BFF of bank
    ///  $FF of ROM 00 or 01, or to $0000-$1AE6 of bank $FC of ROM 03.
    /// </summary>
    /// <param name="path">The <c>Apple2gsMemory.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the code's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsMemory(string path, Apple2gsRomVersion version) =>
        version == Apple2gsRomVersion.Rom03
            ? AssembleApple2gsRom(path, version, origin: 0x0000, size: 0x1AE7)
            : AssembleApple2gsRom(path, version, origin: 0x0000, size: 0x1C00);

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's AppleTalk code.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsAppleTalk.asm</c>.</returns>
    internal static string Apple2gsAppleTalkPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsAppleTalk.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's AppleTalk code, byte-identical to $1C00-$3DFF of bank $FF of ROM 00 or 01, or to
    ///  $D8F0-$FFFF of bank $FD of ROM 03.
    /// </summary>
    /// <param name="path">The <c>Apple2gsAppleTalk.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the code's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsAppleTalk(string path, Apple2gsRomVersion version) =>
        version == Apple2gsRomVersion.Rom03
            ? AssembleApple2gsRom(path, version, origin: 0xD8F0, size: 0x2710)
            : AssembleApple2gsRom(path, version, origin: 0x1C00, size: 0x2200);

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's sound tools.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsSound.asm</c>.</returns>
    internal static string Apple2gsSoundPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsSound.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's sound tools, byte-identical to $3E00-$47FF of bank $FF of ROM 01, to $3E00-$4AFF of
    ///  ROM 00's, or to $CB53-$D6B1 of bank $FC of ROM 03.
    /// </summary>
    /// <param name="path">The <c>Apple2gsSound.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the code's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsSound(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x3E00, size: 0xD00),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0xCB53, size: 0xB5F),
            _ => AssembleApple2gsRom(path, version, origin: 0x3E00, size: 0xA00)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's Toolbox in bank $FE.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsToolbox.asm</c>.</returns>
    internal static string Apple2gsToolboxPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsToolbox.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's Toolbox in bank $FE, byte-identical to all of that bank.
    /// </summary>
    /// <param name="path">The <c>Apple2gsToolbox.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the bank's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsToolbox(string path, Apple2gsRomVersion version) =>
        AssembleApple2gsRom(path, version, origin: 0x0000, size: 0x10000);

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's Apple Desktop Bus tools.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsAdb.asm</c>.</returns>
    internal static string Apple2gsAdbPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsAdb.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's Apple Desktop Bus tools, byte-identical to $8000-$86BA of bank $FF of ROM 01, to
    ///  $8000-$86CB of ROM 00's, or to $D6B2-$DBDE of bank $FC of ROM 03.
    /// </summary>
    /// <param name="path">The <c>Apple2gsAdb.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the tools' addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsAdb(string path, Apple2gsRomVersion version) =>
        version switch
        {
            Apple2gsRomVersion.Rom00 => AssembleApple2gsRom(path, version, origin: 0x8000, size: 0x6CC),
            Apple2gsRomVersion.Rom03 => AssembleApple2gsRom(path, version, origin: 0xD6B2, size: 0x52D),
            _ => AssembleApple2gsRom(path, version, origin: 0x8000, size: 0x6BB)
        };

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's keyboard microcontroller.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsMicrocontroller.asm</c>.</returns>
    internal static string Apple2gsMicrocontrollerPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsMicrocontroller.asm");

    /// <summary>
    ///  Assembles the firmware of the Apple IIgs's keyboard microcontroller, byte-identical to the 3 KB of the 341S0345
    ///  or the 4 KB of ROM 03's 341S0632-2.
    /// </summary>
    /// <param name="path">The <c>Apple2gsMicrocontroller.asm</c> source.</param>
    /// <param name="version">The machine's ROM. ROM 00's machine has ROM 01's chip.</param>
    /// <returns>The assembly, at the microcontroller's own addresses.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsMicrocontroller(string path, Apple2gsRomVersion version) =>
        version == Apple2gsRomVersion.Rom03
            ? AssembleApple2gsRom(path, version, origin: 0xF000, size: 0x1000)
            : AssembleApple2gsRom(path, Apple2gsRomVersion.Rom01, origin: 0x1400, size: 0xC00);

    /// <summary>
    ///  Gets the root of the source of the Apple IIgs's ROM pages of slots 4 to 7.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path of <c>Apple2gsSlots.asm</c>.</returns>
    internal static string Apple2gsSlotsPath(string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", "Apple2gsSlots.asm");

    /// <summary>
    ///  Assembles the Apple IIgs's ROM pages of slots 4 to 7, byte-identical to $C400-$C7FF of bank $FF.
    /// </summary>
    /// <param name="path">The <c>Apple2gsSlots.asm</c> source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at the pages' addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsSlots(string path, Apple2gsRomVersion version) =>
        AssembleApple2gsRom(path, version, origin: 0xC400, size: 0x400);

    /// <summary>
    ///  Gets the root of the source of a part of the Apple IIgs's ROM 03 that <see cref="Apple2gsToolSetSource"/> lists.
    /// </summary>
    /// <param name="name">The source's name, without <c>.asm</c>.</param>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The source's path.</returns>
    internal static string Apple2gsToolSetPath(string name, string? directory = null) =>
        Path.Join(Apple2Directory(directory), "System", $"{name}.asm");

    /// <summary>
    ///  Assembles a part of an Apple IIgs ROM.
    /// </summary>
    /// <param name="path">The part's source.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <param name="origin">The part's first address in its bank.</param>
    /// <param name="size">The part's size, in bytes.</param>
    /// <returns>The assembly, at the part's addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">
    ///  The source has errors, as it does for a ROM that it does not build.
    /// </exception>
    internal static AssemblyResult AssembleApple2gsRom(string path, Apple2gsRomVersion version, ushort origin, int size)
    {
        int number = version switch
        {
            Apple2gsRomVersion.Rom00 => 0,
            Apple2gsRomVersion.Rom01 => 1,
            Apple2gsRomVersion.Rom03 => 3,
            _ => throw new ArgumentOutOfRangeException(nameof(version))
        };

        string full = Path.GetFullPath(path);
        AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
        {
            SourceResolver = new SdkSourceResolver(SdkFiles.IsUsers(full)),
            PredefinedSymbols = new Dictionary<string, long> { ["ROM_VERSION"] = number }
        };

        // Assembled directly, as SourceBuild.AssembleForMachine is for machines without the W65C816 it names.
        AssemblyResult result = AssembleAnyCpu(new AssemblySource(SdkFiles.ReadAllText(full), full), options);

        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Assembles AppleSoft II, whose ROM at $D000-$F7FF is byte-identical to the given model's.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The source also lays out its page-zero storage, so it assembles over the whole address space;
    ///   <see cref="AppleSoftImage(AssemblyResult)"/> gives the ROM itself.
    ///  </para>
    /// </remarks>
    /// <param name="path">The native <c>AppleSoft.asm</c> source or the legacy <c>applesoft.mac</c> overlay.</param>
    /// <param name="model">The model; <c>ENHNCD</c> selects the Enhanced IIe's changes.</param>
    /// <param name="launchAssembly">The launch's handoff for this assembly.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleAppleSoft(string path, Apple2Model model, PackagedRomAssembly? launchAssembly = null) =>
        AssembleAppleSoft(
            path,
            new Dictionary<string, long>
            {
                ["ENHNCD"] = model == Apple2Model.IIeEnhanced ? 1 : 0,
                ["APLPLS"] = model.IsIIe() ? 0 : 1
            },
            launchAssembly);

    /// <summary>
    ///  Assembles an Apple IIc's AppleSoft II.
    /// </summary>
    /// <param name="path">The native <c>AppleSoft.asm</c> source; the legacy overlay has no IIc.</param>
    /// <param name="romVersion">The ROM's version byte, as <see cref="Apple2Roms.Version"/> gives it.</param>
    /// <returns>The assembly, over the whole address space as the other models' is.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2cAppleSoft(string path, byte romVersion) =>
        AssembleAppleSoft(
            path,
            new Dictionary<string, long>
            {
                ["ENHNCD"] = 1,
                ["APPLE2C"] = romVersion switch { 0xFF => 1, 0x05 => 3, _ => 2 }
            },
            launchAssembly: null);

    /// <summary>
    ///  Assembles the Apple IIgs's AppleSoft II, which is the same in all of its ROMs.
    /// </summary>
    /// <param name="path">The native <c>AppleSoft.asm</c> source; the legacy overlay has no Apple IIgs.</param>
    /// <param name="launchAssembly">The launch's handoff for this assembly.</param>
    /// <returns>The assembly, over the whole address space as the other models' is.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static AssemblyResult AssembleApple2gsAppleSoft(string path, PackagedRomAssembly? launchAssembly = null) =>
        AssembleAppleSoft(
            path,
            new Dictionary<string, long>
            {
                ["ENHNCD"] = 1,
                ["APLPLS"] = 0,
                ["APPLE2GS"] = 1
            },
            launchAssembly);

    private static AssemblyResult AssembleAppleSoft(
        string path,
        Dictionary<string, long> predefined,
        PackagedRomAssembly? launchAssembly)
    {
        string full = Path.GetFullPath(path);
        string directory = Path.GetDirectoryName(full) ?? throw new InvalidDataException($"No directory for {full}.");
        OverlayBaseResolver resolver = new(Path.Join(directory, "..", "..", "Microsoft6502Basic"), SdkFiles.IsUsers(full));
        return AssembleRomText(full, origin: 0, AddressSpaceSize, resolver, predefined, launchAssembly);
    }

    /// <summary>
    ///  Assembles a source directly, as <see cref="SourceBuild.AssembleForMachine"/> is for machines without the W65C816.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="options">The options.</param>
    /// <returns>The assembly.</returns>
    internal static AssemblyResult AssembleAnyCpu(AssemblySource source, AssemblyOptions options) => SdkRomImageScope.Assemble(
        source,
        options,
        static (source, settings) => new Assembler.Assembler().Assemble(source, settings),
        allowsBanked: true);

    private static AssemblyResult AssembleRomText(
        string path,
        int origin,
        int size,
        IAssemblySourceResolver resolver,
        IReadOnlyDictionary<string, long> predefined,
        PackagedRomAssembly? launchAssembly)
    {
        // The user's own source is no part of what a launch keeps of the SDK's.
        if (SdkFiles.IsUsers(path)) { launchAssembly = null; }
        if (launchAssembly?.Find(path) is { } cached) { return cached; }

        AssemblySource source = new(SdkFiles.ReadAllText(path), path);
        AssemblyResult Assemble(IAssemblySourceResolver sourceResolver)
        {
            AssemblyOptions options = new(ProcessorVariant.Mos6502, origin, size)
            {
                SourceResolver = sourceResolver,
                SourceDialectSelected = launchAssembly is null ? null : launchAssembly.SourceDialectSelected,
                PredefinedSymbols = predefined
            };

            return SourceBuild.AssembleForMachine(source, options);
        }

        AssemblyResult result = launchAssembly is null ? Assemble(resolver) : launchAssembly.Assemble(source, Assemble);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Assembles a ROM source in the source generator's <c>.rom Namespace.Type, origin, size</c> form.
    /// </summary>
    /// <param name="path">The source path.</param>
    /// <returns>The assembly.</returns>
    /// <exception cref="InvalidDataException">The declaration is missing or the source has errors.</exception>
    internal static AssemblyResult AssembleRom(string path)
    {
        string full = Path.GetFullPath(path);
        string[] lines = SdkFiles.ReadAllLines(full);
        int declaration = Array.FindIndex(lines, line => line.TrimStart().StartsWith(".rom ", StringComparison.OrdinalIgnoreCase));
        string[] fields = declaration < 0 ? [] : lines[declaration].TrimStart()[5..].Split(',');
        if (fields.Length != 3)
        {
            throw new InvalidDataException($"{full}: expected one '.rom Namespace.Type, origin, size' declaration.");
        }

        // The declaration is generator metadata; blanking it keeps every other line where it was.
        lines[declaration] = "";
        AssemblyOptions options = new(ProcessorVariant.Mos6502, Number(fields[1]), Number(fields[2]))
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(string.Join('\n', lines), full), options, symbols: true);
        return result.Success
            ? result
            : throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
    }

    /// <summary>
    ///  Gets the ROM bytes of an AppleSoft II assembly.
    /// </summary>
    /// <param name="result">An assembled AppleSoft listing.</param>
    /// <returns>The bytes at $D000-$F7FF.</returns>
    internal static ReadOnlyMemory<byte> AppleSoftImage(AssemblyResult result) =>
        result.Sections[0].Bytes.Slice(AppleSoftOrigin, AppleSoftSize);

    private static void Place(byte[] system, AssemblyResult result)
    {
        AssemblySection section = result.Sections[0];
        section.Bytes.Span.CopyTo(system.AsSpan(section.Origin - SystemRomOrigin));
    }

    private static int Number(string text)
    {
        string value = text.Trim();
        return value.StartsWith('$')
            ? int.Parse(value.AsSpan(1), NumberStyles.HexNumber, CultureInfo.InvariantCulture)
            : int.Parse(value, CultureInfo.InvariantCulture);
    }
}
