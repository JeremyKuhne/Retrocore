// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The Apple IIc and IIc Plus: their launch, and their ports where the other models have slots.
internal sealed partial class Apple2DebugTarget
{
    // The name by which a host knows that the machine's mouse moves by steps, as a mouse card's does not. Its movements
    // are the same as apple2/mouse's.
    private const string SteppingMouseRequest = "apple2c/mouse";

    /// <summary>
    ///  The hardware row's value for the mouse on the Apple IIc's connector.
    /// </summary>
    internal const string PortMouse = "Mouse";

    // The launch's controllerType for the mouse, which shares its connector with a joystick.
    private const string MouseType = "mouse";

    // The longest that the ROM takes from power-on to asking for a disk, or to BASIC with a disk that starts it.
    private const double StartupSeconds = 60;
    private const double StartupLookSeconds = 0.1;
    private const string CheckDrive = "Check Disk Drive";

    // The most that Apple's manual has for the IIc with the memory expansion card's ROMs.
    private const int MaximumUniDisks = 3;

    // The IIc Plus's own 3.5-inch drive and the two that can be outside.
    private const int MaximumDrives35 = 3;

    // The versions of the IIc's newest ROM and of the IIc Plus's.
    private const byte NewestVersion = 4;
    private const byte PlusVersion = 5;

    private const byte Escape = 0x1B;
    private const uint FirmwareStart = 0xC100;

    // Whether the machine is to start with its accelerator off and has not run yet.
    private bool _startsSlow;

    // The options that put something in a slot or say how it is. disk35Images is the IIc Plus's too, whose disks it gives.
    private static readonly string[] s_slotOptions =
    [
        "slot0", "firmwareCardRoms", "diskController", "diskBootRom", "diskSequencerRom", "sequencerLayout", "diskSectors", "mockingboard",
        "mouse", "disk35", "disk35Images", "disk35Mode", "proFiles", "superSerialCards", "grapplerCards", "scsiCards", "videoterm", "softCard"
    ];

    private static readonly DebugRegion[] s_portRegions =
    [
        .. AppleRegions().Where(region => region.Start is < 0xC100 or >= 0xD000),
        new("Firmware of the ports and the 80-column display", 0xC100, 0xF00, "rom")
    ];

    // A half count of the mouse left over, as two of the picture's dots across are one of its counts.
    private int _mouseDot;

    /// <summary>
    ///  Gets whether the machine is an Apple IIc or IIc Plus. With no disk the IIc stops to ask for one instead of
    ///  starting BASIC, and the IIc Plus takes a while to look.
    /// </summary>
    internal bool IsIIc => _model.IsIIc();

