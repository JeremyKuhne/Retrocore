// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Hosting.Roms;
using Retrocore.Isa;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;
using Retrocore.Media.Altair;
using Retrocore.Media.NorthStar;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  An MITS Altair 8800 under the debugger: the 8080, RAM, and the terminal on the 88-2SIO.
/// </summary>
/// <remarks>
///  <para>
///   The Altair has no ROM, so a launch with no <c>source</c> or <c>program</c> starts at address 0 in empty RAM, or at
///   the boot PROM that <c>startProm</c> names, that <c>disks</c> need (DBL, or MDBL for Minidisks) or that a
///   <c>cassette</c> alone does (MBL). Its options are <c>ramKilobytes</c> (1-64, default 64), <c>switches</c> (the front panel's 16 switches, whose high 8
///   are the sense switches), <c>terminal</c> (<c>glass</c>, or a Teletype at its own speed, <c>teletype</c>, or at full
///   speed, <c>teletypeFast</c>) and <c>baudRate</c> (the serial board's, default 9600, or 110 for <c>teletype</c>).
///  </para>
///  <para>
///   <c>diskController</c> is true for the 88-DCDD, with 8-inch drives, or <c>minidisk</c> for the 88-MDS, with 5.25-inch
///   ones, or <c>northStar</c> for North Star's single density controller, with its own. The launch's <c>disks</c> go in
///   the drives of the one fitted. Left out, the first of them chooses it: an <c>.nsi</c> is North Star's, and another's
///   size says.
///  </para>
///  <para>
///   <c>linePrinter</c> fits the 88-C700 printer interface, which <c>printer</c> brings. <c>printerSpeed</c>,
///   <c>printerLayout</c>, <c>printerFonts</c>, <c>printerPaper</c>, <c>printerDensity</c> and <c>printerLineFeeds</c> set
///   the printer up.
///  </para>
///  <para>
///   The boot PROMs, each an <see cref="AltairProm"/>, come from the ROM library, unless <c>roms</c> is text or there is a
///   <c>romDirectory</c>. Then they are MITS's dumps or the SDK's build of the same PROMs, by
///   <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_ALTAIR_ROMS</c> or the cache's
///   <c>altair-disk</c>, holding each PROM's <see cref="AltairProm.Dump"/>, such as <c>dbl.bin</c>.
///  </para>
///  <para>
///   North Star's boot PROM, on its controller, is the dump <c>mds-a-boot.bin</c> or the SDK's build, by the same rule.
///  </para>
/// </remarks>
internal sealed partial class AltairDebugTarget
    : MachineDebugTarget<I8080Stepper<AltairDebugTarget.Core>>
{
    /// <summary>
    ///  The launch's <c>terminal</c> for a screen.
    /// </summary>
    internal const string GlassTerminal = "glass";

    /// <summary>
    ///  The launch's <c>terminal</c> for a Teletype, at its own 110 baud unless the launch gives another.
    /// </summary>
    internal const string Teletype = "teletype";

    /// <summary>
    ///  The launch's <c>terminal</c> for a Teletype as fast as the screen.
    /// </summary>
    internal const string FastTeletype = "teletypeFast";

    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);

    private readonly AltairMachine _machine;
    private readonly byte[] _pixels;
    private readonly S100MachinePanel _panel;

    // The ADM-3A's phosphor was white; a monitor of another phosphor shows it in that color.
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Wraps a machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal AltairDebugTarget(AltairMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this, is8085: false);
        _pixels = new byte[machine.Terminal.Width * machine.Terminal.Height * 4];
        _panel = new(
            S100PanelLayouts.Altair,
            machine.FrontPanel,
            () => machine.Lights,
            static () => 0,
            Reset,
            machine.ExternalClear);

        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
            ["retro/media"] = Media,
            ["altair/clearScreen"] = _ =>
            {
                _machine.Terminal.ClearScreen();
                return [];
            }
        };

        if (machine.Terminal.Teletype is { } teletype)
        {
            Requests = new Dictionary<string, Func<JsonObject, JsonObject>>(Requests)
            {
                ["retro/paper"] = args =>
                {
                    teletype.Look(args.Int("back") ?? 0);
                    return new JsonObject { ["back"] = teletype.Back, ["lines"] = teletype.Lines };
                }
            };
        }
    }

    /// <summary>
    ///  Builds a target from a launch configuration.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <param name="loads">Whether a program loads once the machine is built, which starts in place of a PROM.</param>
    /// <returns>The target.</returns>
    internal static AltairDebugTarget Launch(JsonObject args, bool loads = false)
    {
        string terminal = args.String("terminal") ?? GlassTerminal;
        if (terminal is not (GlassTerminal or Teletype or FastTeletype))
        {
            throw new ArgumentException($"terminal must be {GlassTerminal}, {Teletype} or {FastTeletype}.");
        }

        AltairConfiguration configuration = new()
        {
            Teletype = terminal != GlassTerminal,
            RamKilobytes = args.Int("ramKilobytes") ?? 64,
            Switches = checked((ushort)(args.Int("switches") ?? 0)),
            BaudRate = args.Int("baudRate") ?? (terminal == Teletype ? 110 : 9600),
            Console = (args.String("console") ?? "2sio") switch
            {
                "2sio" => AltairConsole.Serial2Sio,
                "sio" => AltairConsole.Sio,
                _ => throw new ArgumentException("console must be 2sio or sio.")
            },
            CassetteInterface = args.Bool("cassetteInterface") ?? true,
            LinePrinter = args.Bool("linePrinter") ?? LaunchPrinter.IsWanted(args),
            UpperCase = args.Bool("upperCase") ?? (args.String("basic") is not null)
        };

        string?[] disks = args.ImagePaths("disks", "cpm.dsk");
        (bool controller, configuration.Minidisk, bool northStar) = Controllers(args, disks);
        configuration.DiskDrives = controller ? DiskDrives : 0;

        string? sdkRoms = args.FullPath("sdkRoms");
        (AltairProm[] fitted, AltairProm? start) = PromsToFit(args, controller, configuration.Minidisk, northStar, loads);
        if (start == AltairProm.Mbl && args["switches"] is null)
        {
            configuration.Switches = MblSwitches(configuration.Console, args.String("cassette"));
        }

        LibraryRoms? library = LibraryRoms.For(args);
        (AltairRoms proms, bool sdkProms) = library is null
            ? Proms(args, fitted, sdkRoms)
            : (fitted.Aggregate(new AltairRoms(), (roms, prom) => prom.Fit(roms, library.Choose(args, prom.Hardware).Read("prom"))), false);

        (byte[] cardProm, bool sdkCardProm) = (northStar, library) switch
        {
            (false, _) => ([], false),
            (true, null) => NorthStarProm(args, sdkRoms),
            (true, { } chosen) => (chosen.Choose(args, NorthStarHardware).Read("boot"), false)
        };

        NorthStarController? card = northStar ? new(cardProm, AltairTiming.ClockHertz) : null;
        AltairMachine machine = new(configuration, proms, card);
        ConnectPrinter(args, machine);
        AltairDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            Library = library,
            SdkProms = sdkProms,
            SdkCardProm = sdkCardProm
        };

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is not { } path) { continue; }
            IDevice device = card is null ? target.Drives[drive] : card.Drives[drive];
            target.DeviceAction(device, "insert", new JsonObject { ["path"] = path });
        }

        // An operator starts North Star's PROM from the front panel too.
        if (card is not null && !loads)
        {
            I8080Registers registers = machine.Processor.Registers;
            registers.PC = NorthStarController.BootAddress;
            machine.Processor.Registers = registers;
        }

        // The machine starts as an operator boots it, from the PROM: DBL and MDBL wait for a disk in drive 0, MBL
        // for a tape.
        if (start is not null)
        {
            I8080Registers registers = machine.Processor.Registers;
            registers.PC = start.Start;
            machine.Processor.Registers = registers;
        }

        if (args.String("cassette") is { } tape)
        {
            S100CassetteMedia.Insert(
                target._machine.Bus.Cassette ?? throw new ArgumentException("A cassette needs the 88-ACR cassette interface."),
                tape);
        }

        return target;
    }

    // Which disk controller a launch fits: the one diskController names, or else the one its first disk is for, or none.
    private static (bool Mits, bool Minidisk, bool NorthStar) Controllers(JsonObject args, string?[] disks)
    {
        string? named = args["diskController"] switch
        {
            null => disks.Length > 0 ? ImpliedName(disks) ?? Dcdd : null,
            JsonValue value when value.TryGetValue(out bool dcdd) => dcdd ? Dcdd : null,
            JsonValue value when value.TryGetValue(out string? name) && name is Minidisk or NorthStar => name,
            _ => throw new ArgumentException("diskController must be true (the 88-DCDD), false, minidisk (the 88-MDS) or northStar.")
        };

        if (named is null && disks.Length > 0)
        {
            throw new ArgumentException("Disks need a disk controller (diskController).");
        }

        bool northStar = named == NorthStar;
        if (northStar && disks.Length > NorthStarController.MaximumDrives)
        {
            throw new ArgumentException($"The North Star controller has {NorthStarController.MaximumDrives} drives.");
        }

        return !northStar && disks.Length > DiskDrives
            ? throw new ArgumentException($"The {(named == Minidisk ? "88-MDS" : "88-DCDD")} has {DiskDrives} drives here.")
            : (named is not null && !northStar, named == Minidisk, northStar);
    }

    // The controller that a launch's disks are for, or null when they don't say: North Star's when the first of them has
    // the extension of its disks, and otherwise the one for the size of the first that is there. One that isn't is the
    // drive's to refuse.
    private static string? ImpliedName(IEnumerable<string?> disks)
    {
        if (disks.FirstOrDefault(path => path is not null) is { } named
            && ".nsi".Equals(Path.GetExtension(PackedImage.PlainPath(named)), StringComparison.OrdinalIgnoreCase))
        {
            return NorthStar;
        }

        long? length = disks.FirstOrDefault(File.Exists) is { } first ? PackedImage.LengthOf(first) : null;
        if (length is null || AltairDiskLayout.Find(length.Value) is not { } layout) { return null; }
        return layout == AltairDiskLayout.Minidisk ? Minidisk : Dcdd;
    }

    /// <summary>
    ///  Gets the <c>diskController</c> that a launch's disks bring when it names none.
    /// </summary>
    /// <param name="disks">The launch's <c>disks</c>.</param>
    /// <returns>
    ///  The option's value: true for the 88-DCDD, <see cref="Minidisk"/> or <see cref="NorthStar"/>. Null when the disks
    ///  don't say, for which a launch fits the 88-DCDD.
    /// </returns>
    internal static JsonNode? ImpliedController(JsonArray disks) =>
        ImpliedName(disks.Select(disk => disk is JsonValue value && value.TryGetValue(out string? path) ? path : null)) switch
        {
            null => null,
            Dcdd => JsonValue.Create(value: true),
            string name => JsonValue.Create(name)
        };

    /// <summary>
    ///  Gets the <c>diskController</c> whose drives take one of MITS's disks.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>True for the 88-DCDD, or <see cref="Minidisk"/>.</returns>
    internal static JsonNode ControllerFor(AltairDiskLayout layout) =>
        layout == AltairDiskLayout.Minidisk ? JsonValue.Create(Minidisk) : JsonValue.Create(value: true);

    /// <summary>
    ///  The <c>diskController</c> value that fits the 88-MDS.
    /// </summary>
    internal const string Minidisk = "minidisk";

    /// <summary>
    ///  The <c>diskController</c> value that fits North Star's controller.
    /// </summary>
    internal const string NorthStar = "northStar";

    // The 88-DCDD here; the option's value is true.
    private const string Dcdd = "88-DCDD";

    // The C700 fed the paper by itself after a carriage return, and MITS's BASICs send it no line feed with one. CP/M
    // sends both.
    private static void ConnectPrinter(JsonObject args, AltairMachine machine)
    {
        bool feedsAfterReturn = (args.String("printerLineFeeds") ?? "printer") switch
        {
            "printer" => true,
            "computer" => false,
            _ => throw new ArgumentException("printerLineFeeds must be printer or computer.")
        };

        if (machine.Bus.Printer is { } card)
        {
            LaunchPrinter.Connect(args, card.Cable, feedsAfterReturn);
        }
        else if (LaunchPrinter.IsWanted(args))
        {
            throw new ArgumentException("A printer needs linePrinter, the interface that it is on.");
        }
    }

    /// <summary>
    ///  Runs the machine until CP/M shows its prompt, <c>A&gt;</c> alone on the terminal's last line in use, and types
    ///  a command and Return at it.
    /// </summary>
    /// <param name="command">The command, such as a program's name.</param>
    /// <param name="seconds">The most of the machine's seconds to wait for the prompt.</param>
    /// <param name="pace">
    ///  Called after each fiftieth of a second of machine time with the cycles run so far, to pace the boot, or null.
    /// </param>
    /// <exception cref="TimeoutException">CP/M did not show its prompt in time.</exception>
    internal void TypeAtPrompt(string command, double seconds, Action<long>? pace = null)
    {
        CpmPrompt.Type(
            _machine.Terminal,
            () => CpmPrompt.Lines(_machine.Terminal),
            command,
            seconds,
            pace,
            AltairTiming.ClockHertz,
            busy: null,
            cycles => _machine.Run((ulong)cycles));

        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  The disk controller's drives, when it is there.
    /// </summary>
    internal const int DiskDrives = 4;

    /// <summary>
    ///  Gets the disk controller's drives, or none without it.
    /// </summary>
    internal IReadOnlyList<AltairDiskDrive> Drives => _machine.Bus.Disk?.Drives ?? [];

    /// <summary>
    ///  Gets or sets whether the machine runs as fast as it can while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal AltairMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => "Altair 8080";

    /// <inheritdoc/>
    public override string Cpu => I8080Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8080Isa.InstructionSet;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => FrameOf(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set => _machine.Processor.Registers = _machine.Processor.Registers with { PC = (ushort)value };
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The front panel's STOP holds the CPU by its READY line, inside a machine cycle.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Processor.IsHeld;

    /// <inheritdoc/>
    public override bool Accelerated =>
        FastCassette && _machine.Bus.Cassette?.Activity is DeviceActivity.Reading or DeviceActivity.Writing;

    /// <summary>
    ///  Gets the drive doing disk I/O, rather than one whose loaded head is parked.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   North Star's software waits a second for the motors before it selects a drive, and those waits count as the
    ///   first drive's, when it has a disk.
    ///  </para>
    /// </remarks>
    internal IDevice? ActiveDisk
    {
        get
        {
            if (_machine.Bus.Disk is { } disk && disk.IsBusy) { return disk.Selected; }

            if (_machine.Bus.Card is not NorthStarController card || !card.IsBusy || !card.MotorOn) { return null; }

            // The PROM tries an empty drive, which is no I/O.
            NorthStarDrive drive = card.Selected ?? card.Drives[0];
            return drive.Disk is null ? null : drive;
        }
    }

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x0100;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => AltairMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Altair";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Page zero", 0x0000, 256);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDeviceService.Panel"/>
    public override MachinePanel Panel => _panel;

    /// <inheritdoc/>
    public override bool StepCycle()
    {
        bool fetched = base.StepCycle();
        _panel.Ran(1);
        return fetched;
    }

    /// <inheritdoc/>
    public override void RunCycles(int cycles)
    {
        // The machine runs these without StepCycle, so they are counted here.
        while (cycles > 0)
        {
            int batch = _panel.Batch(cycles);
            base.RunCycles(batch);
            _panel.Ran(batch);
            cycles -= batch;
        }
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => _machine.Terminal.Teletype is null ? DebugScreens.WhiteMonochrome : [DebugScreens.White];

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <summary>
    ///  Builds a debugger frame from the 8080's registers, in the order the instruction-set description lists them.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frame.</returns>
    internal static DebugFrame FrameOf(I8080Registers registers)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = registers.PC,
            StackPointer = registers.SP
        };

        ReadOnlySpan<ushort> values =
        [
            registers.A, registers.F, registers.B, registers.C, registers.D, registers.E, registers.H, registers.L,
            registers.BC, registers.DE, registers.HL, registers.PSW, registers.SP, registers.PC
        ];

        for (int index = 0; index < values.Length; index++) { frame[index] = values[index]; }
        return frame;
    }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name != "PSW" ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => I8080CallStack.CallAt(this, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            if (address + index > 0xFFFF || _machine.Bus.Area((ushort)(address + index)) != AltairMemoryArea.Ram)
            {
                throw new ArgumentException($"Program must fit in RAM; ${address + index:X4} is not RAM.");
            }
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <summary>
    ///  Gets whether the fitted PROMs were built from the SDK's sources rather than loaded from dumps; false with none.
    /// </summary>
    internal bool SdkProms { get; init; }

    /// <summary>
    ///  Gets whether North Star's boot PROM was built from the SDK's source; false without its controller.
    /// </summary>
    internal bool SdkCardProm { get; init; }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  A PROM maps to the SDK's source or symbol file only when that is for its bytes, as it is for MITS's dumps, so other
    ///  dumps get no map but from a source of the user's. DBL's loader runs in RAM at $2C00 once it has copied itself there,
    ///  so its names map to RAM as well, for as long as the RAM holds it.
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (hardware, _) => hardware == NorthStarHardware
            ? [new(AltairMemoryArea.CardRom, NorthStarController.BootAddress, NorthStarController.PromSize)]
            : AltairProm.All.Where(prom => prom.Hardware == hardware).Select(prom => new RomChipPart(prom.Area, prom.Address, prom.Size)));

        foreach (AltairProm prom in AltairProm.All)
        {
            ReadOnlyMemory<byte> bytes = prom.Bytes(_machine.Roms);
            if (bytes.IsEmpty || AltairSdkModules.FindProm(debug, directory, prom, bytes.Span) is not { } assembly)
            {
                continue;
            }

            int end = prom.Address + prom.Size - 1;
            debug.Add(new SourceMapModule(assembly, prom.Area, range: (prom.Address, end)));

            // Code assembled for below the PROM runs from RAM. What is before the PROM in an assembly from $0000 on is not it.
            int[] copies =
            [
                .. assembly.SourceMap
                    .Where(entry => entry.Size > 0 && assembly.Sections[entry.Section].Origin + entry.Offset >= prom.Address)
                    .Select(entry => (int)entry.RunRanges.First.Address)
                    .Where(address => address < prom.Address)
            ];

            if (copies.Length != 0)
            {
                debug.Add(new SourceMapModule(assembly, AltairMemoryArea.Ram, range: (copies.Min(), prom.Address - 1)));
            }
        }

        AddNorthStarModule(debug, directory);
    }

    // The library's hardware for North Star's controller.
    private const string NorthStarHardware = "north-star-mds-a";

    private void AddNorthStarModule(DebugInfo debug, string? directory)
    {
        if (_machine.Bus.Card is not NorthStarController card
            || AltairSdkModules.FindNorthStar(debug, directory, card, AltairMemoryArea.CardRom) is not { } assembly)
        {
            return;
        }

        const int Start = NorthStarController.BootAddress;
        debug.Add(new SourceMapModule(
            assembly,
            AltairMemoryArea.CardRom,
            range: (Start, Start + NorthStarController.PromSize - 1)));
    }

    /// <inheritdoc/>
    public override void Reset()
    {
        base.Reset();
        Stepper.Forget();
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Altair,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        AltairTerminal terminal = _machine.Terminal;
        string[] rows = new string[AltairTerminal.Rows];
        for (int row = 0; row < rows.Length; row++) { rows[row] = terminal.Line(row); }
        return new JsonObject
        {
            ["columns"] = AltairTerminal.Columns,
            ["rows"] = rows.ToJsonArray(),
            ["cursor"] = new JsonObject { ["row"] = terminal.CursorRow, ["column"] = terminal.CursorColumn },
            ["video"] = VideoObject(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Terminal.Render(_pixels, scanned: true);
        if (_machine.Terminal.Teletype is null) { DebugScreens.Show(_pixels, _screen); }
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Terminal.Width, _machine.Terminal.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        AltairConfiguration configuration = _machine.Configuration;
        return
        [
            new(
                "model",
                "Altair 8800",
                "8080 at 2 MHz",
                "MITS's S-100 computer; it has no ROM, so it starts at $0000 in RAM, or in a boot PROM."),
            new("memory", "Memory", $"{configuration.RamKilobytes} KB at $0000", "The launch's ramKilobytes option: 1 to 64."),
            new(
                "serial",
                "88-2SIO",
                $"Two MC6850 ACIAs at ports $10 and $12, {configuration.BaudRate} baud",
                configuration.Console == AltairConsole.Sio
                    ? "Nothing is connected; the terminal is on the 88-SIO. The launch's baudRate option sets both ports."
                    : "The terminal is on the first port; the second has nothing connected. The launch's baudRate option sets both."),
            .. Sio(configuration),
            new(
                "cassette",
                "88-ACR",
                configuration.CassetteInterface ? "Cassette interface at ports $06 and $07, 300 baud" : "none",
                "The launch's cassetteInterface option: an 88-SIO with a modem for a cassette recorder; cassette loads a tape.",
                _machine.Bus.Cassette is { } drive ? [drive.Id] : null),
            new(
                "printer",
                "88-C700",
                _machine.Bus.Printer is { } card
                    ? $"{card.Cable.Printer?.Device.Info.Name ?? "Line printer"} at ports $02 and $03"
                    : "none",
                "The launch's linePrinter option, and its printer option for a dot matrix printer's pages. What it prints is "
                    + "held until Record names a file.",
                _machine.Bus.Printer is { } printer ? [printer.Device.Id] : null),
            new(
                "disk",
                configuration.Minidisk ? "88-MDS" : "88-DCDD",
                _machine.Bus.Disk is { } disk
                    ? $"Floppy controller at ports $08-$0A, {disk.Drives.Count} {(configuration.Minidisk ? "5.25" : "8")}-inch drives"
                    : "none",
                configuration.Minidisk
                    ? "The launch's diskController option, minidisk, or a disk that is one: Minidisk drives for SIMH .dsk images, 35 "
                        + "tracks of 16 137-byte sectors. Four drives, which the controller turns off after 6.4 seconds with no step or timer restart."
                    : "The launch's diskController option and disks: Pertec FD-400 drives for SIMH .dsk images, 77 tracks of 32 "
                        + "137-byte sectors.",
                Drives.Count > 0 ? [.. Drives.Select(drive => drive.Id)] : null),
            .. NorthStarRow(),
            RomRow(
                "proms",
                "Boot PROMs",
                PromsValue(),
                "The launch's proms and startProm options: DBL and MDBL boot drive 0 from $FF00, MBL loads a tape from "
                    + "$FE00, and HDBL has a monitor at $FD00. "
                    + (Library is null
                        ? "They are MITS's dumps (romDirectory, RETROCORE_ALTAIR_ROMS or the cache's altair-disk), or built "
                            + "from the SDK's sources, as roms chooses."
                        : "They are the ROM library's.")),
            new(
                "terminal",
                "Terminal",
                configuration.Teletype
                    ? "Teletype Model 33"
                    : configuration.UpperCase ? "80x24, ADM-3A controls, caps lock" : "80x24, ADM-3A controls",
                configuration.Teletype
                    ? "72 capitals a line on paper, as fast as the serial board sends them. The launch's terminal option."
                    : "A glass teletype: ^H ^J ^K ^L move the cursor, ^Z clears, ESC = row column places it."),
            new(
                "panel",
                "Front panel",
                $"Switches ${_machine.FrontPanel.Switches:X4}",
                "The launch's switches option, or MBL's for the 88-ACR when it starts at MBL; IN $FF reads the high 8, the sense "
                    + "switches.")
        ];
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (AltairDiskDrive drive, "insert"):
                InsertDisk(drive, path ?? throw new ArgumentException("path is required."));
                break;
            case (AltairDiskDrive drive, "eject"):
                drive.Eject();
                break;
            case (AltairDiskDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (NorthStarDrive drive, "insert"):
                InsertDisk(drive, path ?? throw new ArgumentException("path is required."));
                break;
            case (NorthStarDrive drive, "eject"):
                drive.Eject();
                break;
            case (NorthStarDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (AltairCassette cassette, "insert"):
                S100CassetteMedia.Insert(cassette, path ?? throw new ArgumentException("path is required."));
                break;
            case (AltairCassette cassette, "record"):
                S100CassetteMedia.Record(cassette, args);
                break;
            case (AltairCassette cassette, "eject"):
                cassette.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // The North Star controller's row, when it is in a slot.
    private HardwareRow[] NorthStarRow() => _machine.Bus.Card is NorthStarController card
        ?
        [
            new(
                "northStar",
                "North Star MDS-A",
                $"Floppy controller at $E800-$EBFF, {card.Drives.Count} 5.25-inch drives",
                "The launch's diskController option, northStar, or an .nsi disk: Shugart SA-400 drives for .nsi images, "
                    + "35 tracks of 10 256-byte sectors. Its boot PROM at $E900 starts drive 1"
                    + (SdkCardProm ? ", from the SDK's source." : "."),
                [.. card.Drives.Select(drive => drive.Id)])
        ]
        : [];

    // The 88-SIO's row, when the terminal is on it.
    private static HardwareRow[] Sio(AltairConfiguration configuration) => configuration.Console == AltairConsole.Sio
        ?
        [
            new(
                "sio",
                "88-SIO",
                $"Ports $00 and $01, {configuration.BaudRate} baud",
                "The launch's console option: the terminal is on the 88-SIO.")
        ]
        : [];

    // retro/media: the 88-ACR's cassette (device cassette), MITS's disk controller's disks, by device disk0-disk3 or by
    // device disk with drive 0-3, and North Star's, by device northStar1-northStar3.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string id = args.String("device") ?? "cassette";
        if (id == "disk") { id = $"disk{args.Int("drive") ?? 0}"; }
        IDevice device = id == "cassette"
            ? _machine.Bus.Cassette ?? throw new ArgumentException("This Altair has no 88-ACR.")
            : _machine.Devices.FirstOrDefault(device => device is IDiskDrive && device.Id == id)
                ?? throw new ArgumentException("device must be cassette or one of the machine's drives, such as disk0 or northStar1.");

        // As retro/device does: the host saves and reverts, and keeps a changed disk or recording that leaves for Undo.
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null)
        {
            DeviceAction(device, action, args);
        }
        else if (answer.String("outcome") != "discarded")
        {
            return answer;
        }

        return MediaState();
    }

    // The PROMs a launch fits, and the one it starts at, which is none when a program loads. Beside the one startProm
    // names, it fits its proms option's, or without one the disk controller's, DBL or MDBL, unless startProm's takes its
    // address, or MBL for a tape. With a disk controller a tape does not choose MBL, as a disk to boot can go in its
    // drives after this. It starts at startProm's, or by default (auto) at MBL for such a tape, and otherwise at the first
    // fitted; with none, North Star's controller has its own.
    private static (AltairProm[] Fitted, AltairProm? Start) PromsToFit(
        JsonObject args,
        bool controller,
        bool minidisk,
        bool northStar,
        bool loads)
    {
        string listed = $"proms lists {AltairProm.Names("and")}.";
        AltairProm[]? proms = args["proms"] switch
        {
            null => null,
            JsonArray list =>
            [
                .. list.Select(entry => entry is JsonValue value && value.TryGetValue(out string? name)
                    ? AltairProm.ById(name) ?? throw new ArgumentException(listed)
                    : throw new ArgumentException(listed))
            ],
            _ => throw new ArgumentException(listed)
        };

        string boot = args.String("startProm") ?? "auto";
        AltairProm? named = boot == "auto"
            ? null
            : AltairProm.ById(boot) ?? throw new ArgumentException($"startProm must be auto, {AltairProm.Names("or")}.");

        bool tape = named is null && !loads && !controller && !northStar && args.String("cassette") is not null;
        AltairProm? preferred = tape ? AltairProm.Mbl : named;
        AltairProm? disk = controller ? minidisk ? AltairProm.Mdbl : AltairProm.Dbl : null;
        if (disk?.Address == named?.Address) { disk = null; }
        AltairProm[] fitted =
        [
            .. AltairProm.All.Where(prom => prom == named
                || (proms?.Contains(prom) ?? (prom == disk || (tape && prom == AltairProm.Mbl))))
        ];

        if (fitted.GroupBy(prom => prom.Address).FirstOrDefault(group => group.Count() > 1) is { } same)
        {
            string[] names = [.. same.Select(prom => prom.Name)];
            string which = names.Length == 2 ? "both" : "all";
            throw new ArgumentException(
                $"{string.Join(", ", names[..^1])} and {names[^1]} are {which} at ${same.Key:X4}, so only one can be fitted.");
        }

        return (fitted, loads ? null : fitted.FirstOrDefault(prom => prom == preferred) ?? fitted.FirstOrDefault());
    }

    // The switches MBL's manual gives for a tape in the 88-ACR, A9 and A8 up. The terminal's code beside them, as MITS's
    // software reads it from BASIC 4.0 on, is none up for the 88-2SIO and A13 for the 88-SIO; before 4.0 the 88-SIO had
    // none up.
    private static ushort MblSwitches(AltairConsole console, string? tape)
    {
        const ushort Acr = 0x0300;
        const ushort SioTerminal = 0x2000;
        bool early = tape is not null && IsBefore4(File.ReadAllBytes(tape));
        return console == AltairConsole.Sio && !early ? (ushort)(Acr | SioTerminal) : Acr;
    }

    /// <summary>
    ///  Gets whether a tape holds MITS's software from before BASIC 4.0, such as BASIC 3.2 or Package II 3.0, which reads
    ///  the terminal from the sense switches another way.
    /// </summary>
    /// <param name="tape">The tape's bytes.</param>
    /// <returns>True when its leader is of $AE, and not 4.0's $C2, as MBL's manual gives them.</returns>
    internal static bool IsBefore4(ReadOnlySpan<byte> tape) => tape.TrimStart((byte)0) is [0xAE, ..];

    // The PROMs' bytes: MITS's dumps or the SDK's build by LaunchRoms' rule, built from the SDK's sources or from sdkRoms,
    // the folder AddSdkModules maps them from too; with none fitted there is nothing to load. True when the SDK built them.
    private static (AltairRoms Roms, bool Sdk) Proms(JsonObject args, AltairProm[] fitted, string? directory)
    {
        if (fitted.Length == 0)
        {
            return args.String("roms") is null or "auto" or "sdk" or "dumps"
                ? (new(), false)
                : throw new ArgumentException("roms must be auto, sdk or dumps.");
        }

        (AltairRoms roms, string? dumps) = LaunchRoms.Choose(
            args,
            RomVariable,
            "altair-disk",
            folder => LaunchRoms.Load(
                () => fitted.Aggregate(new AltairRoms(), (roms, prom) => prom.Fit(roms, prom.ReadDump(folder))),
                $"MITS's PROMs as {string.Join(" and ", fitted.Select(prom => prom.Dump))}"),
            () => AltairSdkModules.Build(fitted, directory));

        return (roms, dumps is null);
    }

    // North Star's boot PROM, its dump or the SDK's build by the same rule. True when the SDK built it.
    private static (byte[] Prom, bool Sdk) NorthStarProm(JsonObject args, string? directory)
    {
        (byte[] prom, string? dumps) = LaunchRoms.Choose(
            args,
            RomVariable,
            "altair-disk",
            folder => LaunchRoms.Load(() => ReadNorthStarDump(folder), $"North Star's boot PROM as {NorthStarDump}"),
            () => AltairSdkModules.AssembleNorthStar(directory).Sections[0].Bytes.ToArray());

        return (prom, dumps is null);
    }

    // The dump must be the whole PROM.
    private static byte[] ReadNorthStarDump(string folder)
    {
        byte[] bytes = File.ReadAllBytes(Path.Join(folder, NorthStarDump));
        return bytes.Length == NorthStarController.PromSize
            ? bytes
            : throw new InvalidDataException($"{NorthStarDump} is {bytes.Length} bytes, not {NorthStarController.PromSize}.");
    }

    /// <summary>
    ///  The variable naming the folder of the PROMs' dumps when the launch gives no <c>romDirectory</c>.
    /// </summary>
    internal const string RomVariable = "RETROCORE_ALTAIR_ROMS";

    /// <summary>
    ///  The North Star controller's boot PROM's dump: the two 4-bit halves on bitsavers put together.
    /// </summary>
    internal const string NorthStarDump = "mds-a-boot.bin";

    private string PromsValue()
    {
        string[] fitted =
        [
            .. AltairProm.All
                .Where(prom => !prom.Bytes(_machine.Roms).IsEmpty)
                .Select(prom => $"{prom.Name} at ${prom.Address:X4}")
        ];

        return fitted.Length == 0 ? "none" : string.Join(", ", fitted) + (SdkProms ? ", from the SDK's sources" : "");
    }

    // Puts a disk in a drive, a SIMH .dsk image, which saves back to its file. The image is read before the disk in the
    // drive comes out, so a file that cannot be read leaves it in.
    private static void InsertDisk(AltairDiskDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        (AltairDisk disk, AltairDiskCodec codec) = AltairDiskCodec.Load(bytes);
        drive.Eject();
        drive.Insert(disk, full, codec.Format);
        MediaActions.Register(disk, full, codec, bytes);
    }

    // As above, for a North Star .nsi image.
    private static void InsertDisk(NorthStarDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        (NorthStarDisk disk, NorthStarDiskCodec codec) = NorthStarDiskCodec.Load(bytes);
        drive.Eject();
        drive.Insert(disk, full, codec.Format);
        MediaActions.Register(disk, full, codec, bytes);
    }

    private JsonObject MediaState()
    {
        // The one controller fitted's drives: MITS's, numbered from 0, or North Star's, from 1.
        JsonArray disks = _machine.Bus.Card is NorthStarController card
            ? card.Drives.Select(drive => (JsonNode)DriveState(drive, drive.Number)).ToJsonArray()
            : Drives.Select(drive => (JsonNode)DriveState(drive, drive.Number)).ToJsonArray();

        return new JsonObject { ["cassette"] = S100CassetteMedia.State(_machine.Bus.Cassette), ["disks"] = disks };
    }

    private static JsonObject DriveState(IDiskDrive drive, int number) => new JsonObject
    {
        ["drive"] = number,
        ["path"] = drive.Media?.Label,
        ["mounted"] = drive.Media is not null,
        ["writeProtected"] = drive.Media?.WriteProtected ?? false,
        ["cylinder"] = drive.Head.Track,
        ["selected"] = drive.Head.Selected
    };

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _machine.Terminal.Width,
        ["height"] = _machine.Terminal.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        RenderVideo();
        return new JsonObject
        {
            ["width"] = _machine.Terminal.Width,
            ["height"] = _machine.Terminal.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }
}
