// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;
using Retrocore.Hosting.Roms;

namespace Retrocore.Hosting;

/// <summary>
///  The Apple IIe as the debugger sees it: a 6502 or 65C02, the IIe's memory areas, and its text, video, beam
///  and Disk II views.
/// </summary>
internal sealed partial class Apple2DebugTarget : DebugTargetBase, IZ80CardHost, IMediaSkipTarget
{
    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);


    private readonly Apple2Machine _machine;
    private readonly Dictionary<string, Func<JsonObject, JsonObject>> _requests;
    private ApplePascalRuntime? _pascal;
    private ILanguageRuntime[]? _runtimes;
    private readonly Apple2Model _model;
    private readonly DebugCallStack _calls;
    private readonly byte[] _pixels = new byte[Apple2Video.Width * Apple2Video.Height * 4];
    private bool _fastIo;

    // The sectors per track of each slot's Disk II firmware, when it was built from the SDK's sources.
    private readonly Dictionary<int, int> _diskSectors = [];
    // The beam positions scanline breakpoints stop at, as cycles within the frame, and the next one due.
    private int[] _beamBreaks = [];
    private ulong? _nextBeamCycle;

    // The cycles of the last step, for the line it ran: the machine's on an Apple IIc Plus.
    private int _lastCycles = 1;

    // A CONTROL-RESET whose handler has not yet started: the 6502's reset sequence runs first.
    private bool _resetPending;
    private DebugAudioSink? _sound;
    private string _soundMode = "speaker";
    private readonly AppleSoftInterpreter _appleSoft;
    private Apple2LaunchRomSources? _launchRomSources;

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Apple2Machine Machine => _machine;

    /// <summary>
    ///  Creates the target for a launched IIe.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">Its model.</param>
    internal Apple2DebugTarget(Apple2Machine machine, Apple2Model model)
    {
        _machine = machine;
        _model = model;
        _calls = new(machine.Bus);
        _appleSoft = new(this);
        Screen = Screens[0];
        _requests = new()
        {
            ["apple2/text"] = _ => TextFrame(),
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? false),
            ["apple2/beam"] = _ => Beam(),
            ["apple2/disk"] = _ => DiskState(),
            ["apple2/button"] = Button,
            ["apple2/mouse"] = Mouse,
            ["apple2/sound"] = Sound,
            ["apple2/fastDisk"] = FastDiskRequest,
            [KoalaPad.RequestName] = args => KoalaPad.Request(_pad, args)
        };

        Requests = _requests;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its BASIC, then Apple Pascal.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<ILanguageRuntime> Runtimes => _runtimes ??= [.. base.Runtimes, Pascal];

    /// <summary>
    ///  Gets Apple Pascal's p-machine on this machine, which <see cref="Runtimes"/> lists after its BASIC.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>SYSTEM.APPLE</c> runs from the language card's RAM at <c>$D000-$FFFF</c>, so Pascal needs 64K. It uses both
    ///   of the card's banks at <c>$D000</c>, and is looked for in each. 1.3 on a 128K IIe fetches its code from the
    ///   auxiliary 64K, which the interpreter's code bank follows at each fetch.
    ///  </para>
    /// </remarks>
    internal ApplePascalRuntime Pascal => _pascal ??= new ApplePascalRuntime(
        this,
        "Apple Pascal",
        new Apple2PascalMemory(_machine.Bus),
        _machine.Bus.Peek,
        [address => LanguageCard(Apple2MemoryArea.MainLanguageCard, address), address => LanguageCard(Apple2MemoryArea.MainLanguageCardBank1, address)],
        (0xD000, 0x10000),
        extended: false,
        () => 0,
        () => _model.IsIIc()
            ? PortDrives.Select(drive => drive.Disk).OfType<WozDisk>()
            : _machine.Drives.Select(drive => drive.Disk).OfType<WozDisk>(),
        () => CycleCount,
        () => (_machine.Bus.Switches & Apple2Switches.RamRead) != 0 ? (byte)1 : (byte)0);

    // The language card's RAM at an address, bank 1 below $E000 for that bank's area; the CPU's view elsewhere.
    private byte LanguageCard(Apple2MemoryArea area, ushort address)
    {
        Apple2Bus bus = _machine.Bus;
        if (area == Apple2MemoryArea.MainLanguageCardBank1 && address >= 0xE000)
        {
            area = Apple2MemoryArea.MainLanguageCard;
        }

        return bus.PeekArea(area, address, out byte value) ? value : bus.Peek(address);
    }

    /// <summary>
    ///  Launches a IIe from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   An IIe's ROMs, and its Disk II cards', come from the ROM library unless <c>roms</c> is text or there is a
    ///   <c>romDirectory</c>. The others are the dumps or the SDK's build of the same chips from its sources in
    ///   <c>sdkRoms</c>, or beside the host, by <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, the model's
    ///   variable (<see cref="RomVariable"/>) or the cache's folder for the model (<see cref="RomFolder"/>).
    ///   <c>basicSource</c> chooses the native source by default or the MACRO-10 overlay for the SDK's build.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments, such as <c>romDirectory</c>, <c>model</c> and <c>diskImage</c>.</param>
    /// <param name="prepareSdkModules">Whether the caller will add SDK source maps after boot.</param>
    /// <param name="previousRomSources">The previous successful launch's verified assemblies.</param>
    /// <returns>The target, reset and past its first cycles.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static Apple2DebugTarget Launch(
        JsonObject args,
        bool prepareSdkModules = false,
        Apple2LaunchRomSources? previousRomSources = null)
    {
        Apple2Model model = Model(args.String("model"));
        BasicSourceKind basicSource = args.String("basicSource") switch
        {
            null or "native" => BasicSourceKind.Native,
            "macro10" => BasicSourceKind.Macro10,
            _ => throw new ArgumentException("basicSource must be native or macro10.")
        };

        string? sdk = args.FullPath("sdkRoms");
        if (model.IsIIc()) { return LaunchIIc(args, model, basicSource, sdk); }
        if (args.String("romVersion") is not (null or "auto"))
        {
            throw new ArgumentException("romVersion is the Apple IIc's.");
        }

        if (args.Int("memoryCard") is not (null or 0))
        {
            throw new ArgumentException("memoryCard is the Apple IIc's and IIc Plus's.");
        }

        if (args["accelerator"] is not null)
        {
            throw new ArgumentException("accelerator is the Apple IIc Plus's.");
        }

        if (LaunchUniDisks.Count(args) != 0)
        {
            string option = args["uniDisks"] is null ? "uniDiskImages" : "uniDisks";
            throw new ArgumentException($"{option} is the Apple IIc's, IIc Plus's and IIgs's, for their disk ports.");
        }

        if (args["disks"] is JsonArray { Count: > 0 })
        {
            throw new ArgumentException("disks is the Apple IIc's and IIc Plus's: use diskImage.");
        }

        if (args.String("controllerType") == MouseType)
        {
            throw new ArgumentException("controllerType mouse is the Apple IIc's and IIc Plus's: mouse puts a mouse card in a slot.");
        }

        string? diskImage = args.String("diskImage");
        string? dos = args.String("dos");
        if (dos is not (null or "3.3" or "3.2")) { throw new ArgumentException("dos must be 3.3 or 3.2."); }
        if (dos is not null && diskImage is not null)
        {
            throw new ArgumentException("Give dos or diskImage, not both.");
        }

        bool thirteenSectors = dos == "3.2" || (args["diskSectors"] is null && NeedsThirteenSectors(diskImage));

        int dosYear = args.Int("dosYear") ?? 1983;
        if (dosYear is not (1983 or 1980)) { throw new ArgumentException("dosYear must be 1983 or 1980."); }


        // The II's Monitor is the original or the Autostart ROM; the other models' Monitors are their own.
        string? monitor = args.String("monitor");
        if (monitor is not null && (model != Apple2Model.II || monitor is not ("original" or "autostart")))
        {
            throw new ArgumentException("monitor is the II's: original or autostart.");
        }

        bool autostart = model != Apple2Model.II || monitor == "autostart";

        bool packagedSdk = sdk is null && SdkModules.DefaultDirectory is null;
        // The packaged sources' verified assemblies, kept for the next launch of the same variant: the build's ROMs
        // come from them, and the source maps assemble them for the dumps too.
        Apple2LaunchRomSources? launchSources = null;
        if (prepareSdkModules && packagedSdk && basicSource == BasicSourceKind.Native)
        {
            string directory = SdkModules.Apple2Directory(directory: null);
            launchSources = previousRomSources?.Matches(directory, model, autostart, basicSource) == true
                ? previousRomSources
                : new(directory, model, autostart);
        }

        // An IIe's ROMs, and its Disk II cards', come from the ROM library.
        RomSelector? selector = RomsFor(args, model, sdk, basicSource, launchSources);
        RomSelection? board = selector?.Select(RomsOf(model));
        LaunchRoms.Require(args, board);
        (Apple2Roms roms, string? dumps) = board is not null
            ? (RomsIn(board), null)
            : LaunchRoms.Choose(
                args,
                RomVariable(model),
                RomFolder(model),
                folder => LaunchRoms.Load(
                    () => Apple2Roms.LoadFromDirectory(model, folder, autostart),
                    $"the {ModelName(model)}'s chip dumps"),
                () => SdkModules.BuildRoms(model, sdk, autostart, basicSource, launchSources));

        // A DOS launch boots a disk built later, once the program is known, in the 16- or 13-sector card.
        RomSelection? diskRoms = null;
        DiskIIFirmware? firmware = dos is null
            ? DiskFirmware(args, diskImage, thirteenSectors, BuildDiskII)
            : BuildDiskII(dos == "3.2" ? 13 : 16);

        // Programmer's Aid #1 in the II's D0 socket, which is otherwise empty.
        bool programmersAid = args.Bool("programmersAid") ?? false;
        if (programmersAid && model != Apple2Model.II)
        {
            throw new ArgumentException("programmersAid is the II's: Programmer's Aid #1 is a chip for its D0 socket.");
        }

        if (programmersAid)
        {
            // A chip in the cache's folder that cannot be used is passed over for the build, as the board's are.
            bool named = dumps is not null && LaunchRoms.IsNamed(args, RomVariable(model), dumps);
            roms = WithProgrammersAid(roms, dumps, named, sdk);
        }

        // diskController blockController with no diskImage and no dos installs the card with its slot empty, for a disk
        // to go in later: from the Drives view, a saved machine or the recovery journal.
        bool emptyBlockController = dos is null && diskImage is null && args.String("diskController") == "blockController";
        Apple2Machine machine = Apple2Loader.Load(model, roms, diskImage, firmware, emptyBlockController);
        int revision = args.Int("boardRevision") ?? 1;
        if (revision is not (0 or 1) || (revision == 0 && model != Apple2Model.II))
        {
            throw new ArgumentException("boardRevision is the II's: 0 or 1.");
        }

        machine.Bus.Video.Revision0 = revision == 0;

        // The II and II Plus came with 16, 32 or 48 KB on the board; the IIe always has 48.
        int ram = args.Int("ramKilobytes") ?? 48;
        if (ram is not (16 or 32 or 48) || (model.IsIIe() && ram != 48))
        {
            throw new ArgumentException("ramKilobytes is the II's and II Plus's: 16, 32 or 48.");
        }

        machine.Bus.RamKilobytes = ram;
        Apple2DebugTarget target = new(machine, model)
        {
            _launchRomSources = launchSources,
            _romSelector = selector,
            _mayMissRoms = LaunchRoms.MayMiss(args),
            _boardRoms = board,
            SdkRoms = sdk,
            BasicSource = basicSource,
            Dos = dos,
            DosYear = dosYear,
            Autostart = autostart,
            ProgrammersAid = programmersAid,
            RomDumps = dumps,
            FirmwareRoms = model.IsIIe() ? null : FirmwareRomDirectory(args, model, dumps)
        };

        if (diskRoms is not null) { target._diskRoms[6] = diskRoms; }

        // Slot 0 of a II or II Plus: the II Plus's language card unless the launch says otherwise, or the firmware
        // card with the other model's BASIC.
        string slot0 = args.String("slot0") ?? (model == Apple2Model.IIPlus ? "languageCard" : "empty");
        if (model.IsIIe() && args["slot0"] is not null)
        {
            throw new ArgumentException("slot0 is the II's and II Plus's.");
        }

        if (!model.IsIIe())
        {
            switch (slot0)
            {
                case "languageCard":
                    machine.Bus.InstallLanguageCard();
                    break;
                case "firmwareCard":
                    target.HardwareAction("slot0", "addFirmwareCard", []);
                    break;
                case "empty":
                    break;
                default:
                    throw new ArgumentException("slot0 must be languageCard, firmwareCard or empty.");
            }
        }

        machine.Run(cycles: 7);
        if (machine.Bus.DiskII.IsInstalled && args.String("diskBootRom") is null)
        {
            target._diskSectors[6] = args.Int("diskSectors") ?? (thirteenSectors ? 13 : 16);
        }

        // The Mockingboard is a card a launch puts in; asking to hear it puts it in unless the launch says not to, and
        // then the speaker is all there is to hear.
        string sound = args.String("sound") ?? "speaker";
        if (args.Bool("mockingboard") ?? sound == "mockingboard") { machine.Bus.InstallMockingboard(); }
        if (args.Int("mouse") is { } mouse and not 0) { target.HardwareAction($"slot{mouse}", "addMouse", []); }
        target.InstallDisk35(args);
        foreach ((int slot, string? image) in ProFileMedia.LaunchCards(args, "a free slot, 1 to 7"))
        {
            target.HardwareAction($"slot{slot}", "addProFile", []);
            if (image is not null && machine.Bus.ProFileIn(slot) is { } card)
            {
                ProFileMedia.Insert(card.Drive, image);
            }
        }

        foreach ((int slot, string action, JsonObject card) in SuperSerialCards.LaunchCards(args, "a free slot, 1 to 7"))
        {
            target.HardwareAction($"slot{slot}", action, card);
        }

        if (args.Bool("videoterm") ?? false)
        {
            if (model.IsIIe())
            {
                throw new ArgumentException("videoterm needs an Apple II or II Plus: a IIe has 80 columns of its own.");
            }

            if (!machine.Bus.IsSlotFree(3))
            {
                throw new ArgumentException("videoterm needs slot 3, which has another card.");
            }

            target.HardwareAction("slot3", VideotermCards.Add, []);
        }

        foreach ((int slot, JsonObject card) in GrapplerCards.LaunchCards(args, takesPrinter: true))
        {
            if (!machine.Bus.IsSlotFree(slot))
            {
                throw new ArgumentException(
                    $"grapplerCards: slot {slot} is not free for a Grappler+. The launch's printer option brings one in slot 1 when "
                        + "there are none.");
            }

            target.HardwareAction($"slot{slot}", GrapplerCards.Add, card);
        }

        foreach ((int slot, JsonObject card) in ScsiCards.LaunchCards(args))
        {
            target.HardwareAction($"slot{slot}", ScsiCards.Add, card);
            if (machine.Bus.ScsiIn(slot) is { } scsi) { ScsiCards.InsertDisks(scsi, card); }
        }

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(sound == "mockingboard" && !machine.Bus.MockingboardInstalled ? "speaker" : sound);
        if (args.Int("softCard") is { } softCard)
        {
            if (softCard is < 1 or > 7 || !machine.Bus.IsSlotFree(softCard))
            {
                throw new ArgumentException($"softCard: slot {softCard} is not free for the Z80 SoftCard.");
            }

            machine.Bus.InstallSoftCard(softCard);
        }

        target.FastDisk = args.Bool("fastDisk") ?? true;
        if (KoalaPad.IsLaunched(args)) { target.ConnectPad(); }
        target.StartControllers(args);
        return target;

        DiskIIFirmware BuildDiskII(int sectors)
        {
            if (selector is null) { return SdkModules.BuildDiskII(sectors, sdk); }
            diskRoms = SelectDiskII(selector, slot: 6, sectors);
            LaunchRoms.Require(args, diskRoms);
            return DiskFirmwareIn(diskRoms);
        }
    }

    /// <summary>
    ///  Gets the environment variable that names a model's ROM dumps when the launch gives no
    ///  <c>romDirectory</c>.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>
    ///  <c>RETROCORE_IIE_ROMS</c> for the IIe models, <c>RETROCORE_IIPLUS_ROMS</c> for the II Plus,
    ///  <c>RETROCORE_II_ROMS</c> for the II and <c>RETROCORE_IIC_ROMS</c> for the IIc and IIc Plus.
    /// </returns>
    internal static string RomVariable(Apple2Model model) => model switch
    {
        Apple2Model.IIPlus => "RETROCORE_IIPLUS_ROMS",
        Apple2Model.II => "RETROCORE_II_ROMS",
        Apple2Model.IIc or Apple2Model.IIcPlus => "RETROCORE_IIC_ROMS",
        _ => "RETROCORE_IIE_ROMS"
    };

    /// <summary>
    ///  Gets the folder in the cache where a model's dumps are looked for when the launch names none.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>
    ///  <c>apple2-roms/APPLE IIe</c> for the IIe models, which holds the unenhanced and enhanced chips side by side,
    ///  <c>apple2-roms/APPLE II+</c> for the II Plus and <c>apple2-roms/APPLE II</c> for the II, as the dumps' archive
    ///  names them, and <c>apple2c-roms/extract</c> for the IIc and IIc Plus, which holds a folder for each of MAME's sets.
    /// </returns>
    internal static string RomFolder(Apple2Model model) => model switch
    {
        Apple2Model.IIPlus => "apple2-roms/APPLE II+",
        Apple2Model.II => "apple2-roms/APPLE II",
        Apple2Model.IIc or Apple2Model.IIcPlus => "apple2c-roms/extract",
        _ => "apple2-roms/APPLE IIe"
    };

    private static string ModelName(Apple2Model model) => model switch
    {
        Apple2Model.IIPlus => "II Plus",
        Apple2Model.II => "II",
        Apple2Model.IIeEnhanced => "enhanced IIe",
        _ => "IIe"
    };

    // Where a firmware card's ROMs are: the other model's dumps, given, in one of the user's folders unless romDirectory
    // names the board's, or named by its variable, or in its folder
    // beside this model's (APPLE II+ beside APPLE II, as the dumps and the cache lay them out), when the board's ROMs
    // are dumps. The card is the other model's board ROMs, so it follows the board: on the SDK's build, the card is
    // the SDK's build too, and a folder beside that does not hold the other model's chips is passed over for it.
    private static string? FirmwareRomDirectory(JsonObject args, Apple2Model model, string? dumps)
    {
        string? given = args.String("firmwareCardRoms");
        Apple2Model other = model == Apple2Model.II ? Apple2Model.IIPlus : Apple2Model.II;
        if (!string.IsNullOrWhiteSpace(given)) { return given; }
        if (dumps is null) { return null; }
        if (string.IsNullOrWhiteSpace(args.String("romDirectory")) && LaunchRoms.UserFolders(args).FirstOrDefault(Holds) is { } kept)
        {
            return kept;
        }

        if (Environment.GetEnvironmentVariable(RomVariable(other)) is { } named && !string.IsNullOrWhiteSpace(named))
        {
            return named;
        }

        string folder = Path.TrimEndingDirectorySeparator(dumps);
        if (Path.GetDirectoryName(folder) is not { } parent) { return null; }

        string beside = Path.Join(parent, other == Apple2Model.IIPlus ? "APPLE II+" : "APPLE II");
        return Holds(beside) ? beside : null;

        bool Holds(string candidate) =>
            LaunchRoms.LoadFrom(candidate, named: false, from => Apple2Roms.LoadFirmwareCard(other, from)) is not null;
    }

    /// <summary>
    ///  Gets whether a II has the Autostart Monitor; the II Plus always does.
    /// </summary>
    internal bool Autostart { get; init; }

    /// <summary>
    ///  Gets the AppleSoft listing used for the ROM and debugger source map.
    /// </summary>
    internal BasicSourceKind BasicSource { get; init; }

    /// <summary>
    ///  Gets whether a II's D0 socket holds Programmer's Aid #1.
    /// </summary>
    internal bool ProgrammersAid { get; init; }

    // A II's ROMs with Programmer's Aid #1 at $D000-$D7FF: the launch's dump of the chip when it has one, else the
    // SDK's build, which matches it.
    private static Apple2Roms WithProgrammersAid(Apple2Roms roms, string? dumps, bool named, string? sdk)
    {
        byte[] system = roms.System.ToArray();
        byte[] aid = AidDump(dumps, named)
            ?? SdkModules.AssembleProgrammersAid(SdkModules.ProgrammersAidPath(sdk)).Sections[0].Bytes.ToArray();

        // The ROMs hold $C000-$FFFF, so $D000 is $1000 in.
        aid.CopyTo(system.AsSpan(0x1000));
        return new Apple2Roms(system, roms.Characters);
    }

    // Programmer's Aid #1's dump beside the II's, or null for its build when it is not there. One that is the wrong
    // size or cannot be read refuses the launch from a folder the launch names, and is passed over in the cache's.
    private static byte[]? AidDump(string? dumps, bool named)
    {
        if (string.IsNullOrWhiteSpace(dumps)) { return null; }
        string chip = Path.Join(dumps, Apple2Roms.ProgrammersAidChip);
        try
        {
            // The chip is read, not looked for, so one that is there but cannot be read is not taken for missing.
            return LaunchRoms.Load(() => File.ReadAllBytes(chip) switch
            {
                { Length: SdkModules.ProgrammersAidSize } aid => aid,
                var aid => throw new InvalidDataException(
                    $"{Apple2Roms.ProgrammersAidChip} is {aid.Length} bytes, not {SdkModules.ProgrammersAidSize}."),
            }, "Programmer's Aid #1's chip");
        }
        catch (ArgumentException exception) when (exception.InnerException is FileNotFoundException)
        {
            return null;
        }
        catch (ArgumentException) when (!named)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets whether the machine's BASIC in ROM is Integer BASIC: a II's, unless its AppleSoft firmware card answers,
    ///  or a II Plus's Integer BASIC firmware card when it answers.
    /// </summary>
    internal bool RunsIntegerBasic => (_model == Apple2Model.II) != _machine.Bus.FirmwareCardActive && !_model.HasIIeFeatures();

    /// <summary>
    ///  Starts Integer BASIC at its cold start, $E000, once the Monitor's reset has set up the screen: the original
    ///  Monitor's reset stops at its * prompt rather than starting BASIC.
    /// </summary>
    internal void StartIntegerBasic()
    {
        _machine.Run(cycles: 1_000_000);
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
        ProgramCounter = 0xE000;
        _integerChecked = ulong.MaxValue;
    }

    /// <summary>
    ///  Gets the folder of the ROM dumps a II or II Plus firmware card holds, or null when there is none to use.
    /// </summary>
    internal string? FirmwareRoms { get; init; }

    /// <summary>
    ///  Gets the folder of the dumps the board's ROMs came from, or null when they are the SDK's build.
    /// </summary>
    internal string? RomDumps { get; init; }

    /// <summary>
    ///  Gets the model a launch's <c>model</c> names: <c>ii</c>, <c>iiplus</c>, <c>iie</c>, <c>iie-enhanced</c>
    ///  (the default), <c>iic</c> or <c>iic-plus</c>, or the IIe's older names <c>original</c> and <c>enhanced</c>.
    /// </summary>
    /// <param name="name">The launch's <c>model</c>, or null.</param>
    /// <returns>The model.</returns>
    /// <exception cref="ArgumentException">The name is unknown, or names a model not yet emulated.</exception>
    internal static Apple2Model Model(string? name) => name switch
    {
        null or "iie-enhanced" or "enhanced" => Apple2Model.IIeEnhanced,
        "iie" or "original" => Apple2Model.IIe,
        "iiplus" => Apple2Model.IIPlus,
        "ii" => Apple2Model.II,
        "iic" => Apple2Model.IIc,
        "iic-plus" => Apple2Model.IIcPlus,
        _ => throw new ArgumentException("model must be ii, iiplus, iie, iie-enhanced, iic or iic-plus.")
    };

    // apple2/button: presses or releases Open Apple (0), Closed Apple (1) or the game port's third button (2).
    private JsonObject Button(JsonObject args)
    {
        int button = args.Int("button") ?? throw new ArgumentException("button is required.");
        if (button is < 0 or > 2) { throw new ArgumentException("button must be 0, 1 or 2."); }
        _machine.Bus.SetButton(button, args.Bool("pressed") ?? throw new ArgumentException("pressed is required."));
        return [];
    }

    // apple2/mouse: moves the mouse card's mouse by dx and dy, or puts it at x and y, each a fraction from 0 to 1 of
    // the bounds the program set, and sets its button when pressed is given; it says whether the program has the
    // mouse on. Without the card, nothing happens. The IIc's own mouse only moves.
    private JsonObject Mouse(JsonObject args)
    {
        if (_machine.Bus.Ports is { } ports) { return MoveMouse(ports.Mouse, args); }
        if (_machine.Bus.MouseSlot == 0) { return []; }
        Apple2MouseCard mouse = _machine.Bus.Mouse;
        if (args.Double("x") is { } across && args.Double("y") is { } down)
        {
            mouse.Place(across, down);
        }
        else
        {
            mouse.Move(args.Int("dx") ?? 0, args.Int("dy") ?? 0);
        }

        if (args.Bool("pressed") is { } pressed) { mouse.Button = pressed; }
        return new JsonObject { ["on"] = mouse.IsOn };
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   The IIe adds an RGB monitor, through an RGB card in its auxiliary slot, and the IIc through an adapter on its video
    ///   expansion connector.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Screens => _model.HasIIeFeatures() ? DebugScreens.Apple2Rgb : DebugScreens.CompositeFirst;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    /// <remarks>
    ///  <para>
    ///   A monochrome monitor shows each of the 560 dots on its own, rather than the color a run of them makes.
    ///  </para>
    /// </remarks>
    public override string Screen
    {
        get => _machine.Bus.Video.Monitor switch
        {
            Apple2Monitor.ColorRgb => DebugScreens.Rgb,
            Apple2Monitor.Composite => DebugScreens.Composite,
            Apple2Monitor.Television => DebugScreens.Television,
            Apple2Monitor.Green => DebugScreens.Green,
            Apple2Monitor.Amber => DebugScreens.Amber,
            Apple2Monitor.White => DebugScreens.White,
            _ => DebugScreens.Color
        };

        set => _machine.Bus.Video.Monitor = ParseScreen(DebugScreens.Require(value, Screens));
    }

    // The launch's and the panel's names for the monitors.
    private static Apple2Monitor ParseScreen(string screen) => screen switch
    {
        DebugScreens.Color => Apple2Monitor.Color,
        DebugScreens.Rgb => Apple2Monitor.ColorRgb,
        DebugScreens.Composite => Apple2Monitor.Composite,
        DebugScreens.Television => Apple2Monitor.Television,
        DebugScreens.Green => Apple2Monitor.Green,
        DebugScreens.Amber => Apple2Monitor.Amber,
        DebugScreens.White => Apple2Monitor.White,
        _ => throw new ArgumentException("screen must be color, composite, tv, rgb, white, green or amber.")
    };

    // apple2/sound: changes what the panel hears while running, as the launch's sound option does.
    // apple2/fastDisk: turns fast disk on or off.
    private JsonObject FastDiskRequest(JsonObject args)
    {
        FastDisk = args.Bool("enabled") ?? throw new ArgumentException("enabled is required.");
        return new JsonObject { ["enabled"] = FastDisk };
    }

    private JsonObject Sound(JsonObject args)
    {
        SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
        return new JsonObject { ["mode"] = _soundMode };
    }

    // off attaches no sink, so the mixer only counts cycles; speaker mixes the speaker alone, in mono, costing about
    // 2%; mockingboard adds the two AY chips in stereo, which costs about 28% because their output is worked out
    // every cycle.
    private void SetSound(string mode)
    {
        Apple2Audio audio = _machine.Bus.Audio;
        _sound = mode switch
        {
            "off" => null,
            "speaker" => new DebugAudioSink(channels: 1, audio.SampleRate),
            "mockingboard" when _machine.Bus.MockingboardInstalled => new DebugAudioSink(channels: 2, audio.SampleRate),
            "mockingboard" => throw new ArgumentException("The Mockingboard is not in slot 4 to hear."),
            _ => throw new ArgumentException("sound must be off, speaker or mockingboard.")
        };

        audio.MixMockingboard = mode == "mockingboard";
        audio.Sink = _sound;
        _soundMode = mode;
    }

    /// <inheritdoc/>
    internal override (int Rate, int Channels)? AudioFormat => _sound?.Format;

    /// <inheritdoc cref="IAudioOutput.Take()"/>
    public override JsonObject? TakeAudio() => TakeAudio(out PcmBlock block) ? block.ToJson() : null;

    /// <inheritdoc cref="IAudioOutput.Take(out PcmBlock)"/>
    public override bool TakeAudio(out PcmBlock block)
    {
        if (_sound is null)
        {
            block = default;
            return false;
        }

        return _sound.Take(_machine, out block);
    }

    /// <summary>
    ///  Gets whether an image is of a disk that only the 13-sector card starts: a <c>.d13</c>, or a copy of the disk's bits that
    ///  holds one.
    /// </summary>
    /// <param name="diskImage">The image's path, or null for none.</param>
    /// <returns>Whether it is: not for one that can't be read, which is the drive's to refuse.</returns>
    internal static bool NeedsThirteenSectors(string? diskImage)
    {
        if (diskImage is null) { return false; }
        string extension = Path.GetExtension(diskImage).ToLowerInvariant();
        if (extension is not (".woz" or ".nib")) { return extension == ".d13"; }
        try
        {
            return SectorDiskReader.StartsAsThirteenSector(DiskIIImage.Load(File.ReadAllBytes(diskImage), extension).Disk);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            return false;
        }
    }

    // The launch's controller, when it has no dos: the one diskController names, else the Disk II in slot six for
    // diskBootRom or a floppy image, else the Retrocore Block Controller in slot seven for a .po, .hdv, .2mg or
    // .chd image.
    // With no image, the Disk II goes in empty; the launch installs the empty Block Controller itself. The Disk II's
    // ROMs are the given dumps, or the 16- or 13-sector ones it is built with.
    private static DiskIIFirmware? DiskFirmware(JsonObject args, string? diskImage, bool thirteenSectors, Func<int, DiskIIFirmware> build)
    {
        bool blockImage = diskImage is not null && ProFileMedia.IsBlockImage(diskImage);

        string? p5 = args.String("diskBootRom");
        string? p6 = args.String("diskSequencerRom");
        if ((p5 is null) != (p6 is null)) { throw new ArgumentException("Both Disk II firmware paths are required."); }
        string fallback = p5 is not null || (diskImage is not null && !blockImage) ? "diskII" : "blockController";
        bool diskII = (args.String("diskController") ?? fallback) switch
        {
            "diskII" => true,
            "blockController" => false,
            _ => throw new ArgumentException("diskController must be diskII or blockController.")
        };

        if (!diskII)
        {
            return blockImage || diskImage is null
                ? null
                : throw new ArgumentException("The Retrocore Block Controller takes a ProDOS-order .po, .hdv, .2mg or .chd image.");
        }

        if (p5 is not null)
        {
            return new(
                File.ReadAllBytes(p5),
                File.ReadAllBytes(p6 ?? throw new ArgumentException("Missing sequencer ROM.")),
                (args.String("sequencerLayout") ?? "raw") switch
                {
                    "raw" => P6PromLayout.Raw,
                    "beneath-prodos" => P6PromLayout.BeneathProDos,
                    "boot-socket" => P6PromLayout.BootSocket,
                    _ => throw new ArgumentException("Unknown P6 sequencer layout.")
                });
        }

        // A 13-sector image needs the 13-sector card; anything else defaults to the 16-sector one.
        int sectors = args.Int("diskSectors") ?? (thirteenSectors ? 13 : 16);
        return sectors is 13 or 16
            ? build(sectors)
            : throw new ArgumentException("diskSectors must be 16 or 13.");
    }

    /// <inheritdoc/>
    public override string ThreadName => _model switch
    {
        Apple2Model.II => "II CPU",
        Apple2Model.IIPlus => "II Plus CPU",
        Apple2Model.IIc => "IIc CPU",
        Apple2Model.IIcPlus => "IIc Plus CPU",
        _ => "IIe CPU"
    };

    /// <inheritdoc/>
    public override string Cpu => _model.Processor().ToString();

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.ProgramCounter = (ushort)value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _machine.Processor.IsInstructionBoundary && !IsIdle;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A 6502 waiting in WAI for an interrupt. The enhanced IIe's Rockwell 65C02 has no WAI, nor have the IIc's NCR
    ///   65C02 and the other models' NMOS 6502, so it is never idle; the check keeps the stop rule the other 6502 targets have.
    ///  </para>
    /// </remarks>
    public override bool IsIdle => _machine.Processor.Status == ProcessorExecutionStatus.Waiting;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the SoftCard's Z80 has the bus, the card holds the 6502 at its next opcode fetch.
    ///  </para>
    /// </remarks>
    public override bool IsHeld =>
        _machine.Bus.SoftCard is { OwnsBus: true } && _machine.Processor.IsInstructionBoundary;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    public override bool InInstruction => _machine.Processor.CurrentOpCode is not null;

    /// <inheritdoc/>
    public override ulong CycleCount => _machine.Bus.CycleCount;

    /// <inheritdoc/>
    public override IMachineClock Clock => _machine;

    /// <inheritdoc/>
    public override IMemoryInspection MemoryInspection => _machine;

    /// <inheritdoc/>
    public override int ClockHertz => Clock.ReferenceHertz;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A step of an Apple IIc Plus's processor takes none, one or two of the machine's cycles, which are what a line counts.
    ///  </para>
    /// </remarks>
    public override int LineCycles => _lastCycles;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An Apple IIc Plus's processor has up to four cycles in one of the machine's.
    ///  </para>
    /// </remarks>
    public override bool HasOwnMachineClock => _model == Apple2Model.IIcPlus;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With fast disk on, while any slot's Disk II or the IIc's disk port has a drive motor turning: reading or writing,
    ///   and the second or so the drive takes to stop. Only the pacing changes; the machine runs the same cycles.
    ///  </para>
    /// </remarks>
    public override bool Accelerated
    {
        get
        {
            if (!FastDisk) { return false; }
            if (_machine.Bus.Ports is { } ports)
            {
                return ports.Disks.Devices.OfType<Machines.Devices.IDiskDrive>().Any(drive => drive.Head.Motor);
            }

            for (int slot = 1; slot <= 7; slot++)
            {
                if (_machine.Bus.DiskIIIn(slot) is { } card && (card.State(drive: 1).Motor || card.State(drive: 2).Motor))
                {
                    return true;
                }
            }

            return false;
        }
    }

    /// <summary>
    ///  Gets or sets whether running goes as fast as it can while a Disk II motor turns.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x6000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Apple2MemoryArea.MainRam;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => _model.DocumentationName();

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
        IsIIc ? s_portRegions : _machine.Bus.MockingboardInstalled ? s_mockingboardRegions : s_regions;

    private static readonly DebugRegion[] s_regions = AppleRegions();

    private static readonly DebugRegion[] s_mockingboardRegions = [.. s_regions.Select(Mockingboard)];

    // Slot 4's page as the Mockingboard's VIAs.
    private static DebugRegion Mockingboard(DebugRegion region) => region.Start switch
    {
        0xC400 => region with { Name = "Slot 4, the Mockingboard's VIAs", Kind = "io" },
        _ => region
    };

    // The II family's map, as the firmware and DOS use it.
    private static DebugRegion[] AppleRegions() =>
    [
        new("Zero page", 0x0000, 0x100, "ram"),
        new("Stack", 0x0100, 0x100, "ram"),
        new("Input buffer", 0x0200, 0x100, "ram"),
        new("Page 3, with DOS's and the Monitor's vectors", 0x0300, 0x100, "ram"),
        new("Text page 1", 0x0400, 0x400, "video", DebugRegion.AppleText),
        new("Text page 2", 0x0800, 0x400, "video", DebugRegion.AppleText),
        new("Hi-res page 1", 0x2000, 0x2000, "video", DebugRegion.AppleHires),
        new("Hi-res page 2", 0x4000, 0x2000, "video", DebugRegion.AppleHires),
        new("I/O and soft switches", 0xC000, 0x100, "io"),
        .. Enumerable.Range(1, 7).Select(slot => new DebugRegion($"Slot {slot} ROM", (ushort)(0xC000 + (slot << 8)), 0x100, "rom")),
        new("Expansion ROM, or a card's RAM", 0xC800, 0x800, "rom"),
        new("BASIC ROM, or the language card", 0xD000, 0x2800, "rom"),
        new("Monitor ROM, or the language card", 0xF800, 0x800, "rom")
    ];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override byte Peek(uint address) => _machine.Bus.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => _machine.Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Finishing a cycle the Z80's view started may run no 6502 cycle, and fetches no opcode.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        Advance(halfCycle: false);
        return Stepped && _machine.Processor.FetchedOpcode;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A T-state is half of the Apple's cycle.
    ///  </para>
    /// </remarks>
    public void StepTState() => Advance(halfCycle: true);

    /// <inheritdoc/>
    public bool StartsCycle => !_machine.MidCycle;

    /// <inheritdoc/>
    public bool Stepped { get; private set; }

    // Steps the machine and observes what the 6502 ran, if it stepped: while the SoftCard holds it, its last cycle is
    // an old one, but it runs beside the Z80 while the Z80 finishes an instruction after giving the bus back.
    private void Advance(bool halfCycle)
    {
        if (_startsSlow) { HoldEscape(); }
        ProcessorRegisters before = _machine.Processor.Registers;
        bool wasBoundary = _machine.Processor.IsInstructionBoundary;
        ulong cycles = _machine.Processor.CycleCount;
        bool ownClock = HasOwnMachineClock;
        ulong start = ownClock ? CycleCount : 0;
        if (halfCycle)
        {
            _machine.StepTState();
        }
        else
        {
            _machine.StepCycle();
        }

        Stepped = _machine.Processor.CycleCount != cycles;
        _lastCycles = ownClock ? (int)(CycleCount - start) : 1;
        if (Stepped)
        {
            ProcessorCycle cycle = _machine.LastCycle;
            if (cycle.IsOpcodeFetch && !cycle.IsStalled)
            {
                _appleSoft.ObserveFetch((ushort)cycle.Address, (byte)cycle.Value);
            }

            _calls.Observe(cycle, before, _machine.Processor.Registers, wasBoundary, _machine.Processor.IsInstructionBoundary);
        }

        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
    }

    /// <inheritdoc/>
    public override void RunCycles(int cycles)
    {
        if (_startsSlow) { HoldEscape(); }
        for (int count = 0; count < cycles; count++) { _machine.StepCycle(); }
        _calls.Reset();
        _appleSoft.Forget();
        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
    }

    /// <inheritdoc/>
    public IDevice? RunMediaCycles(int cycles, MediaSpeedPolicy speed)
    {
        if (_startsSlow) { HoldEscape(); }
        IDevice? skipped = null;
        for (int count = 0; count < cycles; count++)
        {
            speed.TrySkip(out IDevice? device);
            skipped = device ?? skipped;
            _machine.StepCycle();
        }

        _calls.Reset();
        _appleSoft.Forget();
        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
        return skipped;
    }

    /// <summary>
    ///  Gets the SoftCard Z80's view of the machine while a SoftCard is installed, else null.
    /// </summary>
    internal SoftCardDebugProcessor? SoftCard
    {
        get
        {
            if (_machine.Bus.SoftCard is not { } card) { return null; }
            if (_softCard?.Card != card) { _softCard = new(this, card, "SoftCard Z80", "The SoftCard Z80's memory"); }
            return _softCard;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This CPU, then the SoftCard's Z80 and the 3.5 controller's 65C02 while their cards are installed.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors
    {
        get
        {
            SoftCardDebugProcessor? z80 = SoftCard;
            SuperDriveDebugProcessor? superDrive = SuperDrive;
            if (_processors is null || z80 != _listedSoftCard || superDrive != _listedSuperDrive)
            {
                List<IDebugProcessor> processors = [this];
                if (z80 is not null) { processors.Add(z80); }
                if (superDrive is not null) { processors.Add(superDrive); }
                _processors = [.. processors];
                _listedSoftCard = z80;
                _listedSuperDrive = superDrive;
            }

            return _processors;
        }
    }

    /// <summary>
    ///  Gets the view of the 3.5 controller's own processor while the card that runs Apple's firmware is installed, else
    ///  null.
    /// </summary>
    internal SuperDriveDebugProcessor? SuperDrive
    {
        get
        {
            if (_machine.Bus.SuperDrive is not { } card) { return null; }
            if (_superDrive?.Card != card) { _superDrive = new(this, card); }
            return _superDrive;
        }
    }

    private SuperDriveDebugProcessor? _superDrive;

    // The last list of processors, kept while the cards' are the same.
    private IDebugProcessor[]? _processors;
    private SoftCardDebugProcessor? _listedSoftCard;
    private SuperDriveDebugProcessor? _listedSuperDrive;

    /// <inheritdoc/>
    public override IDebugProcessor ActiveProcessor =>
        _machine.Bus.SoftCard is { OwnsBus: true } && SoftCard is { } z80 ? z80 : this;

    /// <inheritdoc/>
    public Z80Card? InstalledZ80Card => _machine.Bus.SoftCard;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(_model.Processor());

    /// <inheritdoc/>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    public override bool HasBeam => true;

    /// <inheritdoc/>
    public override int BeamLines => 262;

    /// <inheritdoc/>
    public override double FramesPerSecond => (double)ClockHertz / Apple2Video.CyclesPerFrame;

    /// <inheritdoc/>
    public override void SetBeamBreaks(IReadOnlyCollection<int> positions)
    {
        _beamBreaks = [.. positions.Distinct().Order()];
        _nextBeamCycle = NextBeamBreak(CycleCount);
    }

    /// <inheritdoc/>
    public override int? CycleBreak()
    {
        if (_nextBeamCycle is not { } due || CycleCount < due) { return null; }

        // One of an Apple IIc Plus's cycles can take two of the machine's, and so pass the place, and
        // another place just after it waits for the next. Further on, a restored state is what put the machine there.
        bool isPassed = CycleCount - due < 4;
        _nextBeamCycle = NextBeamBreak(isPassed ? due : CycleCount);
        return isPassed ? (int)(due % Apple2Video.CyclesPerFrame) : null;
    }

    // The cycle the beam next reaches one of the positions, after the one given.
    private ulong? NextBeamBreak(ulong cycle)
    {
        if (_beamBreaks.Length == 0) { return null; }
        int now = (int)(cycle % Apple2Video.CyclesPerFrame);
        int distance = int.MaxValue;
        foreach (int position in _beamBreaks)
        {
            distance = Math.Min(distance, position > now ? position - now : position - now + Apple2Video.CyclesPerFrame);
        }

        return cycle + (ulong)distance;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The byte goes to the RAM a read of the address maps now, so it is what the CPU and the memory view read
    ///   back.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The address reads ROM, I/O or nothing.</exception>
    public override void Poke(uint address, byte value)
    {
        if (!MemoryInspection.CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} reads {Label(_machine.Bus.ReadArea((ushort)address))} now, not RAM.");
        }

        MemoryInspection.Poke(address, value);
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => MemoryInspection.CanPoke(address);

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _machine.Bus.Video;

    /// <inheritdoc/>
    public override Enum WriteArea(uint address) => _machine.Bus.WriteArea((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Main and auxiliary RAM each hold $0000-$BFFF and the language card's $D000-$FFFF, which is bank two at
    ///   $D000-$DFFF; bank one has its own banks. The system ROM, with the internal firmware at $C100-$CFFF, and
    ///   the ROMs of the slots that have one are read-only.
    ///  </para>
    ///  <para>
    ///   With the SoftCard, <c>z80</c> is memory as its Z80 sees it, through the card's translation. With Apple's 3.5
    ///   controller, <c>disk35</c> is the memory of the card's own processor.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks
    {
        get
        {
            // The slots' ROMs come and go with their cards.
            if (_banks is null || _bankCards != _machine.Bus.CardChanges)
            {
                _banks = CreateBanks();
                _bankCards = _machine.Bus.CardChanges;
            }

            return _banks;
        }
    }

    private List<DebugMemoryBank>? _banks;
    private int _bankCards;
    private SoftCardDebugProcessor? _softCard;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack pointer points into page one.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    private List<DebugMemoryBank> CreateBanks()
    {
        List<DebugMemoryBank> banks =
        [
            Bank("main", "Main RAM", [(0x0000, 0xC000), (0xD000, 0x3000)], Apple2MemoryArea.MainRam, Apple2MemoryArea.MainLanguageCard)
                with { PartAt = address => RamPart(auxiliary: false, address) }
        ];

        if (_model.HasIIeFeatures())
        {
            banks.Add(Bank(
                "aux",
                "Auxiliary RAM",
                [(0x0000, 0xC000), (0xD000, 0x3000)],
                Apple2MemoryArea.AuxiliaryRam,
                Apple2MemoryArea.AuxiliaryLanguageCard) with { PartAt = address => RamPart(auxiliary: true, address) });
        }

        banks.Add(Bank("bank1", "Main language card bank 1", [(0xD000, 0x1000)], Apple2MemoryArea.MainLanguageCardBank1));
        if (_model.HasIIeFeatures())
        {
            banks.Add(Bank(
                "auxbank1",
                "Auxiliary language card bank 1",
                [(0xD000, 0x1000)],
                Apple2MemoryArea.AuxiliaryLanguageCardBank1));

            if (_machine.Bus.Roms.HasSecondBank)
            {
                banks.Add(RomBank("rom", "System ROM, main bank", second: false));
                banks.Add(RomBank("rom2", "System ROM, alternate bank", second: true));
            }
            else
            {
                banks.Add(Bank("rom", "System ROM", [(0xC100, 0x3F00)], Apple2MemoryArea.SystemRom));
            }

            if (_machine.Bus.Ports?.MemoryCard is { } card) { banks.Add(CardBank(card)); }
        }
        else
        {
            banks.Add(Bank("rom", "System ROM", [(0xD000, 0x3000)], Apple2MemoryArea.SystemRom));
        }

        // Each slot whose card has a ROM page: a Disk II's boot ROM, the mouse, ProFile, 3.5 controller, serial, printer
        // or SCSI card's firmware, the Videoterm's, or slot seven's Retrocore Block Controller.
        for (int slot = 1; slot <= 7; slot++)
        {
            Apple2MemoryArea area = Apple2MemoryArea.Slot1Rom + (slot - 1);
            ushort page = (ushort)(0xC000 | (slot << 8));
            if (!_machine.Bus.PeekArea(area, page, out _)) { continue; }
            string card = slot == _machine.Bus.MouseSlot
                ? "mouse card"
                : _machine.Bus.ProFileIn(slot) is not null
                    ? "ProFile card"
                    : _machine.Bus.SuperSerialIn(slot) is not null
                        ? "Super Serial Card"
                        : _machine.Bus.GrapplerIn(slot) is not null
                            ? "Grappler+"
                            : _machine.Bus.ScsiIn(slot) is not null
                                ? "SCSI card"
                                : slot == 3 && _machine.Bus.Videoterm is not null
                                    ? "Videoterm"
                                    : _machine.Bus.DiskIIIn(slot) is not null
                                        ? "Disk II boot"
                                        : slot == _machine.Bus.Disk35ControllerSlot
                                            ? "3.5 controller"
                                            : "Retrocore Block Controller";

            banks.Add(Bank($"slot{slot}", $"Slot {slot} ROM ({card})", [(page, 0x100)], area));
        }

        if (SoftCard is { } softCard) { banks.Add(softCard.Bank); }
        if (SuperDrive is { } superDrive) { banks.Add(superDrive.Bank); }
        return banks;
    }

    // The part of main or auxiliary RAM an address is in, by the soft switch that puts it in the CPU's view: on the
    // IIe and IIc, ALTZP the zero page, stack and language card, 80STORE with PAGE2 the display pages, and RAMRD and RAMWRT
    // the rest; on the II and II Plus, the language card's own switches.
    private string? RamPart(bool auxiliary, ushort address)
    {
        if (!_model.HasIIeFeatures())
        {
            return address switch
            {
                >= 0xE000 => "Language card RAM (the language card's switches)",
                >= 0xD000 => "Language card bank 2 (the language card's switches)",
                _ => null
            };
        }

        string alternate = auxiliary ? "Alternate " : "";
        return address switch
        {
            < 0x0200 => $"{alternate}{(auxiliary ? "zero page" : "Zero page")} and stack (ALTZP)",
            >= 0x0400 and < 0x0800 => "Text page 1 (80STORE with PAGE2, else RAMRD and RAMWRT)",
            >= 0x2000 and < 0x4000 => "Hi-res page 1 (80STORE with PAGE2 and HIRES, else RAMRD and RAMWRT)",
            < 0xC000 => "RAM from $0200 (RAMRD and RAMWRT)",
            >= 0xE000 => $"{alternate}{(auxiliary ? "language" : "Language")} card RAM (ALTZP and the language card's switches)",
            >= 0xD000 => $"{alternate}{(auxiliary ? "language" : "Language")} card bank 2 (ALTZP and the language card's switches)",
            _ => null
        };
    }

    // A bank of storage areas, each holding the range at the same index.
    private DebugMemoryBank Bank(string name, string label, (ushort Start, int Length)[] ranges, params Apple2MemoryArea[] areas) => new(
        name,
        label,
        [.. areas.Cast<Enum>()],
        ranges,
        address =>
        {
            foreach (Apple2MemoryArea area in areas)
            {
                if (_machine.Bus.PeekArea(area, address, out byte value)) { return value; }
            }

            return null;
        },
        areas is [Apple2MemoryArea.SystemRom or Apple2MemoryArea.CardRom or (>= Apple2MemoryArea.Slot1Rom and <= Apple2MemoryArea.Slot7Rom)]
            ? null
            : (address, value) => areas.Any(area => _machine.Bus.PokeArea(area, address, value)));

    private static string Label(Apple2MemoryArea area) => area switch
    {
        Apple2MemoryArea.Io => "I/O",
        Apple2MemoryArea.None => "nothing",
        Apple2MemoryArea.SystemRom => "the system ROM",
        Apple2MemoryArea.CardRam => "the RAM of the card that has $C800",
        Apple2MemoryArea.CardRom => "the ROM of the card that has $C800",
        _ => $"slot {area - Apple2MemoryArea.Slot1Rom + 1}'s ROM"
    };

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || address >= 0xC000 || bytes.Length > 0xC000 - address)
        {
            throw new ArgumentException("Program must fit in main RAM.");
        }

        for (int i = 0; i < bytes.Length; i++)
        {
            _machine.Bus.SetRam(auxiliary: false, (ushort)(address + i), bytes[i]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        if (_model.IsIIc())
        {
            AddModulesIIc(debug, directory);
            return;
        }

        AddFolderModules(debug);
        if (directory is not null || SdkModules.DefaultDirectory is not null) { _launchRomSources = null; }

        _appleSoft.SetSource(
            SdkModules.AddTo(
                debug,
                _model,
                directory,
                out Assembler.AssemblyResult? integer,
                out Assembler.AssemblyResult? monitor,
                out Assembler.AssemblyResult? firmware,
                Autostart,
                BasicSource,
                _launchRomSources,
                _machine.Bus.Roms.System.ToArray(),
                _machine.Bus.FirmwareCardRom)?.SymbolsWithHistoricalNames);

        _integerRom = IntegerBasicRom(integer?.SymbolsWithHistoricalNames);
        AddInputFirmware(monitor, firmware);
        AddLoadedModules(debug);
    }

    /// <inheritdoc cref="IProgramService.AddLoadedModules"/>
    /// <remarks>
    ///  <para>
    ///   The 3.5 controller's firmware, the Super Serial Card's, the Grappler+'s, the SCSI card's and the Videoterm's have
    ///   their source from when the card that runs it first goes in.
    ///  </para>
    /// </remarks>
    public override bool AddLoadedModules(DebugInfo debug)
    {
        bool added = false;
        if (!_hasSuperDriveModule && _superDriveFirmware is { } superDrive)
        {
            _hasSuperDriveModule = added = true;
            debug.Add(new SourceMapModule(superDrive, SuperDriveMemoryArea.Card));
        }

        if (!_hasSuperSerialModules && _superSerialFirmware is { } superSerial)
        {
            _hasSuperSerialModules = added = true;
            SdkModules.AddSuperSerial(debug, superSerial);
        }

        if (!_hasGrapplerModules && _grapplerFirmware is { } grappler)
        {
            _hasGrapplerModules = added = true;
            SdkModules.AddGrappler(debug, grappler);
        }

        if (!_hasScsiModules && _scsiFirmware is { } scsi)
        {
            _hasScsiModules = added = true;
            SdkModules.AddScsi(debug, scsi);
        }

        if (!_hasVideotermModules && _videotermRoms is { } videoterm)
        {
            _hasVideotermModules = added = true;
            SdkModules.AddVideoterm(debug, videoterm.Firmware);
        }

        return added;
    }

    // The same for the Super Serial Card's firmware.
    private Assembler.AssemblyResult? _superSerialFirmware;
    private bool _hasSuperSerialModules;

    // The same for the SDK's firmware for the Grappler+.
    private (Assembler.AssemblyResult Bank1, Assembler.AssemblyResult Bank2)? _grapplerFirmware;
    private bool _hasGrapplerModules;

    // The same for the SCSI card's firmware, bank by bank.
    private IReadOnlyList<Assembler.AssemblyResult>? _scsiFirmware;
    private bool _hasScsiModules;

    // The same for the Videoterm's firmware, with its character generator.
    private (Assembler.AssemblyResult Firmware, Assembler.AssemblyResult Characters)? _videotermRoms;
    private bool _hasVideotermModules;

    // The firmware of the 3.5 controller that runs Apple's, once one has been put in, and whether the session has its
    // source.
    private Assembler.AssemblyResult? _superDriveFirmware;
    private bool _hasSuperDriveModule;

    /// <summary>
    ///  Removes this launch's packaged assemblies for use by a compatible launch on the same connection.
    /// </summary>
    /// <returns>The verified builds, or null when the launch used other sources.</returns>
    internal Apple2LaunchRomSources? TakeLaunchRomSources()
    {
        Apple2LaunchRomSources? sources = _launchRomSources;
        _launchRomSources = null;
        return sources;
    }

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The BASIC in memory now: Integer BASIC when its syntax tables are at $EC00, from the II's ROM, a firmware
    ///   card or a language card DOS loaded; otherwise the model's AppleSoft, which a II has only on a firmware card.
    ///  </para>
    /// </remarks>
    public override BasicDialect? Basic => IntegerActive ? BasicDialect.Integer : _model switch
    {
        Apple2Model.IIeEnhanced or Apple2Model.IIc or Apple2Model.IIcPlus => BasicDialect.AppleSoft,
        Apple2Model.II when !_machine.Bus.FirmwareCardInstalled => null,
        _ => BasicDialect.AppleSoftOriginal
    };

    /// <inheritdoc/>
    public override BasicRom? BasicRom => IntegerActive ? _integerRom : _appleSoft.Rom;

    /// <inheritdoc/>
    public override bool InRom(uint address) =>
        _machine.Bus.ReadArea((ushort)address) == Apple2MemoryArea.SystemRom
            || (IntegerActive ? address is >= 0xE000 and < 0xF800 : AppleSoftInterpreter.InCharacterFetch(address));

    /// <inheritdoc/>
    public override int BasicTextPointer =>
        IntegerActive ? IntegerWord(IntegerBasicDialect.Px) - 1 : _appleSoft.TextPointer;

    /// <inheritdoc/>
    public override int BasicStack => _appleSoft.Stack;

    /// <inheritdoc/>
    public override int BasicLiveStack => 0x0100 + _machine.Processor.Registers.StackPointer + 1;

    /// <inheritdoc/>
    public override int BasicForSize => AppleSoftInterpreter.ForSize;

    /// <inheritdoc/>
    public override int BasicGosubSize => AppleSoftInterpreter.GosubSize;

    /// <inheritdoc/>
    public override (int Code, string Message, bool Handled) BasicError() =>
        IntegerActive ? IntegerError() : _appleSoft.Error(_machine.Processor.Registers.X);

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        if (IntegerActive)
        {
            SetIntegerStatement(line, textPointer);
            return;
        }

        ProcessorRegisters registers = _machine.Processor.Registers;
        ushort next = _appleSoft.SetStatement(line, textPointer, registers.ProgramCounter);

        // Setting the registers also forgets an interrupt the last instruction found, so only when they change.
        if (next == registers.ProgramCounter) { return; }
        registers.ProgramCounter = next;
        _machine.Processor.Registers = registers;
    }

    /// <inheritdoc/>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        if (IntegerActive)
        {
            EnterIntegerPrompt(rom);
            return;
        }

        _appleSoft.ClearForPrompt();
        ProcessorRegisters registers = _machine.Processor.Registers;
        registers.StackPointer = AppleSoftInterpreter.EmptyStack;
        registers.ProgramCounter = rom.Prompt;
        _machine.Processor.Registers = registers;
        _calls.Reset();
    }

    /// <inheritdoc cref="IInputService.Key"/>
    public override bool Key(int code) => ((IKeyboard)_machine).Type(code);

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => ((IKeyboard)_machine).MaximumCode;

    /// <inheritdoc cref="IInputService.TypingPace"/>
    /// <remarks>
    ///  <para>
    ///   About 30 ms a key and 300 ms after a line, at the II's 1.02 MHz: Apple Pascal's Editor takes keys into its
    ///   own type-ahead, which overflows if a pasted program comes faster.
    ///  </para>
    /// </remarks>
    public override (ulong Key, ulong Line)? TypingPace => _fastIo ? null : (30_000, 300_000);

    /// <inheritdoc cref="IInputService.SetFastIo"/>
    public override bool SetFastIo(bool enabled)
    {
        _fastIo = enabled;
        return true;
    }

    /// <inheritdoc/>
    public override void Reset()
    {
        _startsSlow = false;
        ((IMachineLifecycle)_machine).Reset(ResetKind.Warm);
        _resetPending = true;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The reset sequence is not at an instruction boundary, so the first boundary after it is the handler's first
    ///   instruction, where the reset vector points.
    ///  </para>
    /// </remarks>
    public override bool TakeResetStop()
    {
        if (!_resetPending || !IsInstructionBoundary || !((IMachineLifecycle)_machine).AtResetEntry) { return false; }
        _resetPending = false;
        return true;
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<Machines.Devices.IDevice> InstalledDevices => _machine.Devices;

    // The launch's 3.5 controller: disk35 names its slot, disk35Mode whether it answers calls itself or runs Apple's
    // firmware, and disk35Images the disks in its drives, in order.
    private void InstallDisk35(JsonObject args)
    {
        JsonArray? images = args["disk35Images"] as JsonArray;
        int? slot = args.Int("disk35");
        if (slot is null or 0)
        {
            if (images is { Count: > 0 })
            {
                throw new ArgumentException("disk35Images needs disk35, the controller's slot.");
            }

            return;
        }

        bool isHardware = args.String("disk35Mode") switch
        {
            null or "" or "simple" => false,
            "hardware" => true,
            _ => throw new ArgumentException("disk35Mode is simple or hardware.")
        };

        HardwareAction($"slot{slot}", isHardware ? "addSuperDrive" : "addDisk35", []);
        if (images is null) { return; }
        if (images.Count > 2)
        {
            throw new ArgumentException("disk35Images takes at most two disks, one for each drive.");
        }

        for (int drive = 0; drive < images.Count; drive++)
        {
            if (images[drive]?.GetValue<string>() is { Length: > 0 } image)
            {
                Apple2Loader.Insert(_machine.Bus.Disk35Drives[drive], Path.GetFullPath(image));
            }
        }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(Machines.Devices.IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (DiskPort525Drive drive, "insert"):
                InsertPortDisk(drive, Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required.")));
                break;
            case (DiskPort35Drive drive, "insert"):
                Apple2Loader.Insert(drive, Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required.")));
                break;
            case (DiskPort35Drive drive, "eject"):
                drive.Eject();
                break;
            case (DiskPort35Drive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (DiskPort525Drive drive, "eject"):
                drive.Eject();
                break;
            case (DiskPort525Drive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (Apple2Disk35Drive drive, "insert"):
                string image = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
                Apple2Loader.Insert(drive, image);
                break;
            case (Apple2Disk35Drive drive, "eject"):
                drive.Eject();
                break;
            case (Apple2Disk35Drive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (Apple2FloppyDrive drive, "insert"):
                string path = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
                Apple2Loader.Insert(drive, path);
                break;
            case (Apple2FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (Apple2FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (ProFileDrive drive, "insert"):
                ProFileMedia.Insert(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (ProFileDrive drive, "eject"):
                drive.Eject();
                break;
            case (ProFileDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (RetrocoreBlockController storage, "insert"):
                Apple2Loader.Insert(storage, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (RetrocoreBlockController storage, "eject"):
                storage.Eject();
                break;
            case (RetrocoreBlockController storage, "writeProtect"):
                storage.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (IHardDiskSlot place, _) when HardDiskMedia.Act(place, action, args):
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("apple2/disk", DiskState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Apple2,
        ["model"] = _model.DisplayName(),
        ["cycles"] = HasOwnMachineClock ? CycleCount : _machine.Processor.CycleCount
    };

    // A text row as the screen shows it. Each byte reads as the character the screen shows for it, so flashing text,
    // such as the II Plus's cursor ($60, a flashing space), reads as itself rather than as its code's ASCII. A code with
    // no character, such as the enhanced IIe's MouseText, keeps its seven-bit code.
    private string TextRow(int row, int columns)
    {
        char[] chars = new char[columns];
        for (int column = 0; column < columns; column++)
        {
            byte code = _machine.Bus.TextByte(row, column);
            char character = _machine.Bus.Video.Character(code);
            int value = code & 127;
            chars[column] = character != '\0' ? character : (char)(value < 32 ? value + 64 : value);
        }

        return new(chars);
    }

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        int columns = ShownVideoterm?.Columns ?? ((_machine.Bus.Switches & Apple2Switches.Column80) != 0 ? 80 : 40);
        string[] rows = ShownVideoterm is { } videoterm ? VideotermRows(videoterm) : new string[24];
        if (ShownVideoterm is null)
        {
            for (int row = 0; row < rows.Length; row++)
            {
                rows[row] = TextRow(row, columns);
            }
        }

        return new JsonObject
        {
            ["columns"] = columns,
            ["rows"] = rows.ToJsonArray(),
            ["scanline"] = _machine.Bus.Scanline,
            ["columnClock"] = _machine.Bus.ColumnClock,
            ["video"] = VideoState(),
            ["screen"] = Screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["disk"] = DiskState(),
        ["mockingboard"] = _machine.Bus.MockingboardInstalled,
        ["mouse"] = _machine.Bus.Ports is { } ports ? ports.Mouse.IsConnected : _machine.Bus.MouseSlot,
        ["koalaPad"] = _pad is not null,
        ["fastDisk"] = FastDisk
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => _soundMode;

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory")) { return null; }
        if (surface == "visibleText" && ShownVideoterm is { } videoterm)
        {
            string[] shown = VideotermRows(videoterm);
            return new(DebugMachines.Apple2, _model.DisplayName(), "text", videoterm.Columns, shown.Length, 0, shown, "videoterm");
        }

        Apple2Switches switches = _machine.Bus.Switches;
        int columns = (switches & Apple2Switches.Column80) != 0 ? 80 : 40;
        string mode = (switches & Apple2Switches.Text) != 0 ? "text"
            : (switches & Apple2Switches.Mixed) != 0 ? "mixed" : "graphics";

        int first = surface == "visibleText" && mode == "mixed" ? 20 : 0;
        int count = surface == "visibleText" && mode == "graphics" ? 0 : 24 - first;
        string decoding = (switches & Apple2Switches.AlternateCharacters) != 0
            ? "apple2AlternateGlyphs" : "apple2PrimaryGlyphs";

        return new(DebugMachines.Apple2, _model.DisplayName(), mode, columns, 24, first, TextRows(first, count, columns), decoding);
    }

    // The Videoterm while the monitor shows its picture, or null.
    private Apple2VideotermCard? ShownVideoterm => _machine.Bus.ShowsVideoterm ? _machine.Bus.Videoterm : null;

    // The Videoterm's characters are ASCII's, in inverse too, but for the graphics ones below the space, which have none.
    private static string[] VideotermRows(Apple2VideotermCard card)
    {
        string[] rows = new string[card.Rows];
        for (int row = 0; row < rows.Length; row++)
        {
            rows[row] = string.Create(card.Columns, (card, row), static (line, at) =>
            {
                for (int column = 0; column < line.Length; column++)
                {
                    int code = at.card.CodeAt(at.row, column) & 127;
                    line[column] = code is < 32 or 127 ? '\uFFFD' : (char)code;
                }
            });
        }

        return rows;
    }

    private string[] TextRows(int first, int count, int columns)
    {
        string[] rows = new string[count];
        Span<char> line = stackalloc char[columns];
        for (int row = 0; row < count; row++)
        {
            for (int column = 0; column < columns; column++)
            {
                byte code = _machine.Bus.TextByte(first + row, column);
                char character = _machine.Bus.Video.Character(code);
                line[column] = character != '\0' ? character : '\uFFFD';
            }

            rows[row] = new(line);
        }

        return rows;
    }

    /// <summary>
    ///  Gets the SDK's ROM sources the launch named, which a Disk II card added later builds its firmware from.
    /// </summary>
    internal string? SdkRoms { get; init; }

    /// <summary>
    ///  Gets the DOS the launch boots with the program on its disk, such as <c>3.3</c>, or null.
    /// </summary>
    internal string? Dos { get; init; }

    /// <summary>
    ///  Gets which DOS 3.3 the launch boots: 1983 or 1980.
    /// </summary>
    internal int DosYear { get; init; } = 1983;

    /// <summary>
    ///  Puts a program on a fresh DOS disk in drive 1, as a binary file with a HELLO that BRUNs it, for the IIe
    ///  to boot. The disk holds DOS as INIT writes it, built from the SDK's sources.
    /// </summary>
    /// <param name="address">Where the program loads, which is also where BRUN starts it.</param>
    /// <param name="program">The program.</param>
    /// <param name="name">The binary file's name.</param>
    /// <exception cref="InvalidDataException">The DOS sources have errors.</exception>
    internal void LoadOnDosDisk(int address, ReadOnlySpan<byte> program, string name)
    {
        bool thirteen = Dos == "3.2";
        string source = SdkModules.DosPath(thirteen ? "Dos32.asm" : "Dos33.asm", SdkRoms);
        if (!SdkFiles.Exists(source))
        {
            throw new InvalidDataException($"This copy of Retrocore has no source to build DOS {Dos} from.");
        }

        byte[] dos = SdkModules.AssembleDos(
            source,
            master: false,
            DosYear)
            .Sections[0]
            .Bytes
            .ToArray();

        BasicProgram hello = BasicProgram.Parse($"10 PRINT CHR$(4);\"BRUN {name}\"\n", Basic).Program
            ?? throw new InvalidDataException("The greeting program doesn't parse.");

        byte[] disk = DosDisk.Create(
            thirteen ? DosDisk.Dos32Tracks(dos) : DosDisk.Dos33Tracks(dos),
            [DosFile.AppleSoft("HELLO", hello.ToImage(address: 0x0801)), DosFile.Binary(name, address, program)],
            thirteen ? 13 : 16);

        WozDisk media = thirteen
            ? SectorDiskConverter.ConvertThirteenSector(disk)
            : SectorDiskConverter.Convert(disk, proDosOrder: false);

        InsertBootDisk(media, $"DOS {Dos} disk with {name}", thirteen ? "D13" : "DSK");
    }

    /// <summary>
    ///  Gets the 5.25-inch drive that the firmware boots: slot 6's drive 1, the IIc's built-in drive, or the IIc Plus's
    ///  first, which it comes to when its 3.5-inch ones are empty.
    /// </summary>
    internal IDevice BootDrive => _model.IsIIc() ? PortDrives[0] : _machine.Drives[0];

    /// <summary>
    ///  Inserts a disk in <see cref="BootDrive"/>.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">Where it came from.</param>
    /// <param name="format">Its format, such as <c>DSK</c>.</param>
    internal void InsertBootDisk(WozDisk disk, string label, string format) => ((IMediumSlot)BootDrive).Mount(disk, label, format);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        if (_machine.Bus.Ports is { } ports) { return PortHardware(ports); }
        if (!_model.IsIIe()) { return BoardHardware(); }
        bool enhanced = _model == Apple2Model.IIeEnhanced;
        return
        [
            new(
                "model",
                "Apple IIe",
                enhanced ? "Enhanced, 65C02" : "Original, 6502",
                "The launch's model: enhanced (the default) or original, with its own ROMs and processor."),
            new(
                "memory",
                "Main memory",
                "64 KB, with the language card's bank-switched 16 KB",
                "Built in: 48 KB at $0000-$BFFF and the language card's 16 KB at $D000-$FFFF, its first 4 KB in two banks."),
            new(
                "builtIn",
                "Built in",
                "Speaker, keyboard, game-port buttons",
                "The IIe's own speaker and keyboard, and the Open Apple, Closed Apple and third buttons."),
            GamePortRow(),
            new(
                "auxiliary",
                "Auxiliary slot",
                "Extended 80-column card, 64 KB",
                "Adds 80-column text, double hi-res and 64 KB of auxiliary memory, banked by the 80STORE, RAMRD, RAMWRT and "
                    + "ALTZP switches. Every launch has it."),
            Slot(1),
            Slot(2),
            HardwareRow.Empty(3, "The IIe's own 80-column firmware answers in slot 3's space, with the auxiliary card in."),
            Slot(4),
            Slot(5),
            Slot(6),
            Slot(7)
        ];
    }

    // The II and II Plus: the board, slot 0, and slots 1 to 7, slot 3 free like the others.
    private List<HardwareRow> BoardHardware() =>
    [
        _model == Apple2Model.II
            ? new(
                "model",
                "Apple II",
                (Autostart ? "6502, Autostart Monitor" : "6502, original Monitor") + (_machine.Bus.Video.Revision0 ? ", revision 0" : ""),
                "The launch's model: ii, with Integer BASIC and the Monitor its monitor option picks (original, which "
                    + "resets into the Monitor, or autostart) and an NMOS 6502. boardRevision 0 gives early boards' "
                    + "four hi-res colors.")
            : new(
                "model",
                "Apple II Plus",
                "6502",
                "The launch's model: iiplus, with Applesoft and the Autostart Monitor in ROM and an NMOS 6502."),
        new(
            "memory",
            "Main memory",
            $"{_machine.Bus.RamKilobytes} KB",
            $"On the board: {_machine.Bus.RamKilobytes} KB from $0000, as the launch's ramKilobytes says (16, 32 or 48). "
                + "A language card in slot 0 adds 16 KB at $D000-$FFFF."),
        new(
            "builtIn",
            "Built in",
            "Speaker, keyboard, game-port buttons",
            $"The {_model.DisplayName()}'s speaker, its keyboard, which has no lowercase, and the game port's three "
                + "buttons."),
        GamePortRow(),
        .. (_model == Apple2Model.II ? (HardwareRow[])[D0Socket()] : []),
        Slot0(),
        Slot(1),
        Slot(2),
        Slot(3),
        Slot(4),
        Slot(5),
        Slot(6),
        Slot(7)
    ];

    // The II's D0 socket, $D000-$D7FF: Programmer's Aid #1 when the launch puts it in.
    private HardwareRow D0Socket() =>
        new(
            "d0Socket",
            "D0 socket",
            ProgrammersAid ? "Programmer's Aid #1" : "empty",
            "The II's ROM socket at $D000-$D7FF, empty as Apple shipped it. The launch option programmersAid: true puts in "
                + "Programmer's Aid #1: hi-res graphics, renumber, append, relocate, tape verify, a RAM test and music.");

    // Slot 0 of a II or II Plus: the language card, the firmware card, or nothing.
    private HardwareRow Slot0()
    {
        if (_machine.Bus.LanguageCardInstalled)
        {
            return new(
                "slot0",
                "Slot 0",
                "Language card, 16 KB",
                "16 KB of RAM at $D000-$FFFF in place of the ROM, its first 4 KB in two banks, switched at "
                    + "$C080-$C08F. The launch's slot0 languageCard installs it; Remove Card takes it out.",
                [],
                ["removeCard"]);
        }

        if (_machine.Bus.FirmwareCardInstalled)
        {
            string basic = _model == Apple2Model.II ? "Applesoft" : "Integer BASIC";
            string state = _machine.Bus.FirmwareCardActive ? "on" : "off";
            return new(
                "slot0",
                "Slot 0",
                $"{basic} firmware card ({state})",
                $"{basic} and its Monitor in 12 KB of ROM that answers at $D000-$FFFF in place of the board's: $C080 "
                    + "selects the card, $C081 the board, as DOS 3.3's FP and INT do. The launch's slot0 firmwareCard "
                    + "installs it; Remove Card takes it out.",
                [],
                ["removeCard"]);
        }

        return HardwareRow.Empty(
            0,
            "Add Card puts a language card or a firmware card with the other BASIC here; so does the launch's slot0.",
            free: true);
    }

    // A slot that can hold a card: its Disk II card and drives, slot 4's Mockingboard, slot 7's Retrocore Block
    // Controller, or empty.
    private HardwareRow Slot(int slot)
    {
        string addCard = slot == 4
            ? "Add Card puts the Mockingboard, a Disk II controller, the mouse card, a ProFile card, the 3.5 controller, a "
                + "Super Serial Card, a Grappler+, a SCSI card or the Z80 SoftCard here."
            : "Add Card puts a Disk II controller, the mouse card, a ProFile card, the 3.5 controller, a Super Serial Card, "
                + "a Grappler+, a SCSI card or the Z80 SoftCard here.";

        if (_machine.Bus.SoftCard is { } softCard && softCard.Slot == slot)
        {
            return new(
                $"slot{slot}",
                $"Slot {slot}",
                "Z80 SoftCard",
                "Microsoft's Z80 card, for CP/M. A write to its slot's page hands the bus to the Z80, which shows as its own "
                    + "thread. The launch installs it with softCard; Remove Card takes it out.",
                [],
                ["removeCard"],
                [
                    new(
                        "translation",
                        "Address translation",
                        softCard.Translates,
                        "DIP switch S1-1 off, as shipped: Z80 $0000-$AFFF is the Apple's $1000-$BFFF, $E000 the I/O page and "
                            + "$F000 page zero, as CP/M expects. Off, the Z80 sees the Apple's addresses unchanged."),
                    new(
                        "refresh",
                        "6502 refresh read",
                        softCard.RefreshesHost,
                        "In each Z80 opcode fetch's refresh, the waiting 6502 reads once at its next opcode's address, as the "
                            + "card lets it to keep its registers. Off, it makes no reads, as in MAME and AppleWin.")
                ]);
        }

        if (slot != 0 && slot == _machine.Bus.Disk35ControllerSlot)
        {
            bool isHardware = _machine.Bus.SuperDrive is not null;
            string launch = isHardware ? "disk35, a slot, and disk35Mode hardware" : "disk35 and a slot";
            string how = isHardware
                ? "Apple's Apple II 3.5 Disk Controller Card, with Apple's firmware on its own 65C02 and two SuperDrives"
                : "A SmartPort with two SuperDrives, answering as Apple's Apple II 3.5 Disk Controller Card does";

            return new(
                $"slot{slot}",
                $"Slot {slot}",
                isHardware ? "3.5 disk controller (Apple's firmware)" : "3.5 disk controller",
                $"{how}: 400K and 800K Apple disks and 720K and 1440K MFM disks, as .po, .2mg, .hdv, .img or .dsk images. "
                    + $"The launch installs it with {launch}, and disk35Images; Remove Card takes it out and ejects its disks.",
                [.. _machine.Bus.Disk35Drives.Select(drive => drive.Id)],
                ["removeCard"]);
        }

        if (_machine.Bus.ProFileIn(slot) is { } proFile)
        {
            return new(
                $"slot{slot}",
                $"Slot {slot}",
                "ProFile interface card",
                "Apple's ProFile hard disk as a ProDOS block device, through Retrocore's firmware for the card. Insert a "
                    + ".po, .hdv or .chd image of up to 65535 blocks; the startup scan boots it from the highest slot. The "
                    + "launch's proFiles installs it; Remove Card takes it out.",
                [proFile.Drive.Id],
                ["removeCard"]);
        }

        if (_machine.Bus.SuperSerialIn(slot) is { } serial) { return SuperSerialCards.Row(serial); }
        if (_machine.Bus.GrapplerIn(slot) is { } grappler) { return GrapplerCards.Row(grappler); }
        if (_machine.Bus.ScsiIn(slot) is { } scsi) { return ScsiCards.Row(scsi); }
        if (slot == 3 && _machine.Bus.Videoterm is not null) { return VideotermCards.Row(); }
        if (slot == _machine.Bus.MouseSlot)
        {
            return new(
                $"slot{slot}",
                $"Slot {slot}",
                "Mouse card",
                "A mouse with the AppleMouse II's firmware calls, interrupts and BASIC IN#/PR# interface. Click the "
                    + "display to move it with your mouse; Escape lets go. The launch installs it with mouse and a slot; "
                    + "Remove Card takes it out.",
                [],
                ["removeCard"]);
        }

        if (slot == 4 && _machine.Bus.MockingboardInstalled)
        {
            return new(
                "slot4",
                "Slot 4",
                "Mockingboard",
                "Two 6522 VIAs and two AY-3-8910 sound chips. The launch installs it with mockingboard true, or with "
                    + "sound mockingboard, which also plays it; Remove Card takes it out.",
                [],
                ["removeCard"]);
        }

        if (_machine.Bus.DiskIIIn(slot) is not null)
        {
            string sectors = _diskSectors.TryGetValue(slot, out int count) ? $", {count}-sector" : "";
            string launch = "";
            if (slot == 6)
            {
                launch = " The launch installs it with diskController diskII, the default for a .dsk, .do, .nib, .woz "
                    + "or flux diskImage.";
            }

            return new(
                $"slot{slot}",
                $"Slot {slot}",
                $"Disk II controller{sectors}",
                $"Two 5.25-inch drives on this card. Remove Card takes it out and ejects its disks.{launch}",
                [.. _machine.DrivesIn(slot).Select(drive => drive.Id)],
                ["removeCard"]);
        }

        if (slot == 7 && _machine.BlockController is { } storage)
        {
            return new(
                "slot7",
                "Slot 7",
                "Retrocore Block Controller",
                "Retrocore's own ProDOS block device, for a .po, .hdv, .2mg or .chd diskImage not given to the Disk II, or "
                    + "empty with diskController blockController and no image or dos. Its disk can be inserted and "
                    + "ejected while the machine runs.",
                [storage.Id]);
        }

        string hint = slot switch
        {
            4 => " A launch installs the Mockingboard with mockingboard true.",
            6 => " A launch installs one with dos, diskController diskII, or, with no diskController, diskBootRom or a "
                + "floppy diskImage.",
            7 => " A launch with no dos installs the Retrocore Block Controller here with diskController "
                + "blockController, or, with no diskController or diskBootRom, a .po, .hdv, .2mg or .chd diskImage.",
            3 => " Videx's Videoterm, an 80-column card, goes here too; a launch installs it with videoterm true.",
            _ => ""
        };

        return HardwareRow.Empty(slot, addCard + hint, free: _machine.Bus.IsSlotFree(slot));
    }

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args)
    {
        if (_machine.Bus.Ports is { } ports)
        {
            if (action != "setSetting")
            {
                throw new ArgumentException($"The {_model.DisplayName()} has no slots, so {action} has nowhere to go.");
            }

            SetPortSetting(ports, id, args);
            return;
        }

        int slot = id is ['s', 'l', 'o', 't', >= '0' and <= '7' and var digit] ? digit - '0' : -1;
        switch (action)
        {
            case "addLanguageCard" when slot == 0 && _machine.Bus.IsSlot0Free:
                _machine.Bus.InstallLanguageCard();
                break;
            case "addFirmwareCard" when slot == 0 && _machine.Bus.IsSlot0Free:
                // The other model's BASIC and Monitor: from its dumps when there are some, else the SDK's sources.
                Apple2Model other = _model == Apple2Model.II ? Apple2Model.IIPlus : Apple2Model.II;
                byte[] card = FirmwareRoms is { } roms
                    ? Apple2Roms.LoadFirmwareCard(other, roms)
                    : SdkModules.BuildBoardSystem(
                        other,
                        autostart: false,
                        directory: SdkRoms,
                        basicSource: BasicSource);

                // The AppleSoft card's switch is up on a II, so its Autostart Monitor boots; the Integer card's is down
                // on a II Plus, as its original Monitor would not boot.
                _machine.Bus.InstallFirmwareCard(card, active: _model == Apple2Model.II);
                break;
            case "removeCard" when slot == 0 && !_model.IsIIe() && _machine.Bus.LanguageCardInstalled:
                _machine.Bus.RemoveLanguageCard();
                break;
            case "removeCard" when slot == 0 && _machine.Bus.FirmwareCardInstalled:
                _machine.Bus.RemoveFirmwareCard();
                break;
            case "addDiskII" when slot > 0 && _machine.Bus.IsSlotFree(slot):
                int sectors = args.Int("sectors") ?? 16;
                if (sectors is not (13 or 16)) { throw new ArgumentException("sectors must be 16 or 13."); }
                DiskIIFirmware diskFirmware;
                if (_romSelector is { } selector)
                {
                    // A machine that is off, in the Desktop, has the card with an empty socket, and says so when it is started.
                    RomSelection chosen = SelectDiskII(selector, slot, sectors);
                    if (!_mayMissRoms) { LaunchRoms.Require(chosen); }
                    diskFirmware = DiskFirmwareIn(chosen);
                    _diskRoms[slot] = chosen;
                }
                else
                {
                    diskFirmware = SdkModules.BuildDiskII(sectors, SdkRoms);
                }

                _machine.Bus.InstallDiskII(slot, diskFirmware);
                _diskSectors[slot] = sectors;
                break;
            case "addMouse" when _machine.Bus.MouseSlot != 0:
                throw new ArgumentException($"The mouse card is already in slot {_machine.Bus.MouseSlot}.");
            case "addMouse" when slot > 0 && _machine.Bus.MouseSlot == 0 && _machine.Bus.IsSlotFree(slot):
                _machine.Bus.InstallMouse(slot);
                break;
            case "removeCard" when slot > 0 && slot == _machine.Bus.MouseSlot:
                _machine.Bus.RemoveMouse();
                break;
            case "addDisk35" or "addSuperDrive" when _machine.Bus.Disk35ControllerSlot != 0:
                throw new ArgumentException($"The 3.5 controller is already in slot {_machine.Bus.Disk35ControllerSlot}.");
            case "addDisk35" when slot > 0 && _machine.Bus.IsSlotFree(slot):
                _machine.Bus.InstallDisk35(slot);
                break;
            case "addSuperDrive" when slot > 0 && _machine.Bus.IsSlotFree(slot):
                _superDriveFirmware ??= SdkModules.AssembleSuperDrive(SdkRoms);
                _machine.Bus.InstallSuperDrive(slot, _superDriveFirmware.Sections[0].Bytes.Span);
                break;
            case "removeCard" when slot > 0 && slot == _machine.Bus.SuperDrive?.Slot:
                _machine.Bus.RemoveSuperDrive();
                break;
            case "removeCard" when slot > 0 && slot == _machine.Bus.Disk35Slot:
                _machine.Bus.RemoveDisk35();
                break;
            case "addProFile" when slot > 0 && _machine.Bus.IsSlotFree(slot):
                _machine.Bus.InstallProFile(slot);
                break;
            case "removeCard" when slot > 0 && _machine.Bus.ProFileIn(slot) is not null:
                _machine.Bus.RemoveProFile(slot);
                break;
            case SuperSerialCards.Add or SuperSerialCards.AddWithImageWriter or SuperSerialCards.AddWithImageWriter2
                when slot > 0 && _machine.Bus.IsSlotFree(slot):
                SuperSerialSwitches switches = SuperSerialCards.Switches(slot, action, args);
                _superSerialFirmware ??= SdkModules.AssembleSuperSerial(SdkRoms);
                _machine.Bus.InstallSuperSerial(
                    slot,
                    _superSerialFirmware.Sections[0].Bytes.Span,
                    switches,
                    SuperSerialCards.ImageWriterOn(action));

                break;
            case "removeCard" when slot > 0 && _machine.Bus.SuperSerialIn(slot) is not null:
                _machine.Bus.RemoveSuperSerial(slot);
                break;
            case "setSetting" when slot > 0 && _machine.Bus.SuperSerialIn(slot) is { } serial:
                SuperSerialCards.Set(serial, args);
                break;
            case LaunchPrinter.Set when slot > 0 && _machine.Bus.SuperSerialIn(slot) is { } serial:
                _superSerialFirmware ??= SdkModules.AssembleSuperSerial(SdkRoms);
                SuperSerialCards.SetPrinter(serial, args, (kept, imageWriter) =>
                {
                    _machine.Bus.RemoveSuperSerial(slot);
                    _machine.Bus.InstallSuperSerial(slot, _superSerialFirmware.Sections[0].Bytes.Span, kept, imageWriter);
                });

                break;
            case GrapplerCards.Add when slot > 0 && _machine.Bus.IsSlotFree(slot):
                GrapplerPrinter printer = GrapplerCards.Printer(args);
                Action<ParallelPort>? connect = GrapplerCards.Connector(args);
                if (GrapplerCards.Dump(args) is not { } rom)
                {
                    _grapplerFirmware ??= SdkModules.AssembleGrappler(SdkRoms);
                    rom = SdkModules.GrapplerRom(_grapplerFirmware.Value);
                }

                _machine.Bus.InstallGrappler(slot, rom, printer, connect).SevenBits = args.Bool("sevenBits") ?? false;
                break;
            case "removeCard" when slot > 0 && _machine.Bus.GrapplerIn(slot) is not null:
                _machine.Bus.RemoveGrappler(slot);
                break;
            case "setSetting" when slot > 0 && _machine.Bus.GrapplerIn(slot) is { } grappler:
                GrapplerCards.Set(grappler, args);
                break;
            case LaunchPrinter.Set when slot > 0 && _machine.Bus.GrapplerIn(slot) is { } grappler:
                GrapplerCards.SetPrinter(grappler, args, (kept, kind, connected) =>
                {
                    _machine.Bus.RemoveGrappler(slot);
                    return _machine.Bus.InstallGrappler(slot, kept, kind, connected);
                });

                break;
            case ScsiCards.Add when slot > 0 && _machine.Bus.IsSlotFree(slot):
                if (ScsiCards.Dump(args) is not { } scsiRom)
                {
                    _scsiFirmware ??= SdkModules.AssembleScsi(SdkRoms);
                    scsiRom = SdkModules.ScsiRom(_scsiFirmware);
                }

                _machine.Bus.InstallScsi(slot, scsiRom, ScsiCards.Places(args));
                break;
            case "removeCard" when slot > 0 && _machine.Bus.ScsiIn(slot) is not null:
                _machine.Bus.RemoveScsi(slot);
                break;
            case VideotermCards.Add when slot == 3 && _machine.Bus.IsSlotFree(3):
                _videotermRoms ??= SdkModules.AssembleVideoterm(SdkRoms);
                _machine.Bus.InstallVideoterm(
                    _videotermRoms.Value.Firmware.Sections[0].Bytes.Span,
                    _videotermRoms.Value.Characters.Sections[0].Bytes.Span);

                break;
            case "removeCard" when slot == 3 && _machine.Bus.Videoterm is not null:
                _machine.Bus.RemoveVideoterm();
                break;
            case "addMockingboard" when slot == 4 && _machine.Bus.IsSlotFree(4):
                _machine.Bus.InstallMockingboard();
                break;
            case "removeCard" when slot == 4 && _machine.Bus.MockingboardInstalled:
                _machine.Bus.RemoveMockingboard();

                // Without the card there is only the speaker to hear.
                if (_soundMode == "mockingboard") { SetSound("speaker"); }
                break;
            case "addSoftCard" when slot > 0 && _machine.Bus.IsSlotFree(slot) && _machine.Bus.SoftCard is null:
                _machine.Bus.InstallSoftCard(slot);
                break;
            case "removeCard" when slot > 0 && _machine.Bus.SoftCard?.Slot == slot:
                _machine.Bus.RemoveSoftCard();
                break;
            case "setSetting" when slot > 0 && _machine.Bus.SoftCard is { } softCard && softCard.Slot == slot:
                bool on = args.Bool("value") ?? throw new ArgumentException("value is required.");
                switch (args.String("setting"))
                {
                    case "translation":
                        softCard.Translates = on;
                        break;
                    case "refresh":
                        softCard.RefreshesHost = on;
                        break;
                    default:
                        throw new ArgumentException($"The SoftCard has no setting '{args.String("setting")}'.");
                }

                break;
            case "removeCard" when slot > 0 && _machine.Bus.DiskIIIn(slot) is not null:
                _machine.Bus.RemoveDiskII(slot);
                _diskSectors.Remove(slot);
                _diskRoms.Remove(slot);
                break;
            default:
                throw new ArgumentException($"The {id} hardware does not support {action}.");
        }
    }

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public override JsonObject? Cards()
    {
        if (_model.IsIIc()) { return null; }
        JsonObject cards = [];
        ReadOnlySpan<int> slots = _model.IsIIe() ? [1, 2, 4, 5, 6, 7] : [0, 1, 2, 3, 4, 5, 6, 7];
        foreach (int slot in slots) { cards[$"{slot}"] = CardIn(slot); }
        return cards;
    }

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public override IEnumerable<string> RestoreCards(JsonObject cards)
    {
        List<string> problems = [];

        // The 3.5 controller moves to its saved slot with its disks before any slot is emptied, which would otherwise
        // take it out, and its disks with it, before its new slot comes up.
        MoveDisk35To(cards, problems);
        foreach ((string key, JsonNode? node) in cards)
        {
            string? card = node?.GetValueKind() == System.Text.Json.JsonValueKind.String ? node.GetValue<string>() : null;
            bool usable = int.TryParse(key, out int slot) && (_model.IsIIe() ? slot is >= 1 and <= 7 and not 3 : slot is >= 0 and <= 7);
            if (!usable || card is null)
            {
                problems.Add($"Slot {key} cannot take the saved card '{node}'.");
                continue;
            }

            string current = CardIn(slot);

            // The Retrocore Block Controller, and a Disk II with the launch's own ROM dumps, are the launch's to give.
            bool launchOwned = current is "blockController" or "diskII" || card is "blockController" or "diskII";

            // The launch says which kind of 3.5 controller there is.
            bool isSame = card == current || (IsDisk35(card) && IsDisk35(current));
            if (isSame || launchOwned) { continue; }
            string id = $"slot{slot}";
            try
            {
                if (current != "empty") { HardwareAction(id, "removeCard", []); }
                switch (card)
                {
                    case "mockingboard":
                        HardwareAction(id, "addMockingboard", []);
                        break;
                    case "softCard":
                        // The machine has one SoftCard: the saved slot wins over the launch's, as for the mouse card.
                        if (_machine.Bus.SoftCard is { } softCard && softCard.Slot != slot)
                        {
                            HardwareAction($"slot{softCard.Slot}", "removeCard", []);
                        }

                        HardwareAction(id, "addSoftCard", []);
                        break;
                    case "mouse":
                        // The machine has one mouse card: the saved slot wins over the launch's, whatever the order
                        // the slots come in.
                        if (_machine.Bus.MouseSlot is not 0 and var other && other != slot && _machine.Bus.IsSlotFree(slot))
                        {
                            HardwareAction($"slot{other}", "removeCard", []);
                        }

                        HardwareAction(id, "addMouse", []);
                        break;
                    case SimpleDisk35:
                        HardwareAction(id, "addDisk35", []);
                        break;
                    case HardwareDisk35:
                        HardwareAction(id, "addSuperDrive", []);
                        break;
                    case "proFile":
                        HardwareAction(id, "addProFile", []);
                        break;
                    case SuperSerialCards.Saved:
                        HardwareAction(id, SuperSerialCards.Add, []);
                        break;
                    case SuperSerialCards.SavedWithImageWriter:
                        HardwareAction(id, SuperSerialCards.AddWithImageWriter, []);
                        break;
                    case SuperSerialCards.SavedWithImageWriter2:
                        HardwareAction(id, SuperSerialCards.AddWithImageWriter2, []);
                        break;
                    case not null when GrapplerCards.Restored(card) is { } grappler:
                        HardwareAction(id, GrapplerCards.Add, grappler);
                        break;
                    case VideotermCards.Saved:
                        HardwareAction(id, VideotermCards.Add, []);
                        break;
                    case ScsiCards.Saved:
                        HardwareAction(id, ScsiCards.Add, []);
                        break;
                    case "languageCard":
                        HardwareAction(id, "addLanguageCard", []);
                        break;
                    case "firmwareCard":
                        HardwareAction(id, "addFirmwareCard", []);
                        break;
                    case "diskII16" or "diskII13":
                        if (RestoreDiskII(id, slot, card == "diskII13" ? 13 : 16) is { } missing)
                        {
                            problems.Add(missing);
                        }

                        break;
                    case "empty":
                        break;
                    default:
                        problems.Add($"Slot {slot} cannot take the saved card '{card}'.");
                        break;
                }
            }
            catch (ArgumentException error)
            {
                problems.Add(error.Message);
            }
        }

        return problems;
    }

    // The 3.5 controller's two kinds, as Cards saves them: the one that answers calls itself, and Apple's firmware.
    private const string SimpleDisk35 = "disk35";
    private const string HardwareDisk35 = "superDrive";

    private string Disk35Card => _machine.Bus.SuperDrive is null ? SimpleDisk35 : HardwareDisk35;

    private static bool IsDisk35(string? card) => card is SimpleDisk35 or HardwareDisk35;

    // Whether a saved slot holds the 3.5 controller, of either kind.
    private static bool IsDisk35(KeyValuePair<string, JsonNode?> entry) =>
        entry.Value?.GetValueKind() == System.Text.Json.JsonValueKind.String && IsDisk35(entry.Value.GetValue<string>());

    // Moves the 3.5 controller, one per machine, to the slot the saved cards give it, taking out what is there unless
    // the launch gave it.
    private void MoveDisk35To(JsonObject cards, List<string> problems)
    {
        int from = _machine.Bus.Disk35ControllerSlot;
        string? saved = cards.FirstOrDefault(IsDisk35).Key;
        if (from == 0 || saved is null || !int.TryParse(saved, out int to) || to == from) { return; }

        string current = CardIn(to);
        if (current is "blockController" or "diskII" || to is < 1 or > 7) { return; }
        try
        {
            if (current != "empty") { HardwareAction($"slot{to}", "removeCard", []); }
            if (!_machine.Bus.IsSlotFree(to)) { return; }
            if (_machine.Bus.SuperDrive is null)
            {
                _machine.Bus.MoveDisk35(to);
            }
            else
            {
                _machine.Bus.MoveSuperDrive(to);
            }
        }
        catch (ArgumentException error)
        {
            problems.Add(error.Message);
        }
    }

    // A slot's card, as Cards saves it: languageCard or firmwareCard (slot 0 of the II and II Plus), mockingboard,
    // softCard, mouse, disk35 or superDrive, proFile, superSerial, superSerialImageWriter or superSerialImageWriter2,
    // grappler or, with a printer on it, such as grapplerMx80, scsi, videoterm, diskII16 or diskII13 for a Disk II built from the SDK's
    // ROMs, diskII for one with the launch's ROM dumps, blockController, or empty.
    private string CardIn(int slot)
    {
        if (slot == 0)
        {
            return _machine.Bus.LanguageCardInstalled
                ? "languageCard"
                : _machine.Bus.FirmwareCardInstalled ? "firmwareCard" : "empty";
        }

        if (slot == 4 && _machine.Bus.MockingboardInstalled) { return "mockingboard"; }
        if (_machine.Bus.SoftCard?.Slot == slot) { return "softCard"; }
        if (slot == _machine.Bus.MouseSlot) { return "mouse"; }
        if (slot == _machine.Bus.Disk35ControllerSlot) { return Disk35Card; }
        if (_machine.Bus.ProFileIn(slot) is not null) { return "proFile"; }
        if (_machine.Bus.SuperSerialIn(slot) is { } serial) { return SuperSerialCards.SavedName(serial); }
        if (_machine.Bus.GrapplerIn(slot) is { } grappler) { return GrapplerCards.SavedName(grappler); }
        if (_machine.Bus.ScsiIn(slot) is not null) { return ScsiCards.Saved; }
        if (slot == 3 && _machine.Bus.Videoterm is not null) { return VideotermCards.Saved; }
        if (_machine.Bus.DiskIIIn(slot) is not null)
        {
            return _diskSectors.TryGetValue(slot, out int sectors) ? $"diskII{sectors}" : "diskII";
        }

        return slot == 7 && _machine.BlockController is not null ? "blockController" : "empty";
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        if (ShownVideoterm is not { } videoterm)
        {
            _machine.Bus.Video.RenderScannedBitmap(_pixels);
            return _pixels;
        }

        int size = videoterm.Width * videoterm.Height * 4;
        if (_videotermPixels.Length != size) { _videotermPixels = new byte[size]; }
        RenderVideoterm(videoterm, _videotermPixels, scanned: true);
        return _videotermPixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => ShownVideoterm is { } videoterm
        ? (videoterm.Width, videoterm.Height)
        : (Apple2Video.Width, Apple2Video.Height);

    private byte[] _videotermPixels = [];

    // The card's picture has no color, so every color monitor shows it alike.
    private void RenderVideoterm(Apple2VideotermCard card, Span<byte> pixels, bool scanned)
    {
        card.Render(pixels, scanned);
        DebugScreens.Show(pixels, Screen);
    }

    private byte[] RenderFrame(bool scanned)
    {
        if (ShownVideoterm is not { } videoterm)
        {
            return scanned ? _machine.Bus.Video.RenderScannedBitmap() : _machine.Bus.Video.RenderBitmap();
        }

        byte[] pixels = new byte[videoterm.Width * videoterm.Height * 4];
        RenderVideoterm(videoterm, pixels, scanned);
        return pixels;
    }

    // apple2/text: the whole frame, with the text screen's own 1-bit-per-dot bitmap besides the video. Its text is the
    // Apple's too, also while the monitor shows a Videoterm.
    private JsonObject TextFrame()
    {
        JsonObject frame = DisplayFrame(running: false);
        int columns = (_machine.Bus.Switches & Apple2Switches.Column80) != 0 ? 80 : 40;
        if (ShownVideoterm is not null)
        {
            frame["columns"] = columns;
            frame["rows"] = new JsonArray([.. TextRows(0, 24, columns).Select(row => (JsonNode)row)]);
        }

        frame["width"] = columns * 7;
        frame["height"] = 192;
        frame["pixels"] = Convert.ToBase64String(_machine.Bus.RenderTextBitmap());
        return frame;
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject VideoState() => new JsonObject
    {
        ["width"] = VideoSize.Width,
        ["height"] = VideoSize.Height,
        ["pixelFormat"] = "rgba",
        ["beam"] = Beam(),
        ["cycles"] = _machine.Bus.CycleCount
    };

    private JsonObject VideoFrame(bool scanned) => new JsonObject
    {
        ["width"] = VideoSize.Width,
        ["height"] = VideoSize.Height,
        ["pixelFormat"] = "rgba",
        ["pixels"] = Convert.ToBase64String(RenderFrame(scanned)),
        ["beam"] = Beam(),
        ["cycles"] = _machine.Bus.CycleCount
    };

    private JsonObject Beam()
    {
        Apple2Beam beam = _machine.Bus.Video.Beam;
        return new JsonObject
        {
            ["scanline"] = beam.Scanline,
            ["column"] = beam.ColumnClock,
            ["cycleInFrame"] = beam.CycleInFrame,
            ["horizontalBlank"] = beam.HorizontalBlank,
            ["verticalBlank"] = beam.VerticalBlank,
            ["fetchAddress"] = _machine.Bus.Video.FetchAddress,
            ["cycles"] = _machine.Bus.CycleCount
        };
    }

    private JsonObject DiskState() => _model.IsIIc() ? PortDiskState() : new JsonObject
    {
        ["installed"] = _machine.Bus.DiskII.IsInstalled,
        ["dataLatch"] = _machine.Bus.DiskII.DataLatch,
        ["writeMode"] = _machine.Bus.DiskII.WriteMode,
        ["drives"] = Enumerable.Range(1, 2).Select(drive =>
        {
            DiskDriveState state = _machine.Bus.DiskII.State(drive);
            return new JsonObject
            {
                ["drive"] = drive,
                ["quarterTrack"] = state.QuarterTrack,
                ["track"] = state.QuarterTrack / 4.0,
                ["bitPosition"] = state.BitPosition,
                ["bitCount"] = state.BitCount,
                ["motor"] = state.Motor,
                ["mounted"] = state.Mounted,
                ["writeProtected"] = state.WriteProtected,
                ["dirty"] = state.Dirty
            };
        }).ToJsonArray()
    };
}