    /// <summary>
    ///  Launches an Apple IIc or IIc Plus from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are dumps, as MAME names them, in <c>romDirectory</c>, <c>RETROCORE_IIC_ROMS</c> or the cache's
    ///   <c>apple2c-roms/extract</c> folder, or the SDK's build, as <see cref="LaunchRoms"/> chooses. <c>romVersion</c>
    ///   chooses one of the IIc's four by the number that Apple gives it, or else the newest there is. <c>memoryCard</c> is
    ///   the memory expansion card's kilobytes.
    ///  </para>
    ///  <para>
    ///   <c>disks</c> are the 5.25-inch disks in the built-in drive and the external one, <c>diskImage</c> the built-in
    ///   drive's alone, and <c>dos</c> a disk with the program. <c>uniDisks</c> counts the UniDisk 3.5 drives, and
    ///   <c>uniDiskImages</c> are their disks (<see cref="LaunchUniDisks"/>). <c>controllerType</c> is what the mouse and joystick
    ///   connector holds, a mouse unless it says a joystick or a KoalaPad, and <c>printer</c> what serial port 1 does.
    ///  </para>
    ///  <para>
    ///   The IIc Plus has one ROM, and no 5.25-inch drive of its own: <c>disks</c> are two external ones'. <c>disk35Images</c> are
    ///   the 3.5-inch disks in its built-in drive and up to two external Apple 3.5 Drives, which are connected when the list
    ///   has a place for them, and <c>diskImage</c> goes in the first drive of its size. <c>accelerator</c> false starts it at
    ///   1 MHz, where it stays until a reset, as with Escape held.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <param name="model">Which of the two it is.</param>
    /// <param name="basicSource">The AppleSoft listing the launch asks for.</param>
    /// <param name="sdk">The SDK's ROM sources the launch names, or null.</param>
    /// <returns>The target, reset and past its first cycles.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    private static Apple2DebugTarget LaunchIIc(JsonObject args, Apple2Model model, BasicSourceKind basicSource, string? sdk)
    {
        bool isPlus = model == Apple2Model.IIcPlus;
        string name = model.DisplayName();
        foreach (string option in s_slotOptions)
        {
            if (IsGiven(args[option]) && !(isPlus && option == "disk35Images"))
            {
                throw new ArgumentException($"{option} is not the {name}'s, which has no slots.");
            }
        }

        if (basicSource != BasicSourceKind.Native)
        {
            throw new ArgumentException($"basicSource macro10 has no {name}'s Applesoft.");
        }

        if (args.String("monitor") is not null)
        {
            throw new ArgumentException("monitor is the II's: original or autostart.");
        }

        if (args.Bool("programmersAid") ?? false)
        {
            throw new ArgumentException("programmersAid is the II's: Programmer's Aid #1 is a chip for its D0 socket.");
        }

        if (args.Int("boardRevision") is not (null or 1))
        {
            throw new ArgumentException("boardRevision is the II's: 0 or 1.");
        }

        string? dos = args.String("dos");
        if (dos is not (null or "3.3"))
        {
            throw new ArgumentException($"The {name} starts disks of 16 sectors: dos must be 3.3.");
        }

        if (args.Int("dosYear") is not (null or 1983 or 1980))
        {
            throw new ArgumentException("dosYear must be 1983 or 1980.");
        }

        if (args.String("sound") == "mockingboard")
        {
            throw new ArgumentException($"The {name}'s sound is off or speaker.");
        }

        if (args.Int("ramKilobytes") is not (null or 48))
        {
            throw new ArgumentException("ramKilobytes is the II's and II Plus's.");
        }

        if (!isPlus && args["accelerator"] is not null)
        {
            throw new ArgumentException("accelerator is the Apple IIc Plus's.");
        }

        (Apple2Roms roms, string? dumps) = RomsIIc(args, model, version => SdkModules.BuildApple2cRoms(version, sdk));
        Apple2Machine machine = new(model, roms);
        Apple2cPorts ports = machine.Bus.Ports ?? throw new InvalidOperationException($"The {name} has no ports.");
        InstallMemoryCard(machine, args);
        if (LaunchUniDisks.Count(args) != 0 && roms.Version == 0xFF)
        {
            throw new ArgumentException("A UniDisk 3.5 needs a ROM of version 0, 3 or 4, not 255, the first.");
        }

        LaunchUniDisks.Connect(ports.Disks, args, MaximumUniDisks);
        LaunchPrinter.ConnectApple(
            args,
            ((IMachineClock)machine).ReferenceHertz,
            "serial port 1",
            printer => machine.Bus.ConnectSerial(1, printer),
            takesOthers: true);

        Apple2DebugTarget target = new(machine, model)
        {
            SdkRoms = sdk,
            Dos = dos,
            DosYear = args.Int("dosYear") ?? 1983,
            Autostart = true,
            RomDumps = dumps
        };

        if (isPlus) { target.InsertPlusDisks(args); }
        else { target.InsertPortDisks(args); }
        machine.Run(cycles: 7);
        if (args.Bool("accelerator") == false) { target.StartSlow(); }
        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");
        target.FastDisk = args.Bool("fastDisk") ?? true;
        switch (args.String("controllerType") ?? MouseType)
        {
            case MouseType:
                target.ConnectMouse();
                break;
            case "joystick":
                ports.Mouse.IsConnected = false;
                target.StartControllers(args);
                break;
            case KoalaPad.TypeName:
                ports.Mouse.IsConnected = false;
                target.ConnectPad();
                break;
            default:
                throw new ArgumentException($"An {name}'s controllerType must be mouse, joystick or koalaPad.");
        }

        return target;

        // Whether a launch gives an option, and not its value for nothing there.
        static bool IsGiven(JsonNode? value) => value switch
        {
            null => false,
            JsonArray list => list.Count != 0,
            _ => value.GetValueKind() switch
            {
                JsonValueKind.False or JsonValueKind.Null => false,
                JsonValueKind.Number => value.GetValue<double>() != 0,
                _ => true
            }
        };
    }

