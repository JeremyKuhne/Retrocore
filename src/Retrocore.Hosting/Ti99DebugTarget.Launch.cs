// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting.Roms;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Ti99DebugTarget
{
    // The console ROM's two 4K halves, the even bytes' first, and the GROMs, by MAME's names in its ti99_4a set (mame
    // -listroms ti99_4a), and the 99/4's in its ti99_4 set.
    private const string ConsoleSet = "ti99_4a";
    private const string OriginalSet = "ti99_4";
    private static readonly string[] s_roms = ["994a_rom_hb.u610", "994a_rom_lb.u611"];
    private static readonly string[] s_groms = ["994a_grom0.u500", "994a_grom1.u501", "994a_grom2.u502"];
    private static readonly string[] s_originalRoms = ["994_rom_hb.u610", "994_rom_lb.u611"];
    private static readonly string[] s_originalGroms = ["994_grom0.u500", "994_grom1.u501", "994_grom2.u502"];

    // The machine's variable, and its folder in the cache, where the plans repository's ti99-roms assets go.
    private const string RomVariable = "RETROCORE_TI99_ROMS";
    private const string RomFolder = "ti99-roms/extract";

    private const string RomsNeeded = "MAME's ti99_4a set unzipped, in its folder or alone";
    private const string OriginalRomsNeeded = "MAME's ti99_4 set unzipped, in its folder or alone";

    // The 99/4QI's GROM 0, by MAME's name in its ti99_4qi set (mame -listroms ti99_4qi). Its other chips are the
    // 99/4A's.
    private const string QiGrom = "994qi_grom0.u29";
    private const string QiSet = "ti99_4qi";
    private const string QiRomsNeeded =
        "MAME's ti99_4a set unzipped, in its folder or alone, and its ti99_4qi set's GROM 0 beside it";

    // The disk controller's two 4K DSR ROMs, by MAME's names in its ti99_fdc set (mame -listroms ti99_fdc).
    private static readonly string[] s_diskDsr = ["fdc_dsr.u26", "fdc_dsr.u27"];
    private const string DiskSet = "ti99_fdc";

    // diskController's names for the cards other than TI's, and their DSR ROMs' chips by MAME's names in its sets (mame
    // -listroms ti99_ccdcc, ti99_ccfdc, ti99_ddcc1 and ti99_hfdc), the one with the DSR's header first. CorComp's two sets are
    // versions of one card's ROM.
    private const string CorCompController = "corcomp";
    private const string MyarcController = "myarc";
    private const string HfdcController = "myarc-hfdc";
    private static readonly (string Set, string[] Chips)[] s_corCompDsr =
    [
        ("ti99_ccdcc", ["ccdcc_v89.u3", "ccdcc_v89.u4"]),
        ("ti99_ccfdc", ["ccfdc_v89mg.u1", "ccfdc_v89mg.u2"])
    ];

    private static readonly (string Set, string[] Chips)[] s_myarcDsr = [("ti99_ddcc1", ["ddcc1.u3"])];
    private static readonly (string Set, string[] Chips)[] s_hfdcDsr = [("ti99_hfdc", ["hfdc_dsr.u34"])];

    // The RS232 card's 4K DSR ROM, by MAME's name in its ti99_rs232 set (mame -listroms ti99_rs232).
    private const string Rs232Dsr = "rs232pio_dsr.u1";
    private const string Rs232Set = "ti99_rs232";

    // The P-Code card's chips, by MAME's names in its ti99_pcode set (mame -listroms ti99_pcode): the 4K ROM at >4000,
    // the paged 8K ROM at >5000, then GROMs 0 to 7.
    private const string PcodeSet = "ti99_pcode";
    private static readonly (string Name, int Size)[] s_pcodeChips =
    [
        ("pcode_rom0.u1", Ti99PcodeCard.RomSize),
        ("pcode_rom1.u18", Ti99PcodeCard.PagedRomSize),
        ("pcode_grom0.u11", Tmc0430.Size),
        ("pcode_grom1.u13", Tmc0430.Size),
        ("pcode_grom2.u14", Tmc0430.Size),
        ("pcode_grom3.u16", Tmc0430.Size),
        ("pcode_grom4.u19", Tmc0430.Size),
        ("pcode_grom5.u20", Tmc0430.Size),
        ("pcode_grom6.u21", Tmc0430.Size),
        ("pcode_grom7.u22", Tmc0430.Size)
    ];

    // memoryExpansion's names: the console's own 32K on its 16-bit bus, and the cards other than TI's.
    private const string ConsoleMemory = "16-bit";
    private static readonly Dictionary<string, Func<Ti99MemoryCard>> s_memoryCards = new()
    {
        ["ams-128k"] = () => new Ti99AmsCard(128),
        ["ams-256k"] = () => new Ti99AmsCard(256),
        ["ams-512k"] = () => new Ti99AmsCard(512),
        ["ams-1m"] = () => new Ti99AmsCard(1024),
        ["foundation-128k"] = Ti99BankedMemoryCard.Foundation,
        ["myarc-128k"] = () => Ti99BankedMemoryCard.Myarc(large: false),
        ["myarc-512k"] = () => Ti99BankedMemoryCard.Myarc(large: true)
    };

    // The Speech Synthesizer's two 16K speech ROMs, by MAME's names in its ti99_speech set (mame -listroms
    // ti99_speech), the first the vocabulary's first 16 KB (the model's reading).
    private static readonly string[] s_speechRoms = ["cd2325a.u2a", "cd2326a.u2b"];
    private const string SpeechSet = "ti99_speech";

    /// <summary>
    ///  Builds a TI-99/4A from a launch's arguments: <c>model</c> <c>99-4a</c> (the default), <c>99-4qi</c> or
    ///  <c>99-4</c>, <c>video</c> <c>ntsc</c> (the default) or <c>pal</c>, the console ROM and GROMs, a cartridge from
    ///  <c>cartridge</c> and <c>cartridgeGroms</c>, or TI Extended BASIC's when <c>tiExtendedBasic</c> is true, as it is by
    ///  default when <c>basic</c> names a program for it, a cartridge's RAM from <c>cartridgeRam</c>, tapes for CS1 and CS2
    ///  from <c>cassette1</c> and <c>cassette2</c>, the Peripheral Expansion System with its 32K memory expansion when
    ///  <c>memoryExpansion</c> is true (or names another memory card, or <c>16-bit</c> for the 32K in the console) and
    ///  its disk controller when <c>diskController</c> is true (or names another maker's), as it is by default when
    ///  <c>disks</c> names disks for DSK1-DSK3 or <c>hardDisks</c> hard disks for WDS1-WDS3, its RS232 card when
    ///  <c>rs232Card</c> is true, as it is by default with a <c>printer</c>, its P-Code card, with the memory expansion it
    ///  needs, when <c>pcodeCard</c> is true, the Speech Synthesizer when <c>speech</c> is true, and <c>sound</c>
    ///  <c>speaker</c> (the default) or <c>off</c>. Game controllers move the joysticks unless <c>controllers</c> is false.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs, and the cards', come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>. What
    ///   follows is that older rule. The ROMs are MAME's dumps, in <c>romDirectory</c>, <c>RETROCORE_TI99_ROMS</c> or the cache's
    ///   <c>ti99-roms/extract</c> folder, alone or in its <c>ti99_4a</c> folder: the ROM's halves
    ///   <c>994a_rom_hb.u610</c> and <c>994a_rom_lb.u611</c>, and <c>994a_grom0.u500</c>-<c>994a_grom2.u502</c>.
    ///   Without them, or with <c>roms</c> as <c>sdk</c>, they are the SDK's build (<see cref="LaunchRoms"/>), from
    ///   <c>sdkRoms</c> or the sources beside the host.
    ///  </para>
    ///  <para>
    ///   The PAL console has the NTSC one's ROMs, with a TMS9929A at 50 Hz. The 99/4QI has another GROM 0, whose menu
    ///   lists no programs in a cartridge's ROM alone: MAME's <c>994qi_grom0.u29</c>, in its <c>ti99_4qi</c> folder
    ///   beside the 99/4A's or with them.
    ///  </para>
    ///  <para>
    ///   The 99/4's ROMs are MAME's <c>ti99_4</c> set, in its folder or alone: <c>994_rom_hb.u610</c>,
    ///   <c>994_rom_lb.u611</c> and <c>994_grom0.u500</c>-<c>994_grom2.u502</c>, else the SDK's build of them.
    ///  </para>
    ///  <para>
    ///   A cartridge's images are its chips' contents as the address space holds them (<see cref="Ti99Cartridge"/>):
    ///   <c>cartridge</c> the ROM's from <c>&gt;6000</c>, and <c>cartridgeGroms</c> the GROMs' from
    ///   G<c>&gt;6000</c>, 8 KB of space per GROM. Either may be left out. <c>cartridge</c> may instead be a
    ///   <c>.rpk</c> package (<see cref="Ti99CartridgePackage"/>), which names its board and holds the ROM and the
    ///   GROMs it has. A ROM image over 8 KB is a latched board's, by its name
    ///   (<see cref="Ti99CartridgePackage.FromImage"/>).
    ///  </para>
    ///  <para>
    ///   <c>tiExtendedBasic</c> puts in the SDK's build of the TI Extended BASIC cartridge, version 110
    ///   (<see cref="Ti99SdkModules.BuildExtendedBasic"/>), unless <c>cartridge</c> or <c>cartridgeGroms</c> gives
    ///   another. Without one it is refused with <c>roms</c> as <c>dumps</c>, where a <c>basic</c> for it doesn't put it in.
    ///  </para>
    ///  <para>
    ///   <c>cartridgeRam</c> names a file that keeps the cartridge's RAM between sessions, as its battery does (Mini
    ///   Memory's 4 KB, SUPER SPACE II's 32 KB or an MBX cartridge's 1 KB): it loads at the launch when it exists, and
    ///   is written as the session ends and at the recovery journal's checkpoints: the first one when the file didn't
    ///   exist, else once the RAM has changed (<see cref="IRecordingTarget"/>). It is refused for a launch with no
    ///   cartridge with RAM, and a file of another size is refused.
    ///  </para>
    ///  <para>
    ///   The disk controller's DSR ROM is MAME's <c>ti99_fdc</c> set, <c>fdc_dsr.u26</c> and <c>fdc_dsr.u27</c>, in
    ///   the console's ROM folder or its <c>ti99_fdc</c> or <c>ti99_4a</c> folder, else the SDK's build of it,
    ///   which <c>roms</c> <c>dumps</c> refuses. A disk is a sector dump (<c>.dsk</c>,
    ///   <see cref="Ti99DiskFormat"/>), DMK, HFE, or a flux capture.
    ///  </para>
    ///  <para>
    ///   <c>diskController</c> <c>corcomp</c> and <c>myarc</c> are double-density cards with four drives, DSK1-DSK4:
    ///   CorComp's (<see cref="Ti99CorCompController"/>), whose DSR ROM is MAME's <c>ti99_ccdcc</c> set, or its
    ///   <c>ti99_ccfdc</c>, and Myarc's (<see cref="Ti99MyarcController"/>), with its <c>ti99_ddcc1</c>; the sets go in
    ///   the console's ROM folder, its <c>ti99_4a</c> folder or folders of their names in it. <c>myarc-hfdc</c> is
    ///   Myarc's Hard and Floppy Disk Controller (<see cref="Ti99HfdcController"/>), with its <c>ti99_hfdc</c>, which
    ///   takes the images in <c>hardDisks</c> (<see cref="Ti99HardDisk"/>) too, and is the controller when they are
    ///   given without one. Without its dumps, each has the SDK's build of its ROM, CorComp's being the
    ///   <c>ti99_ccdcc</c> set's version, which <c>roms</c> <c>dumps</c> refuses.
    ///  </para>
    ///  <para>
    ///   The RS232 card's DSR ROM is MAME's <c>ti99_rs232</c> set's <c>rs232pio_dsr.u1</c>, in the console's ROM
    ///   folder or its <c>ti99_rs232</c> or <c>ti99_4a</c> folder, else the SDK's build of it, which
    ///   <c>roms</c> <c>dumps</c> refuses. Its serial ports are the devices RS232/1 and
    ///   RS232/2, whose characters go to the file Record names, or RS232/1's to the <c>printer</c>, and whose typed
    ///   text reaches the card (<see cref="Ti99SerialPort"/>).
    ///  </para>
    ///  <para>
    ///   The P-Code card's ROMs and GROMs are MAME's <c>ti99_pcode</c> set, in the console's ROM folder or its
    ///   <c>ti99_pcode</c> or <c>ti99_4a</c> folder, else the SDK's build of them, which <c>roms</c> <c>dumps</c>
    ///   refuses. The console starts the p-System in them at power-up.
    ///  </para>
    ///  <para>
    ///   <c>memoryExpansion</c> <c>16-bit</c> is a console with the 32K modification, at the card's addresses without
    ///   its wait states (<see cref="Ti99Bus.ExpansionRam"/>); the box then has no memory card. The other memory cards
    ///   are <c>ams-128k</c>, <c>ams-256k</c>, <c>ams-512k</c> and <c>ams-1m</c>, the Super AMS card by its RAM
    ///   (<see cref="Ti99AmsCard"/>), and <c>foundation-128k</c>, <c>myarc-128k</c> and <c>myarc-512k</c>, whose 32K
    ///   banks the program switches (<see cref="Ti99BankedMemoryCard"/>).
    ///  </para>
    ///  <para>
    ///   The Speech Synthesizer's vocabulary is MAME's <c>ti99_speech</c> set, <c>cd2325a.u2a</c> and
    ///   <c>cd2326a.u2b</c>, in the console's ROM folder or its <c>ti99_speech</c> or <c>ti99_4a</c> folder, else the
    ///   SDK's build of it, which <c>roms</c> <c>dumps</c> refuses. It plugs into the console with the expansion box, if
    ///   any, behind it (<see cref="Ti99SpeechSynthesizer"/>).
    ///  </para>
    ///  <para>
    ///   A tape is a <c>.wav</c> recording, put in with PLAY up; the first time the console reads the tape input with
    ///   its recorder's motor running presses PLAY, and it then plays from its start while the motor runs
    ///   (<see cref="Ti99Cassette"/>).
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at the reset vector's entry: the RESET sequence has run, setting WP and PC.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static Ti99DebugTarget Launch(JsonObject args)
    {
        Ti99Model model = ModelOf(args);

        bool pal = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => false,
            "pal" => true,
            string other => throw new ArgumentException($"video is ntsc or pal, not {other}.")
        };

        bool original = model == Ti99Model.Ti994;
        if (original && pal)
        {
            throw new ArgumentException("video pal is the 99/4A's or the 99/4QI's: the 99/4 has a TMS9918, for NTSC.");
        }

        LibraryRoms? library = LibraryRoms.For(args);
        (Ti99Roms roms, string? romDirectory) = library is null ? ChooseRoms(args, model) : (FromLibrary(args, library, model), null);
        Tms9918Model video = original ? Tms9918Model.Tms9918 : Tms9918Model.Tms9918A;
        if (pal) { video = Tms9918Model.Tms9929A; }
        Ti99Machine machine = new(roms, video);
        string? cartridge = args.FullPath("cartridge"), cartridgeGroms = args.FullPath("cartridgeGroms");
        if (cartridge is not null || cartridgeGroms is not null)
        {
            machine.Insert(Cartridge(cartridge, cartridgeGroms));
        }
        else if (WantsExtendedBasic(args))
        {
            machine.Insert(Ti99SdkModules.BuildExtendedBasic(args.FullPath("sdkRoms")));
        }

        string?[] disks = args.ImagePaths("disks", "disk.dsk");
        List<Ti99PeripheralCard> cards = [];

        // The cards' and the synthesizer's dumps sit beside the console's, whichever ROMs the console runs.
        List<string> deviceRoms = LaunchRoms.Folders(args, RomVariable, RomFolder, romDirectory);
        bool buildCards = LaunchRoms.Mode(args) != "dumps";
        string? sources = args.FullPath("sdkRoms");
        bool pcodeCard = args.Bool("pcodeCard") == true;
        bool memoryExpansion = MemoryExpansion(args, out string? memoryName) ?? pcodeCard;
        if (pcodeCard && !memoryExpansion)
        {
            throw new ArgumentException(
                "pcodeCard needs the memory expansion: memoryExpansion can't be false.");
        }

        if (pcodeCard && args.String("basic") is not null)
        {
            throw new ArgumentException("basic needs the console's title screen, which pcodeCard's p-System replaces.");
        }

        if (memoryName == ConsoleMemory)
        {
            machine.Console.Bus.AddExpansionRam();
        }
        else if (memoryExpansion)
        {
            cards.Add(memoryName is null ? new Ti99MemoryExpansion() : s_memoryCards[memoryName]());
        }

        string?[] hardDisks = args.ImagePaths("hardDisks", "Hard Disk.img");
        bool hasDisks = disks.Any(disk => disk is not null);
        bool? wanted = DiskController(args, out string? controllerName);
        if (hardDisks.Length != 0)
        {
            controllerName = wanted is null ? HfdcController : controllerName;
            if (controllerName != HfdcController)
            {
                throw new ArgumentException(
                    $"hardDisks go on Myarc's controller: leave diskController out or {HfdcController}.");
            }

            wanted = true;
        }

        bool diskController = wanted ?? hasDisks;
        if (hasDisks && !diskController)
        {
            throw new ArgumentException("disks go in the disk controller's drives: leave diskController out or true.");
        }

        if (diskController)
        {
            Ti99DiskCard card = controllerName switch
            {
                CorCompController => new Ti99CorCompController(
                    Controller(CorCompHardware, "CorComp's", s_corCompDsr, Ti99CorCompController.RomSize, Ti99SdkModules.BuildCorComp)),
                MyarcController => new Ti99MyarcController(
                    Controller(MyarcHardware, "Myarc's", s_myarcDsr, Ti99MyarcController.RomSize, Ti99SdkModules.BuildMyarc)),
                HfdcController => new Ti99HfdcController(
                    Controller(HfdcHardware, "Myarc's hard", s_hfdcDsr, Ti99HfdcController.RomSize, Ti99SdkModules.BuildHfdc)),
                _ => new Ti99DiskController(Library(DiskHardware) ?? FromFirst(
                    args,
                    deviceRoms,
                    buildCards,
                    (folder, build) => LoadDiskDsr(folder, build, sources)))
            };

            if (disks.Length > card.Drives.Count)
            {
                throw new ArgumentException($"The disk controller has {card.Drives.Count} drives.");
            }

            if (hardDisks.Length > card.HardDrives.Count)
            {
                throw new ArgumentException($"The disk controller takes {card.HardDrives.Count} hard disks.");
            }

            cards.Add(card);
        }

        if (args.Bool("rs232Card") ?? LaunchPrinter.IsWanted(args))
        {
            byte[] dsr = Library(Rs232Hardware) ?? FromFirst(
                args,
                deviceRoms,
                buildCards,
                (folder, build) => LoadRs232Dsr(folder, build, sources));

            Ti99Rs232Card rs232 = new(dsr);
            LaunchPrinter.ConnectSerial(
                args,
                ClockRate.FromHertz((int)Ti99Console.ProcessorHz),
                "TI RS232 card, port 1",
                rs232.Ports[0].Connect);

            cards.Add(rs232);
        }
        else if (LaunchPrinter.IsWanted(args))
        {
            throw new ArgumentException("A printer needs rs232Card, whose first serial port it is on.");
        }

        if (pcodeCard)
        {
            cards.Add(library is not null
                ? PcodeCard(library.Choose(args, PcodeHardware))
                : FromFirst(
                    args,
                    deviceRoms,
                    buildCards,
                    (folder, build) => LoadPcodeCard(folder, build, sources)));
        }

        if (cards.Count > 0)
        {
            machine.Attach(new Ti99ExpansionBox(cards));
        }

        if (args.Bool("speech") == true)
        {
            byte[] speech = Library(SpeechHardware) ?? FromFirst(
                args,
                deviceRoms,
                buildCards,
                (folder, build) => LoadSpeechRoms(folder, build, sources));

            machine.AttachSpeech(new Ti99SpeechSynthesizer(speech));
        }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } disk && machine.DiskController is { } controller)
            {
                InsertDisk(controller.Drives[drive], disk);
            }
        }

        for (int drive = 0; drive < hardDisks.Length; drive++)
        {
            if (hardDisks[drive] is { } disk && machine.DiskController is { } controller)
            {
                InsertHardDisk(controller.HardDrives[drive], disk);
            }
        }

        Play(machine.Cs1Drive, args.FullPath("cassette1"));
        Play(machine.Cs2Drive, args.FullPath("cassette2"));
        Ti99DebugTarget target = new(machine, model) { Library = library };
        if (MediaLibraries.MemoryFile(args, "cartridgeRam") is { } ram)
        {
            target.KeepCartridgeRam(ram);
        }

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");

        // The RESET sequence, which loads WP and PC from the vector, so that a launch's program can be given its
        // address and run with the ROM's workspace.
        target.Stepper.Step();

        // After every step that can refuse the launch, as nothing disposes a target whose launch throws.
        target.StartControllers(args);
        return target;

        // Another maker's controller's ROM.
        byte[] Controller(
            string hardware,
            string maker,
            (string Set, string[] Chips)[] sets,
            int size,
            Func<string?, byte[]> sdk) => Library(hardware) ?? FromFirst(
                args,
                deviceRoms,
                buildCards,
                (folder, build) => LoadControllerDsr(folder, maker, sets, size, build ? () => sdk(sources) : null));

        // All the chips of a card, one after the other, or null when the launch doesn't use the library.
        byte[]? Library(string hardware) => library?.Choose(args, hardware) is { } card
            ? [.. card.Chips.SelectMany(chip => card.Read(chip.Socket.Id))]
            : null;
    }

    private static Ti99Roms FromLibrary(JsonObject args, LibraryRoms library, Ti99Model model)
    {
        RomSelection board = library.Choose(args, model switch
        {
            Ti99Model.Ti994QI => "ti99-4qi",
            Ti99Model.Ti994 => "ti99-4",
            _ => "ti99-4a"
        });

        return new(
            Words(board.Read("rom-even"), board.Read("rom-odd")),
            [.. board.Read("grom0"), .. board.Read("grom1"), .. board.Read("grom2")]);
    }

    // The console's ROM from its two chips.
    private static byte[] Words(byte[] even, byte[] odd)
    {
        byte[] rom = new byte[even.Length + odd.Length];
        for (int index = 0; index < even.Length; index++)
        {
            rom[index * 2] = even[index];
            rom[(index * 2) + 1] = odd[index];
        }

        return rom;
    }

    private static Ti99PcodeCard PcodeCard(RomSelection card) => new(
        card.Read("rom0"),
        card.Read("rom1"),
        [.. Enumerable.Range(0, Ti99PcodeCard.GromCount).Select(grom => card.Read($"grom{grom}"))]);

    // The cards and the synthesizer in the ROM library.
    private const string DiskHardware = "ti99-disk";
    private const string CorCompHardware = "ti99-corcomp";
    private const string MyarcHardware = "ti99-myarc";
    private const string HfdcHardware = "ti99-myarc-hfdc";
    private const string Rs232Hardware = "ti99-rs232";
    private const string PcodeHardware = "ti99-pcode";
    private const string SpeechHardware = "ti99-speech";

    /// <summary>
    ///  Reads the <c>memoryExpansion</c> option: a boolean, for TI's card, or the name of another kind.
    /// </summary>
    /// <param name="options">A launch's arguments, or a project target's options.</param>
    /// <param name="name">
    ///  The kind's name, <c>16-bit</c> for the console's own 32K or a card's, or null for TI's card or none.
    /// </param>
    /// <returns>Whether there is a memory expansion, or null when the option is missing or null.</returns>
    /// <exception cref="ArgumentException">The value is something else.</exception>
    internal static bool? MemoryExpansion(JsonObject options, out string? name)
    {
        const string Option = "memoryExpansion";
        name = options[Option] is JsonValue value && value.TryGetValue(out string? text) ? text : null;
        if (name is not null && (name == ConsoleMemory || s_memoryCards.ContainsKey(name))) { return true; }
        name = null;
        try
        {
            return options.Bool(Option);
        }
        catch (ArgumentException)
        {
            string names = string.Join(", ", s_memoryCards.Keys);
            throw new ArgumentException($"{Option} must be true, false, {ConsoleMemory} or one of {names}.");
        }
    }

    /// <summary>
    ///  Reads the <c>diskController</c> option: a boolean, for TI's card, or the name of another maker's.
    /// </summary>
    /// <param name="options">A launch's arguments, or a project target's options.</param>
    /// <param name="name">The other card's name, such as <c>corcomp</c>, or null for TI's or none.</param>
    /// <returns>Whether there is a disk controller, or null when the option is missing or null.</returns>
    /// <exception cref="ArgumentException">The value is something else.</exception>
    internal static bool? DiskController(JsonObject options, out string? name)
    {
        const string Option = "diskController";
        name = options[Option] is JsonValue value && value.TryGetValue(out string? text) ? text : null;
        if (name is CorCompController or MyarcController or HfdcController) { return true; }
        name = null;
        try
        {
            return options.Bool(Option);
        }
        catch (ArgumentException)
        {
            throw new ArgumentException(
                $"{Option} must be true, false, {CorCompController}, {MyarcController} or {HfdcController}.");
        }
    }

    // A card's ROMs from the first folder that has them; else the SDK's build where it may take their place, unless the
    // last folder's chips can't be read and the launch names it; else what is wrong with the last folder.
    private static T FromFirst<T>(JsonObject args, List<string> folders, bool build, Func<string?, bool, T> load)
    {
        for (int index = 0; index < folders.Count; index++)
        {
            bool last = index == folders.Count - 1;
            try
            {
                return load(folders[index], last && build);
            }
            catch (Exception exception) when (LaunchRoms.IsUnreadable(exception)
                && (!last || (build && !LaunchRoms.IsNamed(args, RomVariable, folders[index]))))
            {
                // The next may have them, or the build does.
            }
        }

        return load(arg1: null, build);
    }

    private static Ti99Model ModelOf(JsonObject args) => (args.String("model") ?? "99-4a") switch
    {
        "99-4a" => Ti99Model.Ti994A,
        "99-4qi" => Ti99Model.Ti994QI,
        "99-4" => Ti99Model.Ti994,
        string other => throw new ArgumentException($"model is 99-4a, 99-4qi or 99-4, not {other}.")
    };

    private static (Ti99Roms Roms, string? Directory) ChooseRoms(JsonObject args, Ti99Model model) => LaunchRoms.Choose(
        args,
        RomVariable,
        RomFolder,
        dumps => LaunchRoms.Load(() => LoadRoms(dumps, model), Needed(model)),
        () => Ti99SdkModules.BuildConsole(args.FullPath("sdkRoms"), model));

    private static string Needed(Ti99Model model) => model switch
    {
        Ti99Model.Ti994QI => QiRomsNeeded,
        Ti99Model.Ti994 => OriginalRomsNeeded,
        _ => RomsNeeded
    };

    // Reads a disk image into a drive, in place of the disk there.
    private static void InsertDisk(FloppyDrive drive, string path)
    {
        if (!File.Exists(path)) { throw new ArgumentException($"The disk {path} doesn't exist."); }
        try
        {
            FloppyMedia.Insert(drive, path, FloppyFamily.Ti99);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The disk {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    // Connects a hard disk's image.
    private static void InsertHardDisk(Ti99HardDrive drive, string path)
    {
        if (!File.Exists(path)) { throw new ArgumentException($"The hard disk {path} doesn't exist."); }
        try
        {
            HardDiskMedia.Insert(drive, path);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The hard disk {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Loads the disk controller's DSR ROM from the console's ROM folder, or from its <c>ti99_fdc</c> folder or the
    ///  <c>ti99_4a</c> folder the console's dumps may be in; with neither chip there, builds it from the SDK's source.
    /// </summary>
    /// <param name="directory">The folder, or null when there is none.</param>
    /// <param name="build">Whether the SDK's build may take the missing dumps' place.</param>
    /// <param name="sources">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The DSR ROM's 8 KB from <c>&gt;4000</c>.</returns>
    /// <exception cref="ArgumentException">
    ///  A chip is the wrong size, or only one is there, or neither with no build to take their place.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   The two chips are the low ROM at <c>&gt;4000</c> and the high one at <c>&gt;5000</c> (Peripheral Expansion
    ///   System Theory of Operation §12.2.4). Which of MAME's names is which isn't documented, so the low one is the
    ///   chip that starts with a DSR header's <c>&gt;AA</c> (Technical Data D.4.2), U26 when both or neither do.
    ///  </para>
    /// </remarks>
    internal static byte[] LoadDiskDsr(string? directory, bool build, string? sources = null)
    {
        string needed = $"the disk controller's DSR ROM, MAME's {DiskSet} set ({string.Join(" and ", s_diskDsr)})";
        if (directory is null)
        {
            return build
                ? Ti99SdkModules.BuildDisk(sources)
                : throw new ArgumentException($"The disk controller needs {needed}: set romDirectory to its folder.");
        }

        string[] folders = [directory, Path.Join(directory, DiskSet), Path.Join(directory, "ti99_4a")];
        string? found = folders.FirstOrDefault(
            candidate => s_diskDsr.Any(chip => File.Exists(Path.Join(candidate, chip))));

        if (found is null && build) { return Ti99SdkModules.BuildDisk(sources); }
        string folder = found ?? directory;
        byte[][] chips = new byte[s_diskDsr.Length][];
        for (int chip = 0; chip < chips.Length; chip++)
        {
            string path = Path.Join(folder, s_diskDsr[chip]);
            if (!File.Exists(path))
            {
                throw new ArgumentException($"The disk controller needs {needed}: {path} is missing.");
            }

            chips[chip] = File.ReadAllBytes(path);
            if (chips[chip].Length != Ti99PeripheralCard.DsrSpace / 2)
            {
                throw new ArgumentException($"{path} has {chips[chip].Length} bytes; each DSR chip has 4 KB.");
            }
        }

        bool swapped = chips[0][0] != DsrHeader && chips[1][0] == DsrHeader;
        return swapped ? [.. chips[1], .. chips[0]] : [.. chips[0], .. chips[1]];
    }

    /// <summary>
    ///  Loads another maker's disk controller's DSR ROM from the console's ROM folder, or from its set's folder or the
    ///  <c>ti99_4a</c> folder the console's dumps may be in; without a chip there, builds it from the SDK's source.
    /// </summary>
    /// <param name="directory">The folder, or null when there is none.</param>
    /// <param name="maker">The maker, as <c>CorComp's</c>.</param>
    /// <param name="sets">The MAME sets the ROM is in, any of which will do, with their chips in address order.</param>
    /// <param name="size">The ROM's size, all chips.</param>
    /// <param name="build">Builds the ROM in the missing dump's place, or null when only a dump will do.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="ArgumentException">
    ///  A set is the wrong size, or lacks a chip with no other set whole, or none is there with no build to take its
    ///  place.
    /// </exception>
    internal static byte[] LoadControllerDsr(
        string? directory,
        string maker,
        (string Set, string[] Chips)[] sets,
        int size,
        Func<byte[]>? build)
    {
        bool partial = false;
        string needed = string.Join(" or ", sets.Select(set => $"{set.Set} set ({string.Join(" and ", set.Chips)})"));
        if (directory is not null)
        {
            foreach ((string set, string[] chips) in sets)
            {
                string[] folders = [directory, Path.Join(directory, set), Path.Join(directory, "ti99_4a")];
                string? folder = folders.FirstOrDefault(
                    candidate => chips.All(chip => File.Exists(Path.Join(candidate, chip))));

                if (folder is null)
                {
                    partial |= folders.Any(candidate => chips.Any(chip => File.Exists(Path.Join(candidate, chip))));
                    continue;
                }

                byte[] rom = [.. chips.SelectMany(chip => File.ReadAllBytes(Path.Join(folder, chip)))];
                return rom.Length == size
                    ? rom
                    : throw new ArgumentException($"{folder}'s {set} chips have {rom.Length} bytes, not {size}.");
            }
        }

        if (!partial && build is not null) { return build(); }
        throw new ArgumentException(partial
            ? $"{maker} disk controller needs its DSR ROM, MAME's whole {needed}: no folder in {directory} has both of its chips."
            : $"{maker} disk controller needs its DSR ROM, MAME's {needed}: set romDirectory to its folder.");
    }

    /// <summary>
    ///  Loads the Speech Synthesizer's speech ROMs from the console's ROM folder, or from its <c>ti99_speech</c> folder
    ///  or the <c>ti99_4a</c> folder the console's dumps may be in; with neither chip there, builds them from the SDK's
    ///  source.
    /// </summary>
    /// <param name="directory">The folder, or null when there is none.</param>
    /// <param name="build">Whether the SDK's build may take the missing dumps' place.</param>
    /// <param name="sources">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The vocabulary's 32 KB, the first chip's first.</returns>
    /// <exception cref="ArgumentException">
    ///  A chip is the wrong size, or only one is there, or neither with no build to take their place.
    /// </exception>
    internal static byte[] LoadSpeechRoms(string? directory, bool build, string? sources = null)
    {
        string needed = $"its speech ROMs, MAME's {SpeechSet} set ({string.Join(" and ", s_speechRoms)})";
        if (directory is null)
        {
            return build
                ? Ti99SdkModules.BuildSpeech(sources)
                : throw new ArgumentException($"The Speech Synthesizer needs {needed}: set romDirectory to their folder.");
        }

        string[] folders = [directory, Path.Join(directory, SpeechSet), Path.Join(directory, "ti99_4a")];
        string? found = folders.FirstOrDefault(
            candidate => s_speechRoms.All(chip => File.Exists(Path.Join(candidate, chip))));

        // One with only one chip gives the error for the other.
        found ??= folders.FirstOrDefault(
            candidate => s_speechRoms.Any(chip => File.Exists(Path.Join(candidate, chip))));

        if (found is null && build) { return Ti99SdkModules.BuildSpeech(sources); }
        string folder = found ?? directory;

        List<byte> vocabulary = [];
        foreach (string name in s_speechRoms)
        {
            string path = Path.Join(folder, name);
            if (!File.Exists(path))
            {
                throw new ArgumentException($"The Speech Synthesizer needs {needed}: {path} is missing.");
            }

            byte[] chip = File.ReadAllBytes(path);
            if (chip.Length != Ti99SpeechSynthesizer.RomSize)
            {
                throw new ArgumentException($"{path} has {chip.Length} bytes; each speech ROM has 16 KB.");
            }

            vocabulary.AddRange(chip);
        }

        return [.. vocabulary];
    }

    /// <summary>
    ///  Loads the RS232 card's DSR ROM from the console's ROM folder, or from its <c>ti99_rs232</c> folder or the
    ///  <c>ti99_4a</c> folder the console's dumps may be in; without the dump, builds it from the SDK's source.
    /// </summary>
    /// <param name="directory">The folder, or null when there is none.</param>
    /// <param name="build">Whether the SDK's build may take a missing dump's place.</param>
    /// <param name="sources">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The DSR ROM's 4 KB from <c>&gt;4000</c>.</returns>
    /// <exception cref="ArgumentException">
    ///  The chip is the wrong size, or missing with no build to take its place.
    /// </exception>
    internal static byte[] LoadRs232Dsr(string? directory, bool build, string? sources = null)
    {
        string needed = $"the RS232 card's DSR ROM, MAME's {Rs232Set} set ({Rs232Dsr})";
        if (directory is null)
        {
            return build
                ? Ti99SdkModules.BuildRs232(sources)
                : throw new ArgumentException($"The RS232 card needs {needed}: set romDirectory to its folder.");
        }

        string[] folders = [directory, Path.Join(directory, Rs232Set), Path.Join(directory, "ti99_4a")];
        string path = folders.Select(folder => Path.Join(folder, Rs232Dsr)).FirstOrDefault(File.Exists)
            ?? Path.Join(directory, Rs232Dsr);

        if (!File.Exists(path))
        {
            return build
                ? Ti99SdkModules.BuildRs232(sources)
                : throw new ArgumentException($"The RS232 card needs {needed}: {path} is missing.");
        }

        byte[] rom = File.ReadAllBytes(path);
        return rom.Length == Ti99Rs232Card.DsrRomSize
            ? rom
            : throw new ArgumentException($"{path} has {rom.Length} bytes; the RS232 card's DSR ROM has 4 KB.");
    }

    /// <summary>
    ///  Makes the P-Code card from its ROMs' and GROMs' dumps in the console's ROM folder, or in its
    ///  <c>ti99_pcode</c> folder or the <c>ti99_4a</c> folder the console's dumps may be in; without any of them, builds
    ///  it from the SDK's sources.
    /// </summary>
    /// <param name="directory">The folder, or null when there is none.</param>
    /// <param name="build">Whether the SDK's build may take the missing dumps' place.</param>
    /// <param name="sources">The SDK's ROM source directory, or null for the one beside the host.</param>
    /// <returns>The card.</returns>
    /// <exception cref="ArgumentException">
    ///  A chip is the wrong size, or missing with another there or no build to take its place.
    /// </exception>
    internal static Ti99PcodeCard LoadPcodeCard(string? directory, bool build, string? sources = null)
    {
        const string Needed = $"MAME's {PcodeSet} set";
        if (directory is null)
        {
            return build
                ? Ti99SdkModules.BuildPcodeCard(sources)
                : throw new ArgumentException($"The P-Code card needs {Needed}: set romDirectory to its folder.");
        }

        string[] folders = [directory, Path.Join(directory, PcodeSet), Path.Join(directory, "ti99_4a")];
        if (build && !s_pcodeChips.Any(chip => folders.Any(folder => File.Exists(Path.Join(folder, chip.Name)))))
        {
            return Ti99SdkModules.BuildPcodeCard(sources);
        }

        byte[][] chips = [.. s_pcodeChips.Select(Chip)];
        return new(chips[0], chips[1], chips[2..]);

        byte[] Chip((string Name, int Size) chip)
        {
            string path = folders.Select(folder => Path.Join(folder, chip.Name)).FirstOrDefault(File.Exists)
                ?? throw new ArgumentException(
                    $"The P-Code card needs {Needed}: {Path.Join(directory, chip.Name)} is missing.");

            byte[] contents = File.ReadAllBytes(path);
            return contents.Length == chip.Size
                ? contents
                : throw new ArgumentException($"{path} has {contents.Length} bytes; the chip has {chip.Size}.");
        }
    }

    // The first byte of a DSR ROM's standard header.
    private const byte DsrHeader = 0xAA;

    // Loads the cartridge's RAM, which its battery keeps, from the launch's file when it exists, and keeps the file to
    // save it to.
    private void KeepCartridgeRam(string path)
    {
        if (_machine.Cartridge is not { Ram.IsEmpty: false } cartridge)
        {
            throw new ArgumentException(
                "cartridgeRam keeps a cartridge's RAM, and the launch has no cartridge with RAM: leave it out.");
        }

        _cartridgeRamPath = path;
        if (!File.Exists(path)) { return; }

        byte[] saved = File.ReadAllBytes(path);
        if (saved.Length != cartridge.Ram.Length)
        {
            throw new ArgumentException(
                $"The cartridge RAM {path} has {saved.Length} bytes; the cartridge's RAM has {cartridge.Ram.Length}.");
        }

        saved.CopyTo(cartridge.Ram);
        _savedCartridgeRam = saved;
    }

    // Whether a launch without another cartridge has TI Extended BASIC's: as it says, else for a program that names it.
    private static bool WantsExtendedBasic(JsonObject args)
    {
        bool dumps = LaunchRoms.Mode(args) == "dumps";
        if (args.Bool("tiExtendedBasic") is { } wanted)
        {
            return wanted && dumps
                ? throw new ArgumentException(
                    "tiExtendedBasic is the SDK's build of the cartridge, which roms dumps refuses: give a dump as cartridge.")
                : wanted;
        }

        return !dumps
            && args.FullPath("basic") is { } program
            && File.Exists(program)
            && BasicSource.Analyze(File.ReadAllText(program), path: program).Dialect is TiExtendedBasicDialect;
    }

    // The cartridge from a package, or from its ROM's and GROMs' images.
    private static Ti99Cartridge Cartridge(string? path, string? groms)
    {
        byte[] bytes = Image(path), gromBytes = Image(groms);
        if (Ti99CartridgePackage.IsPackage(gromBytes))
        {
            throw new ArgumentException("A .rpk package goes in cartridge, not cartridgeGroms.");
        }

        bool package = Ti99CartridgePackage.IsPackage(bytes);
        if (package && groms is not null)
        {
            throw new ArgumentException("A .rpk package holds its own GROMs: leave cartridgeGroms out.");
        }

        try
        {
            return package ? Ti99CartridgePackage.Read(bytes) : Ti99CartridgePackage.FromImage(path, bytes, gromBytes);
        }
        catch (InvalidDataException exception)
        {
            string files = path is null ? $"GROMs {groms}" : groms is null ? path : $"{path} with {groms}";
            throw new ArgumentException($"The cartridge {files} cannot be loaded: {exception.Message}", exception);
        }
    }

    // A recording to play on a recorder, if one is given.
    private static void Play(Ti99CassetteDrive drive, string? path)
    {
        if (path is null) { return; }
        (LevelTape tape, string full) = TapeMedia.LoadLevels(path);
        drive.Play(tape, full);
    }

    // A cartridge's image, read whole, or none.
    private static byte[] Image(string? path)
    {
        if (path is null) { return []; }
        if (!File.Exists(path)) { throw new ArgumentException($"The cartridge image {path} doesn't exist."); }
        try
        {
            return File.ReadAllBytes(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"The cartridge {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Loads the console ROM and GROMs from a folder of dumps, or from its <c>ti99_4a</c> folder, or the
    ///  99/4's <c>ti99_4</c>.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="model">
    ///  The console. The 99/4QI's are the 99/4A's but for its GROM 0, in the folder, or in a <c>ti99_4qi</c> folder
    ///  there or beside them.
    /// </param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="FileNotFoundException">A chip is missing.</exception>
    /// <remarks>
    ///  <para>
    ///   The ROM's halves are its chips': U610 drives CD0-CD7, the even byte, the most significant as the TMS 9900
    ///   orders a word's bytes (TMS 9900 data manual §2), and U611 CD8-CD15, the odd one (schematic sheet 2), so the
    ///   halves interleave with U610's first.
    ///  </para>
    /// </remarks>
    internal static Ti99Roms LoadRoms(string directory, Ti99Model model = Ti99Model.Ti994A)
    {
        bool original = model == Ti99Model.Ti994;
        string[] roms = original ? s_originalRoms : s_roms;
        string[] groms = original ? s_originalGroms : s_groms;
        string set = Path.Join(directory, original ? OriginalSet : ConsoleSet);
        string folder = !File.Exists(Path.Join(directory, roms[0])) && Directory.Exists(set) ? set : directory;
        byte[] high = File.ReadAllBytes(Path.Join(folder, roms[0]));
        byte[] low = File.ReadAllBytes(Path.Join(folder, roms[1]));
        if (high.Length != Ti99Bus.RomSize / 2 || low.Length != Ti99Bus.RomSize / 2)
        {
            throw new ArgumentException($"{roms[0]} and {roms[1]} are 4 KB each.", nameof(directory));
        }

        string first = Path.Join(folder, groms[0]);
        if (model == Ti99Model.Ti994QI)
        {
            string[] places =
            [
                Path.Join(folder, QiGrom),
                Path.Join(directory, QiGrom),
                Path.Join(directory, QiSet, QiGrom),
                Path.Join(folder, "..", QiSet, QiGrom)
            ];

            first = places.FirstOrDefault(File.Exists) ?? throw new FileNotFoundException(message: null, QiGrom);
        }

        byte[] contents =
        [
            .. File.ReadAllBytes(first),
            .. groms.Skip(1).SelectMany(name => File.ReadAllBytes(Path.Join(folder, name)))
        ];

        return new Ti99Roms(Words(high, low), contents);
    }
}
