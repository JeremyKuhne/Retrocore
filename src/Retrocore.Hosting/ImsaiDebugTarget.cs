// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Imsai;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  An IMSAI 8080 under the debugger: the 8080, RAM, the terminal on the SIO 2 or the MIO, and the FIF floppy system.
/// </summary>
/// <remarks>
///  <para>
///   The IMSAI has no ROM, so a launch with no <c>source</c> or <c>program</c> starts at address 0 in empty RAM, or with
///   <c>software</c>, one of IMSAI's programs in <see cref="ImsaiSdkModules"/>, which a launch reads into RAM there. Its
///   options are <c>ramKilobytes</c> (1-64, default 64), <c>switches</c> (the front panel's 16 switches, whose high 8
///   a program reads), <c>baudRate</c> (default 9600) and <c>upperCase</c>, which <c>software</c> turns on unless the
///   launch says otherwise, and its boards': <c>memoryProtection</c>,
///   <c>priorityInterrupts</c> with <c>interruptLevels</c> and <c>clockIntervals</c>, <c>mio</c> with <c>cassette</c>,
///   <c>cassetteBitRate</c> and <c>fastCassette</c>, <c>linePrinter</c>, and
///   <c>printer</c>, <c>printerSpeed</c>, <c>printerLayout</c>, <c>printerFonts</c>, <c>printerPaper</c> and
///   <c>printerDensity</c>.
///  </para>
///  <para>
///   <c>vio</c> fits the VIO-C, whose screen then takes the terminal's place, with the terminal as its keyboard. Its
///   firmware and characters are the SDK's builds of <c>Viorom.asm</c> and <c>VioCharacters.asm</c>, or the files
///   <c>vioFirmware</c>, of 2 KB, and <c>vioCharacters</c>, of 3 KB, name. <c>terminalPort</c>, <c>a</c> or <c>b</c>,
///   is the SIO 2's channel that the terminal is on: A, the default, where the VIO-C's monitor and IMDOS read the
///   keyboard, or B, where the CP/M 2.2 for the IMSAI does with the VIO-C.
///  </para>
///  <para>
///   The FIF, with four drives, is fitted when a launch gives <c>disks</c> or <c>floppyFirmware</c>, or sets <c>diskController</c>. Its firmware is
///   the SDK's build of <c>Fifware.asm</c>, from <c>sdkRoms</c> or the SDK's folder, or the 2 KB file
///   <c>floppyFirmware</c> names. With a disk in drive 0, the launch and each reset press EXAMINE until the firmware has
///   put its loader in memory, and the machine then starts at 0, whose jump goes to the loader.
///  </para>
///  <para>
///   The machine stops at power-on and after RESET until RUN is pressed. The debugger is what stops it here, so the
///   target presses RUN each time, but not after the RESET of <see cref="Panel"/>, which leaves the rest to its other
///   switches as the machine does.
///  </para>
/// </remarks>
internal sealed partial class ImsaiDebugTarget
    : MachineDebugTarget<I8080Stepper<ImsaiDebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);

    private readonly ImsaiMachine _machine;

    // The VIO-C's screen, or the terminal's.
    private readonly IVideoSource _video;
    private readonly byte[] _pixels;
    private readonly S100MachinePanel _panel;

    // The program that the launch put in RAM, or null.
    private readonly ImsaiProgram? _software;

    // Whether drive 0 had a disk when the machine last started.
    private bool _foundDisk;

    // The terminal is white on black; a monitor of another phosphor shows it in that color.
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Wraps a machine, and presses RUN.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="software">The program that the launch put in RAM, or null.</param>
    internal ImsaiDebugTarget(ImsaiMachine machine, ImsaiProgram? software = null)
        : base(machine)
    {
        _machine = machine;
        _software = software;
        Stepper = new(new Core(machine), this, is8085: false);
        _video = (IVideoSource?)machine.Bus.Vio ?? machine.Terminal;
        _pixels = new byte[_video.Width * _video.Height * 4];
        _panel = new(
            S100PanelLayouts.Imsai,
            machine.FrontPanel,
            () => machine.Lights,
            () => (machine.FrontPanel.Running ? 1UL : 0) | (ulong)(byte)~machine.Bus.ProgrammedOutput << 1,
            ResetByPanel,
            machine.ExternalClear);

        FloppyProcessor = machine.Bus.Floppy is { } floppy ? new(this, floppy) : null;
        Processors = FloppyProcessor is null ? [this] : [this, FloppyProcessor];
        Banks = FloppyProcessor is null ? [] : [FloppyProcessor.Bank];
        Dictionary<string, Func<JsonObject, JsonObject>> requests = new()
        {
            ["retro/video"] = _ => VideoFrame(),
            ["retro/media"] = Media
        };

        // With the VIO-C, the terminal's own screen isn't shown.
        if (machine.Bus.Vio is null)
        {
            requests.Add("imsai/clearScreen", _ =>
            {
                _machine.Terminal.ClearScreen();
                return [];
            });
        }

        Requests = requests;

        Start();
    }

    /// <summary>
    ///  Builds a target from a launch configuration.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The target.</returns>
    internal static ImsaiDebugTarget Launch(JsonObject args)
    {
        string?[] disks = args.ImagePaths("disks", "cpm.dsk");
        string? firmware = args.FullPath("floppyFirmware");
        bool controller = args.Bool("diskController") ?? (disks.Length > 0 || firmware is not null);
        if (!controller && disks.Length > 0) { throw new ArgumentException("Disks need the FIF (diskController)."); }
        if (disks.Length > DiskDrives) { throw new ArgumentException($"The FIF has {DiskDrives} drives."); }
        string sources = ImsaiSdkModules.SourceDirectory(args.FullPath("sdkRoms"));
        bool vio = args.Bool("vio") ?? false;
        bool channelB = args.String("terminalPort") switch
        {
            null or "a" => false,
            "b" => true,
            _ => throw new ArgumentException("terminalPort must be a or b.")
        };

        ImsaiProgram? software = args.String("software") switch
        {
            null or "none" => null,
            "scs1" => ImsaiProgram.SelfContained,
            "basic4k" => ImsaiProgram.Basic4K,
            "basic8k" => ImsaiProgram.Basic8K,
            "basic9k" => ImsaiProgram.Basic9K,
            _ => throw new ArgumentException("software must be none, scs1, basic4k, basic8k or basic9k.")
        };

        // The FIF puts its loader where the software starts.
        if (software is not null && disks.Length > 0 && disks[0] is not null)
        {
            throw new ArgumentException("software runs without a disk in drive 0, which would start instead.");
        }

        ImsaiMachine machine = new(
            new ImsaiConfiguration
            {
                RamKilobytes = args.Int("ramKilobytes") ?? 64,
                Switches = checked((ushort)(args.Int("switches") ?? 0)),
                BaudRate = args.Int("baudRate") ?? 9600,
                UpperCase = args.Bool("upperCase") ?? (software is not null),
                MemoryProtection = args.Bool("memoryProtection") ?? false,
                PriorityInterrupts = args.Bool("priorityInterrupts") ?? false,
                InterruptLevels = Levels(args["interruptLevels"]),
                ClockIntervals = ClockIntervals(args["clockIntervals"]),
                Mio = (args.String("mio") ?? "none") switch
                {
                    "none" => ImsaiMioPlacement.None,
                    "second" => ImsaiMioPlacement.Second,
                    "terminal" => ImsaiMioPlacement.Terminal,
                    _ => throw new ArgumentException("mio must be none, second or terminal.")
                },
                CassetteBitRate = args.Int("cassetteBitRate") ?? 1500,
                LinePrinter = args.Bool("linePrinter") ?? LaunchPrinter.IsWanted(args),
                FloppyDrives = DiskDrives,
                FloppyFirmware = controller ? Firmware(firmware, sources) : default,
                TerminalOnChannelB = channelB,
                Vio = vio,
                VioFirmware = vio
                    ? VioRom(args.FullPath("vioFirmware"), sources, ImsaiSdkModules.AssembleVioFirmware)
                    : default,
                VioCharacters = vio
                    ? VioRom(args.FullPath("vioCharacters"), sources, ImsaiSdkModules.AssembleVioCharacters)
                    : default
            });

        if (machine.Bus.Printer is { } lif)
        {
            LaunchPrinter.Connect(args, lif.Cable);
        }
        else if (LaunchPrinter.IsWanted(args))
        {
            throw new ArgumentException("A printer needs linePrinter, the interface that it is on.");
        }

        if (software is { } program) { LoadSoftware(machine, program, sources); }

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } path) { FloppyMedia.Insert(DrivesOf(machine)[drive], path); }
        }

        if (args.String("cassette") is { } tape) { S100CassetteMedia.Insert(CassetteOf(machine), tape); }
        ImsaiDebugTarget target = new(machine, software)
        {
            SdkFirmware = firmware is null,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        // A saved machine or the journal can put a disk in drive 0 yet, which is not to boot over the software.
        if (software is not null) { target.PassDiskCheck(); }
        return target;
    }

    // Reads a program into RAM at address 0, as its paper tape's loader does.
    private static void LoadSoftware(ImsaiMachine machine, ImsaiProgram program, string sources)
    {
        ReadOnlySpan<byte> bytes = ImsaiSdkModules.AssembleProgram(program, sources).Sections[0].Bytes.Span;
        if (bytes.Length > machine.Configuration.RamKilobytes * 1024)
        {
            throw new ArgumentException($"software needs more than {machine.Configuration.RamKilobytes} KB of RAM.");
        }

        for (int address = 0; address < bytes.Length; address++) { machine.Bus.Poke((ushort)address, bytes[address]); }
    }

    private static ImsaiInterruptLevels Levels(JsonNode? args)
    {
        if (args is not (null or JsonObject)) { throw new ArgumentException("interruptLevels must be an object."); }
        ImsaiInterruptLevels levels = new();
        return args is null
            ? levels
            : new(
                args.Int("memoryProtection") ?? levels.MemoryProtection,
                args.Int("interval") ?? levels.Interval,
                args.Int("serialA") ?? levels.SerialA,
                args.Int("serialB") ?? levels.SerialB);
    }

    private static IReadOnlyList<int> ClockIntervals(JsonNode? args) => args switch
    {
        null => new ImsaiConfiguration().ClockIntervals,
        JsonArray given => [.. given.Select(Tenths)],
        _ => throw new ArgumentException("clockIntervals must be an array of three intervals in milliseconds.")
    };

    // The launch gives milliseconds, and the board counts tenths. Anything else becomes 0, which the
    // configuration refuses.
    private static int Tenths(JsonNode? interval)
    {
        if (!double.TryParse(interval?.ToString(), CultureInfo.InvariantCulture, out double milliseconds)) { return 0; }
        double tenths = Math.Round(milliseconds * 10);
        return Math.Abs((milliseconds * 10) - tenths) < 0.001 ? (int)tenths : 0;
    }

    /// <summary>
    ///  Runs the machine until CP/M shows its prompt, and types a command at it (<see cref="CpmPrompt"/>).
    /// </summary>
    /// <param name="command">The command, such as a program's name.</param>
    /// <param name="seconds">The most of the machine's seconds to wait for the prompt.</param>
    /// <param name="pace">
    ///  Called after each fiftieth of a second of machine time with the cycles run so far, to pace the boot, or null.
    /// </param>
    /// <exception cref="TimeoutException">CP/M did not show its prompt in time.</exception>
    internal void TypeAtPrompt(string command, double seconds, Action<long>? pace = null)
    {
        // The CP/M 2.2 disk of the SDK's catalog starts by running the commands in PROFILE.SUB.
        CpmPrompt.Type(
            _machine.Terminal,
            ScreenLines,
            command,
            seconds,
            pace,
            ClockHertz,
            busy: () => Drives.Any(drive => drive.Activity != DeviceActivity.Idle),
            cycles => _machine.Run((ulong)cycles));

        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  The drives on the FIF.
    /// </summary>
    internal const int DiskDrives = 4;

    /// <summary>
    ///  Gets the FIF's drives, or none without it.
    /// </summary>
    internal IReadOnlyList<ImsaiFloppyDrive> Drives => DrivesOf(_machine);

    /// <summary>
    ///  Gets whether the SDK built the FIF's firmware.
    /// </summary>
    internal bool SdkFirmware { get; init; }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal ImsaiMachine Machine => _machine;

    /// <summary>
    ///  Gets the FIF's own 8080, or null without the FIF.
    /// </summary>
    internal ImsaiFloppyDebugProcessor? FloppyProcessor { get; }

    /// <inheritdoc/>
    public override IReadOnlyList<IDebugProcessor> Processors { get; }

    /// <inheritdoc/>
    public override IReadOnlyList<DebugMemoryBank> Banks { get; }

    /// <inheritdoc/>
    public override string ThreadName => "IMSAI 8080";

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
    public override DebugFrame Frame => AltairDebugTarget.FrameOf(_machine.Processor.Registers);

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
    ///   The FIF takes the bus with HOLD: for a byte at a time, and from an <c>OUT $FD</c> until it reads the byte, which
    ///   is at a command's end if it is busy. The front panel's STOP holds the CPU too, by its READY line, inside a
    ///   machine cycle.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Processor.IsHolding || _machine.Processor.IsHeld;

    /// <inheritdoc/>
    public override bool Accelerated => FastCassette && _machine.Bus.Mio is { Cassette.Moving: true };

    /// <summary>
    ///  Gets or sets whether the machine runs as fast as it can while a program reads or records the cassette.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x0100;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => ImsaiMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "IMSAI";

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
        if (cycles <= 0) { return; }

        ulong before = FloppyProcessor?.PauseTracking() ?? 0;
        try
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
        finally
        {
            FloppyProcessor?.ResumeTracking(before);
        }
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WhiteMonochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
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
            if (address + index > 0xFFFF || _machine.Bus.Area((ushort)(address + index)) != ImsaiMemoryArea.Ram)
            {
                throw new ArgumentException($"Program must fit in RAM; ${address + index:X4} is not RAM.");
            }
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Poke((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        directory = ImsaiSdkModules.SourceDirectory(directory);
        if (_software is { } program)
        {
            debug.Add(new SourceMapModule(ImsaiSdkModules.AssembleProgram(program, directory), ImsaiMemoryArea.Ram));
        }

        if (_machine.Bus.Vio is not null)
        {
            const int Start = ImsaiVio.BaseAddress + ImsaiVio.ScreenSize;
            AssemblyResult? vio = SdkRomPart.Find(
                debug,
                ImsaiSdkModules.Symbols,
                directory,
                ImsaiSdkModules.VioFirmwareSource,
                static path => ImsaiSdkModules.AssembleVioFirmware(Path.GetDirectoryName(path)),
                ImsaiMemoryArea.VioFirmware,
                [.. Enumerable.Range(Start, ImsaiVio.FirmwareSize).Select(address => _machine.Bus.Peek((ushort)address))],
                Start,
                I8080Isa.Name);

            // A statement of the source's applies only where memory has its bytes, so it can show what another firmware shares.
            if (vio is null && SdkFiles.Exists(Path.Join(directory, ImsaiSdkModules.VioFirmwareSource)))
            {
                vio = ImsaiSdkModules.AssembleVioFirmware(directory);
            }

            if (vio is not null) { debug.Add(new SourceMapModule(vio, ImsaiMemoryArea.VioFirmware)); }
        }

        // The FIF's firmware is its own 8080's.
        if (FloppyProcessor is not { } floppy) { return; }
        byte[] rom = [.. Enumerable.Range(0, ImsaiFloppyController.FirmwareSize).Select(address => (byte)floppy.Peek((uint)address))];
        AssemblyResult? firmware = SdkRomPart.Find(
            debug,
            ImsaiSdkModules.Symbols,
            directory,
            ImsaiSdkModules.FirmwareSource,
            ImsaiSdkModules.AssembleFirmware,
            ImsaiFloppyArea.Controller,
            rom,
            processor: I8080Isa.Name);

        if (firmware is null) { return; }
        debug.Add(new SourceMapModule(firmware, ImsaiFloppyArea.Controller));
    }

    /// <inheritdoc/>
    public override void Reset()
    {
        ResetByPanel();
        Start();
    }

    // The panel's RESET leaves the machine stopped at address 0, for its other switches to start.
    private void ResetByPanel()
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
        ["machine"] = DebugMachines.Imsai,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        SerialTerminal terminal = _machine.Terminal;
        ImsaiVio? vio = _machine.Bus.Vio;
        JsonObject state = new()
        {
            ["columns"] = vio?.Columns ?? SerialTerminal.Columns,
            ["rows"] = ScreenLines().ToJsonArray(),
            ["video"] = VideoObject(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };

        // The VIO-C has no cursor of its own: its firmware shows the character there reversed.
        if (vio is null)
        {
            state["cursor"] = new JsonObject { ["row"] = terminal.CursorRow, ["column"] = terminal.CursorColumn };
        }

        return state;
    }

    // The lines of text on the VIO-C's screen, or the terminal's.
    private string[] ScreenLines() => _machine.Bus.Vio is { } vio
        ? [.. Enumerable.Range(0, vio.Rows).Select(vio.Line)]
        : CpmPrompt.Lines(_machine.Terminal);

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_video.Width, _video.Height);

    /// <inheritdoc/>
    public override ICharacterSet? CharacterSet => _machine.Bus.Vio;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        ImsaiConfiguration configuration = _machine.Configuration;
        return
        [
            new(
                "model",
                "IMSAI 8080",
                "8080 at 2 MHz",
                "IMS Associates' S-100 computer, with the MPU-A; it has no ROM of its own, so it starts at $0000 in RAM."),
            new(
                "memory",
                "Memory",
                $"{Math.Min(configuration.RamKilobytes, configuration.Vio ? ImsaiVio.BaseAddress / 1024 : 64)} KB at $0000"
                    + (configuration.MemoryProtection ? " on RAM 4A boards, protected through port $FE" : ""),
                "The launch's ramKilobytes option: 1 to 64. Its memoryProtection option has programs protect 1 KB blocks."),
            new(
                "serial",
                "SIO 2",
                _machine.Bus.Sio is null ? "none" : $"Two 8251 USARTs at ports $02 and $04, {configuration.BaudRate} baud",
                (configuration.TerminalOnChannelB
                    ? "Channel B, at ports $04 and $05, has the terminal, and channel A, at $02 and $03, nothing. "
                    : "Channel A, at ports $02 and $03, has the terminal, and channel B, at $04 and $05, nothing. ")
                    + "The launch's terminalPort option chooses, and baudRate sets both. The mio option can put the MIO in "
                    + "its place."),
            new(
                "mio",
                "MIO",
                _machine.Bus.Mio is not { } mio
                    ? "none"
                    : $"Cassette at port ${mio.BasePort:X2}, {configuration.CassetteBitRate} bits a second, and a serial port"
                        + (_machine.Bus.Sio is null ? " with the terminal" : ""),
                "The launch's mio option: second puts it beside the SIO 2, terminal in its place, as 9K BASIC's cassette needs; "
                    + "cassette loads a tape.",
                _machine.Bus.Mio is { } board ? [board.Cassette.Id] : null),
            new(
                "printer",
                "LIF",
                _machine.Bus.Printer is { } lif ? $"{lif.Cable.Printer?.Device.Info.Name ?? "Line printer"} at port $F6" : "none",
                "The launch's linePrinter option, and its printer option for a dot matrix printer's pages. What it prints is "
                    + "held until Record names a file.",
                _machine.Bus.Printer is { } printer ? [printer.Device.Id] : null),
            new(
                "interrupts",
                "PIC-8",
                configuration.PriorityInterrupts ? "Priority interrupts and a clock at port $F7" : "none",
                "The launch's priorityInterrupts option; interruptLevels and clockIntervals set its jumpers."),
            new(
                "disk",
                "FIF",
                _machine.Bus.Floppy is null
                    ? "none"
                    : $"Floppy system at port $FD, {Drives.Count} 8-inch drives"
                        + (SdkFirmware ? ", firmware from the SDK's source" : ""),
                "The launch's diskController option, or disks: IMSAI's floppy controller, with an 8080 of its own."),
            new(
                "video",
                "VIO-C",
                _machine.Bus.Vio is not { } vio
                    ? "none"
                    : $"{vio.Columns}x{vio.Rows} at $F000"
                        + (configuration.VioFirmware.IsEmpty ? "" : ", firmware at $F800"),
                "The launch's vio option: IMSAI's video board. Its screen takes the terminal's place, and the terminal is its "
                    + "keyboard."),
            new(
                "terminal",
                "Terminal",
                configuration.UpperCase ? "80x24, ADM-3A controls, caps lock" : "80x24, ADM-3A controls",
                "A glass teletype: ^H ^J ^K ^L move the cursor, ^Z clears, ESC = row column places it."),
            new(
                "panel",
                "Front panel",
                $"Switches ${_machine.FrontPanel.Switches:X4}, programmed output ${_machine.Bus.ProgrammedOutput:X2}",
                "The launch's switches option; IN $FF reads the high 8, and OUT $FF lights the programmed output lights.")
        ];
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (ImsaiFloppyDrive drive, "insert"):
                FloppyMedia.Insert(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (ImsaiFloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (ImsaiFloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (ImsaiCassette cassette, "insert"):
                S100CassetteMedia.Insert(cassette, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (ImsaiCassette cassette, "record"):
                S100CassetteMedia.Record(cassette, args);
                break;
            case (ImsaiCassette cassette, "eject"):
                cassette.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private static ImsaiCassette CassetteOf(ImsaiMachine machine) =>
        machine.Bus.Mio?.Cassette ?? throw new ArgumentException("A cassette needs the MIO (mio).");

    // The FIF's firmware: the file a launch names, or the build of the SDK's source.
    private static byte[] Firmware(string? path, string sources) => path is not null
        ? File.ReadAllBytes(path)
        : ImsaiSdkModules.AssembleFirmware(Path.Join(sources, ImsaiSdkModules.FirmwareSource)).Sections[0].Bytes.ToArray();

    // One of the VIO-C's ROMs: the file a launch names, or the build of the SDK's source.
    private static byte[] VioRom(string? path, string sources, Func<string?, AssemblyResult> build) =>
        path is not null ? File.ReadAllBytes(path) : build(sources).Sections[0].Bytes.ToArray();

    private static IReadOnlyList<ImsaiFloppyDrive> DrivesOf(ImsaiMachine machine) => machine.Bus.Floppy?.Interface.Drives ?? [];

    /// <summary>
    ///  Boots the disk in drive 0 when it went in after the machine started, as a saved machine's or the journal's does:
    ///  the machine started without a disk, so the FIF's loader is not in memory. Software of the launch's runs instead.
    /// </summary>
    internal void BootInserted()
    {
        if (_software is not null || _foundDisk || Drives is not [{ Disk: not null }, ..]) { return; }

        // The reset is the launch's, not one to stop for.
        Reset();
        _ = TakeResetStop();
    }

    /// <summary>
    ///  Has the FIF's firmware look for a disk before one goes in, as it does only when it starts: a program is about to
    ///  be loaded, or software is in RAM, and the firmware would write its loader over it. The machine is at its reset
    ///  again, running.
    /// </summary>
    internal void PassDiskCheck()
    {
        if (_foundDisk || _machine.Bus.Floppy is null) { return; }
        _machine.Reset();
        _machine.Run(LoaderWait);
        _machine.Processor.Reset();
        _machine.FrontPanel.Run();
    }

    // Presses RUN on a machine just reset. With a disk in drive 0, it first presses EXAMINE until the FIF's firmware has
    // written its loader and pointed the jump at 0 to it: the FIF gets at most a byte in for each cycle that the panel
    // gives the stopped CPU. An operator can press it once, and then RUN, which lets in the rest, but the loader would
    // then be running before the launch has put its own program in.
    private void Start()
    {
        _foundDisk = Drives is [{ Disk: not null }, ..];
        if (_foundDisk)
        {
            // The RAM may still have the last loader's jump, which would end the presses before the first.
            _machine.Bus.Write(1, 0);
            _machine.Run(LoaderWait);
            ushort switches = _machine.FrontPanel.Switches;
            _machine.FrontPanel.Switches = 0;
            for (int press = 0; press < LoaderPresses && _machine.Bus.Peek(address: 1) != LoaderStart; press++)
            {
                _machine.FrontPanel.Examine();
                _machine.Run(LoaderPress);
            }

            _machine.FrontPanel.Switches = switches;

            // The panel stopped the CPU in the fetch at 0. It starts again there at an instruction's start, where the
            // debugger can set its registers and see the reset.
            _machine.Processor.Reset();
        }

        _machine.FrontPanel.Run();
    }

    // The low byte of the loader's start, which the firmware writes at $0001 last; the CPU cycles that the firmware takes
    // to find the disk and to write what an EXAMINE lets it, both with room; and more presses than it needs.
    private const byte LoaderStart = 0x87;
    private const ulong LoaderWait = 200_000;
    private const ulong LoaderPress = 20_000;
    private const int LoaderPresses = 64;

    // retro/media: the MIO's cassette (device cassette), and the FIF's disks, by device disk0-disk3 or by device disk
    // with drive 0-3.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string id = args.String("device") ?? (_machine.Bus.Mio is null || _machine.Bus.Floppy is not null ? "disk" : "cassette");
        if (id == "disk") { id = $"disk{args.Int("drive") ?? 0}"; }
        IDevice device = id == "cassette"
            ? CassetteOf(_machine)
            : Drives.FirstOrDefault(drive => drive.Id == id)
                ?? throw new ArgumentException("device must be cassette, or a drive of the FIF, such as disk0.");

        // As retro/device does: the host saves and reverts, and keeps a changed disk that leaves for Undo.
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

    private JsonObject MediaState() => new()
    {
        ["cassette"] = S100CassetteMedia.State(_machine.Bus.Mio?.Cassette),
        ["disks"] = Drives.Select(drive => (JsonNode)new JsonObject
        {
            ["drive"] = drive.Number,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["writeProtected"] = drive.Disk?.IsWriteProtected ?? false,
            ["cylinder"] = drive.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _video.Width,
        ["height"] = _video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        RenderVideo();
        return new JsonObject
        {
            ["width"] = _video.Width,
            ["height"] = _video.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }
}