    // Puts in the launch's memoryCard, which gives its kilobytes.
    private static void InstallMemoryCard(Apple2Machine machine, JsonObject args)
    {
        int kilobytes = args.Int("memoryCard") ?? 0;
        if (kilobytes == 0) { return; }
        if (kilobytes is not (256 or 512 or 768 or 1024))
        {
            throw new ArgumentException("memoryCard must be 256, 512, 768 or 1024, or 0 for none.");
        }

        if (machine.Bus.Roms.Version is < 3 or 0xFF)
        {
            throw new ArgumentException($"memoryCard needs a ROM of version 3 or 4, not {machine.Bus.Roms.Version}.");
        }

        machine.Bus.InstallMemoryCard(new(kilobytes));
    }

    // The IIc's or IIc Plus's ROM and character generator: the dumps, or the SDK's build of the ROM that the launch names, the
    // newest unless it does.
    private static (Apple2Roms Roms, string? Dumps) RomsIIc(
        JsonObject args,
        Apple2Model model,
        Func<byte, Apple2Roms> build)
    {
        if (model == Apple2Model.IIcPlus)
        {
            if (args.String("romVersion") is not (null or "auto"))
            {
                throw new ArgumentException("romVersion is the Apple IIc's: the IIc Plus has one ROM.");
            }

            return LaunchRoms.Choose(
                args,
                RomVariable(model),
                RomFolder(model),
                folder => LaunchRoms.Load(
                    () => Apple2Roms.LoadIIcPlus(folder),
                    "MAME's apple2cp set unzipped, in its folder or alone"),
                () => build(PlusVersion));
        }

        byte? version = args.String("romVersion") switch
        {
            null or "auto" => null,
            "255" => 0xFF,
            "0" => 0,
            "3" => 3,
            "4" => 4,
            _ => throw new ArgumentException("romVersion must be auto, 255, 0, 3 or 4.")
        };

        return LaunchRoms.Choose(
            args,
            RomVariable(Apple2Model.IIc),
            RomFolder(Apple2Model.IIc),
            folder => LaunchRoms.Load(
                () => Apple2Roms.LoadIIc(folder, version),
                "MAME's apple2c, apple2c0, apple2c3 or apple2c4 set unzipped, in its folder or alone"),
            () => build(version ?? NewestVersion));
    }

    /// <summary>
    ///  Says why a launch would find no ROMs for an Apple IIc or IIc Plus.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROMs are there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump cannot be read.</exception>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            // Where the SDK has the sources, blank chips, of 16 KB and 4 KB, stand for its build.
            RomsIIc(args, Model(args.String("model")), version =>
            {
                SdkModules.RequireApple2cSources(version, args.FullPath("sdkRoms"));
                return new(new byte[0x4000], new byte[0x1000]);
            });

            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    // The disk port's drives that the IWM runs itself, unlike the UniDisk 3.5 drives.
    private IEnumerable<IDiskDrive> PortFloppies =>
        (_machine.Bus.Ports?.Disks.Devices ?? []).Where(drive => drive is not UniDisk35Drive).OfType<IDiskDrive>();

    // The disk port's 5.25-inch drives, an IIc's built-in one first.
    private DiskPort525Drive[] PortDrives => [.. (_machine.Bus.Ports?.Disks.Devices ?? []).OfType<DiskPort525Drive>()];

    private void InsertPortDisks(JsonObject args)
    {
        DiskPort525Drive[] drives = PortDrives;
        string?[] disks = args.ImagePaths("disks", "System.dsk");
        if (disks.Length > drives.Length)
        {
            throw new ArgumentException("disks names at most 2 disks: the built-in drive's and the external one's.");
        }

        string? image = args.FullPath("diskImage");
        if (image is not null && disks.Length != 0 && disks[0] is not null)
        {
            throw new ArgumentException("Give diskImage or the first of disks, not both: each is the built-in drive's.");
        }

        if (Dos is not null && disks.Length != 0 && disks[0] is not null)
        {
            throw new ArgumentException("Give dos or the first of disks, not both: each is the built-in drive's.");
        }

        if (Dos is not null && image is not null) { throw new ArgumentException("Give dos or diskImage, not both."); }
        for (int i = 0; i < disks.Length; i++)
        {
            if (disks[i] is { } path) { InsertPortDisk(drives[i], Path.GetFullPath(path)); }
        }

        if (image is not null) { InsertPortDisk(drives[0], image); }
    }

    // The IIc Plus's: disk35Images from the built-in drive on, disks in the 5.25-inch drives, and diskImage in the first of
    // its size.
    private void InsertPlusDisks(JsonObject args)
    {
        DiskPort port = _machine.Bus.Ports?.Disks ?? throw new InvalidOperationException("The machine has no disk port.");
        string?[] disks35 = args.ImagePaths("disk35Images", "System.2mg");
        if (disks35.Length > MaximumDrives35)
        {
            throw new ArgumentException($"disk35Images names at most {MaximumDrives35} disks: the built-in drive's and two external ones'.");
        }

        if (disks35.Length > 1) { port.AddDrives35(disks35.Length - 1); }
        DiskPort35Drive[] drives35 = [.. port.Devices.OfType<DiskPort35Drive>()];
        DiskPort525Drive[] drives525 = PortDrives;
        string?[] disks = args.ImagePaths("disks", "System.dsk");
        if (disks.Length > drives525.Length)
        {
            throw new ArgumentException($"disks names at most {drives525.Length} disks, for the external 5.25-inch drives.");
        }

        string? image = args.FullPath("diskImage");
        if (Dos is not null
            && (image is not null
                || (disks.Length != 0 && disks[0] is not null)
                || port.UniDisks.Count != 0
                || disks35.Any(path => path is not null)))
        {
            throw new ArgumentException(
                "dos starts from the first 5.25-inch drive, which the Apple IIc Plus looks in after its 3.5-inch ones: leave out "
                    + "diskImage, disk35Images, uniDisks and the first of disks.");
        }

        for (int i = 0; i < disks35.Length; i++)
        {
            if (disks35[i] is { } path) { Apple2Loader.Insert(drives35[i], Path.GetFullPath(path)); }
        }

        for (int i = 0; i < disks.Length; i++)
        {
            if (disks[i] is { } path) { Apple2Loader.Insert(drives525[i], Path.GetFullPath(path)); }
        }

        if (image is null) { return; }
        IDevice drive = Apple2gsDebugTarget.Is525(image) ? drives525[0] : drives35[0];
        if (drive.Media is not null)
        {
            throw new ArgumentException($"{drive.Info.Name} already has a disk; diskImage goes there.");
        }

        if (drive is DiskPort35Drive drive35) { Apple2Loader.Insert(drive35, image); }
        else { Apple2Loader.Insert(drives525[0], image); }
    }

    // Turns the IIc Plus's accelerator off for a program that is put in the machine at once.
    private void StartSlow()
    {
        _machine.Bus.Ports?.Accelerator?.TurnOff();
        _startsSlow = true;
    }

    // The ROM's reset turns the accelerator on unless it finds Escape held. A program put in the machine is not to find the
    // key, so it waits until the machine runs.
    private void HoldEscape()
    {
        _startsSlow = false;
        if (ProgramCounter >= FirmwareStart) { _machine.Bus.QueueKey(Escape); }
    }

    private static void InsertPortDisk(DiskPort525Drive drive, string path)
    {
        if (File.Exists(path) && ProFileMedia.IsBlockImage(path) && !Apple2gsDebugTarget.Is525(path))
        {
            throw new ArgumentException(
                $"{Path.GetFileName(path)} is not a 5.25-inch disk, the only kind {drive.Info.Name} takes. "
                    + "A 3.5-inch drive takes the others.");
        }

        Apple2Loader.Insert(drive, path);
    }

    private void ConnectMouse() => _requests[SteppingMouseRequest] = Mouse;

    // apple2/mouse on a IIc: moves the mouse by dx and dy of the picture's dots, and sets its button when pressed is given.
    // Two dots across are one of the mouse's counts, or in 80 columns one.
    private JsonObject MoveMouse(Apple2cMousePort mouse, JsonObject args)
    {
        if (!mouse.IsConnected) { return []; }
        int across = args.Int("dx") ?? 0;
        if ((_machine.Bus.Switches & Apple2Switches.Column80) == 0)
        {
            across += _mouseDot;
            _mouseDot = across % 2;
            across /= 2;
        }

        mouse.Move(across, args.Int("dy") ?? 0);
        if (args.Bool("pressed") is { } pressed) { mouse.Button = pressed; }
        return new JsonObject { ["on"] = mouse.IsMovementEnabled };
    }

    /// <summary>
    ///  Runs an Apple IIc from power-on to AppleSoft's prompt: with no disk to start, the ROM stops and asks for one, and
    ///  Control-Reset goes from there to BASIC. A IIc Plus goes there by itself once it has looked in its drives.
    /// </summary>
    internal void StartBasic()
    {
        if (_startsSlow) { HoldEscape(); }
        ulong end = CycleCount + (ulong)(StartupSeconds * ClockHertz);
        ulong look = CycleCount;
        while (CycleCount < end)
        {
            _machine.StepCycle();
            if (!IsInstructionBoundary) { continue; }
            if (ProgramCounter == _appleSoft.Rom?.Prompt && _machine.Bus.ReadArea((ushort)ProgramCounter) == Apple2MemoryArea.SystemRom)
            {
                break;
            }

            if (CycleCount < look) { continue; }
            look = CycleCount + (ulong)(StartupLookSeconds * ClockHertz);
            if (Enumerable.Range(0, 24).Any(row => TextRow(row, columns: 40).Contains(CheckDrive, StringComparison.Ordinal)))
            {
                ((IMachineLifecycle)_machine).Reset(ResetKind.Warm);
                break;
            }
        }

        _calls.Reset();
        _appleSoft.Forget();
    }

    // The machine's ROM, whose AppleSoft the debugger also finds BASIC's places in, and the DOS and Integer BASIC a disk
    // loads into RAM.
    private void AddModulesIIc(DebugInfo debug, string? directory)
    {
        const int BankSize = 0x4000;
        const int SystemRomOrigin = 0xC000;
        byte version = _machine.Bus.Roms.Version;
        byte[] system = _machine.Bus.Roms.System.ToArray();

        // The first ROM has one bank, which a dump of a larger chip can have twice.
        ReadOnlyMemory<byte> first = system.AsMemory(0, BankSize);
        ReadOnlyMemory<byte> second = system.AsMemory(BankSize);
        if (version == 0xFF || second.Span.SequenceEqual(first.Span)) { second = default; }
        string roms = SdkModules.Apple2Directory(directory);
        RomParts parts = new(
            debug,
            SdkModules.Apple2Symbols,
            roms,
            Apple2MemoryArea.SystemRom,
            nameof(ProcessorVariant.Wdc65C02),
            (first, SystemRomOrigin),
            (second, SystemRomOrigin));

        // A changed ROM with a version of its own still has AppleSoft, but no other source.
        bool hasSource = version is 0xFF or 0 or 3 or NewestVersion or PlusVersion;
        Func<AssemblyResult?> none = () => null;
        AssemblyResult?[] built = ParallelRomBuild.InOrder(
            hasSource
                ? parts.Build(SdkModules.Apple2cFirmwarePath(roms), path => SdkModules.AssembleApple2cFirmware(path, version))
                : none,
            parts.Build(SdkModules.AppleSoftPath(roms), path => SdkModules.AssembleApple2cAppleSoft(path, version)),
            hasSource
                ? parts.Build(Path.Join(roms, "System", "Monitor.asm"), path => SdkModules.AssembleApple2cMonitor(path, version))
                : none,
            hasSource && !second.IsEmpty
                ? parts.Build(SdkModules.Apple2cSecondBankPath(roms), path => SdkModules.AssembleApple2cSecondBank(path, version))
                : none);

        // Some code is in both banks at the same addresses, so the bytes of a statement don't tell the bank. The first place
        // where the banks differ below $CC00, which always reads the ROM, does: above are the IIc Plus's MIG, and the language
        // card. A look at it tells which bank a memory shows, the processor's or a bank's own.
        int mark = second.IsEmpty ? 0 : first.Span[0x100..0xC00].CommonPrefixLength(second.Span[0x100..]) + 0x100;
        Func<IDebugMemory, uint, bool>? isFirst = second.IsEmpty ? null : (memory, _) => !IsSecond(memory);
        Add(built[0], "Apple2cFirmware", isFirst);
        AssemblyResult? basic = Add(built[1], "AppleSoft", isFirst);
        Add(built[2], "Monitor", isFirst);
        if (!second.IsEmpty) { Add(built[3], "Apple2cSecondBank", (memory, _) => IsSecond(memory)); }
        _appleSoft.SetSource(basic?.SymbolsWithHistoricalNames);

        AssemblyResult? integer = SdkModules.AddLoadedTo(debug, directory);
        _integerRom = IntegerBasicRom(integer?.SymbolsWithHistoricalNames);

        bool IsSecond(IDebugMemory memory) => memory.Peek((uint)(SystemRomOrigin + mark)) == second.Span[mark];

        AssemblyResult? Add(AssemblyResult? source, string part, Func<IDebugMemory, uint, bool>? condition)
        {
            if (source is null) { return parts.AddSymbols(part); }
            debug.Add(new SourceMapModule(
                source,
                Apple2MemoryArea.SystemRom,
                collapseSingleStatementMacros: part == "AppleSoft",
                condition: condition));

            return source;
        }
    }

    private string RomNameIIc => _machine.Bus.Roms.Version switch
    {
        0xFF => "version 255, the first, 16 KB",
        0x00 => "version 0, for the UniDisk 3.5, 32 KB",
        0x03 => "version 3, for the memory expansion card, 32 KB",
        0x04 => "version 4, the revised one for the memory expansion card, 32 KB",
        0x05 => "version 5, 32 KB",
        byte version => $"version {version}, {_machine.Bus.Roms.System.Length / 1024} KB"
    };

    private IReadOnlyList<HardwareRow> PortHardware(Apple2cPorts ports) =>
    [
        new(
            "model",
            _model.DisplayName(),
            ports.Accelerator is null ? "65C02" : "65C02 at up to 4 MHz",
            "The launch's model: iic or iic-plus, a IIe with a disk drive and ports in place of slots."),
        new(
            "rom",
            "ROMs",
            RomNameIIc,
            ports.Accelerator is null
                ? "The launch's roms option chooses the chips' dumps, MAME's apple2c, apple2c0, apple2c3 or apple2c4 set, or the "
                    + "SDK's build of them. Its romVersion chooses the version, or else it is the newest there is."
                : "The launch's roms option chooses the chips' dumps, MAME's apple2cp set, or the SDK's build of them."),
        .. AcceleratorRow(ports),
        new("memory", "Memory", "128 KB", "Built in: 64 KB of main memory and 64 KB of auxiliary memory."),
        new(
            "memoryCard",
            "Memory expansion card",
            ports.MemoryCard is { } card ? $"{card.Kilobytes} KB" : "none",
            "RAM that the firmware makes a disk of in port 4. The launch's memoryCard option puts it in"
                + (ports.Accelerator is null ? ", with a ROM of version 3 or 4." : ".")),
        BuiltInRow(ports),
        PortRow(ports.Mouse.IsConnected),
        DiskRow(ports.Disks),
        new(
            "serial",
            "Serial ports",
            "Two 6551s: port 1 for a printer and port 2 for a modem, slots 1 and 2",
            "Each port sends to a file named with Record, holding what it sends until there is one, but port 1 to the launch's "
                + "printer when there is one.",
            [.. ports.SerialPorts.Select(port => port.Device.Id)]),
        LaunchPrinter.SerialRow(ports.SerialPorts[0].Printer, "serial port 1")
    ];

    private static HardwareRow[] AcceleratorRow(Apple2cPorts ports) => ports.Accelerator is { } accelerator
        ?
        [
            new(
                "accelerator",
                "Accelerator",
                accelerator.IsEnabled ? "4 MHz from an 8 KB cache" : "off, 1 MHz",
                "The processor waits for the machine's 1 MHz clock when the cache has not what it reads, and for a while after it uses "
                    + "the disk or serial ports, the speaker or the paddles. The launch's accelerator option false turns it "
                    + "off until the next reset, as Escape held through a reset does.")
        ]
        : [];

    // The IIc Plus has no 80/40 switch.
    private static HardwareRow BuiltInRow(Apple2cPorts ports)
    {
        const string Name = "Built in";
        const string Value = "Speaker, keyboard, 80-column display";
        const string Keys = "The speaker and the keyboard with its Open Apple and Solid Apple keys";
        return ports.Accelerator is not null
            ? new("builtIn", Name, Value, $"{Keys}.")
            : new(
                "builtIn",
                Name,
                Value,
                $"{Keys}, and the switch above it.",
                Settings:
                [
                    new(
                        "fortyColumns",
                        "80/40 switch down",
                        ports.Is40Columns,
                        "The switch above the keyboard, down for 40 columns. Programs read it to choose how wide to show their text, "
                            + "and some don't look.")
                ]);
    }

    private static HardwareRow DiskRow(DiskPort port)
    {
        const string Id = "disk";
        const string Name = "Disk port";
        const string UniDisks = "Its uniDisks option puts UniDisk 3.5 drives there, which answer as slot 5, and uniDiskImages disks in them.";
        string[] devices = [.. port.Devices.Select(drive => drive.Id)];
        return port.Devices.OfType<DiskPort35Drive>().Count() switch
        {
            0 => new(
                Id,
                Name,
                "The built-in 5.25-inch drive and an external one" + LaunchUniDisks.Describe(port),
                "The IWM's drives, which answer as slot 6. The launch's disks are the two drives', and its diskImage the built-in "
                    + $"drive's alone. {UniDisks}",
                devices),
            int count => new(
                Id,
                Name,
                $"The built-in 3.5-inch drive{(count == 1 ? "" : $" and {count - 1} external")}, and two 5.25-inch drives"
                    + LaunchUniDisks.Describe(port),
                "The IWM's drives, the 3.5-inch ones slot 5's and the 5.25-inch ones slot 6's. The launch's disk35Images are the first, "
                    + "with a drive outside for each after the built-in one's, its disks the others', and its diskImage goes in the "
                    + $"first of its size. {UniDisks}",
                devices)
        };
    }

    private HardwareRow PortRow(bool hasMouse)
    {
        const string Name = "Mouse and joystick port";
        return hasMouse
            ? new(
                "gamePort",
                Name,
                PortMouse,
                "Apple's mouse, which the pointer over the picture moves. The launch's controllerType option puts a joystick or "
                    + "a KoalaPad there instead.")
            : GamePortRow() with { Name = Name };
    }

    private static void SetPortSetting(Apple2cPorts ports, string id, JsonObject args)
    {
        if (id != "builtIn" || ports.Accelerator is not null || args.String("setting") != "fortyColumns")
        {
            throw new ArgumentException($"The {id} hardware has no setting '{args.String("setting")}'.");
        }

        ports.Is40Columns = args.Bool("value") ?? throw new ArgumentException("value is required.");
    }

    // The two halves of a later IIc's ROM, of which the CPU sees one at a time.
    private DebugMemoryBank RomBank(string name, string label, bool second) => new(
        name,
        label,
        [Apple2MemoryArea.SystemRom],
        [(0xC100, 0x3F00)],
        address => address < 0xC100 ? null : _machine.Bus.Roms.System[address - 0xC000 + (second ? 0x4000 : 0)],
        Poke: null,
        ReadsHere: address => _machine.Bus.IsSecondRomBank == second
            && _machine.Bus.ReadArea(address) == Apple2MemoryArea.SystemRom)
    {
        SharesAreas = true
    };

    // The memory expansion card, by its own 20-bit addresses.
    private static DebugMemoryBank CardBank(Apple2cMemoryCard card) => new(
        "card",
        "Memory expansion card",
        [Apple2MemoryArea.MemoryCard],
        [(0x0000, 0x10000)],
        address => card.Ram[address],
        (address, value) =>
        {
            card.Ram[address] = value;
            return true;
        },
        ReadsHere: _ => false,
        WritesHere: _ => false)
    {
        Wide = new(
            Apple2cMemoryCard.AddressBits,
            address => address < card.Ram.Length ? card.Ram[(int)address] : (byte)0xFF,
            (address, value) =>
            {
                if (address >= card.Ram.Length) { return false; }
                card.Ram[(int)address] = value;
                return true;
            },
            address => address < card.Ram.Length)
    };

    // apple2/disk for the disk port, whose IWM has no latch to show. The number is the place in the list, and the ID says
    // which drive that is.
    private JsonObject PortDiskState() => new()
    {
        ["installed"] = true,
        ["drives"] = PortFloppies.Select((drive, index) => new JsonObject
        {
            ["drive"] = index + 1,
            ["id"] = drive.Id,
            ["name"] = drive.Info.Name,
            ["track"] = drive.Head.Track,
            ["motor"] = drive.Head.Motor,
            ["mounted"] = drive.Media is not null,
            ["writeProtected"] = drive.Media?.WriteProtected ?? false,
            ["dirty"] = drive.Media?.Changed ?? false
        }).ToJsonArray()
    };
}
