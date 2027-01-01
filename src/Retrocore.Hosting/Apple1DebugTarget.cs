// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Apple-1 as the debugger sees it: a 6502, the Apple-1's memory areas, its 40x24 terminal, keyboard and
///  cassette interface.
/// </summary>
internal sealed partial class Apple1DebugTarget
    : MachineDebugTarget<Mos6502Stepper<Apple1DebugTarget.Core>>
{
    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;
    private const string MonitorDump = "wozmon.bin";
    private const string CassetteDump = "aci.bin";

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly Apple1Machine _machine;
    private readonly byte[] _pixels;

    // The terminal is white on black; a monitor of another phosphor shows it in that color.
    private string _screen = DebugScreens.Green;
    // Where the Monitor waits for a key, and its instructions there, which BASIC's are too: LDA $D011, BPL and LDA $D010.
    private const ushort MonitorPoll = 0xFF29;
    private static readonly byte[] s_poll = [0xAD, 0x11, 0xD0, 0x10, 0xFB, 0xAD, 0x10, 0xD0];
    private GuestInputPath? _monitorInput;
    private GuestInputPath? _basicInput;

    /// <summary>
    ///  Creates the target for a launched Apple-1.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Apple1DebugTarget(Apple1Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), machine.Bus.Peek);
        _pixels = new byte[machine.Terminal.Width * machine.Terminal.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = _ => VideoFrame(),
            ["apple1/clearScreen"] = _ =>
            {
                _machine.ClearScreen();
                return [];
            }
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Apple1Machine Machine => _machine;

    /// <summary>
    ///  Launches an Apple-1 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Monitor is its dump, <c>wozmon.bin</c>, or the SDK's build of the same PROMs, by <see cref="LaunchRoms"/>'
    ///   rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_APPLE1_ROMS</c> or the cache's <c>apple1-roms</c>.
    ///   With the dumps, the cassette interface's PROM is <c>aci.bin</c> from the same folder where it is there, else
    ///   the SDK's build; with the SDK's build, it is built too. The character generator always comes from the SDK,
    ///   as no dump of the 2513 is published.
    ///  </para>
    ///  <para>
    ///   With the $E000 bank, Apple-1 BASIC is put in it as its tape would load it, unless <c>loadBasic</c> is false:
    ///   <c>basic.bin</c> from the dumps' folder where it is there, else the SDK's build. E000R then starts it.
    ///   With neither, the bank stays empty, unless <c>loadBasic</c> is true, which refuses the launch.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, its 6502 through the reset sequence and at the Monitor's first instruction.</returns>
    /// <exception cref="ArgumentException">An argument is invalid.</exception>
    internal static Apple1DebugTarget Launch(JsonObject args)
    {
        Apple1Configuration configuration = new()
        {
            RamKilobytes = args.Int("ramKilobytes") ?? 4,
            HighRam = args.Bool("highRam") ?? true,
            CassetteInterface = args.Bool("cassetteInterface") ?? true
        };

        string sdk = Apple1SdkModules.SdkDirectory(args.FullPath("sdkRoms"));
        bool loadBasic = args.Bool("loadBasic") ?? configuration.HighRam;
        (Apple1Dumps chips, string? dumps) = LaunchRoms.Choose(
            args,
            "RETROCORE_APPLE1_ROMS",
            "apple1-roms",
            folder => LaunchRoms.Load(
                () => LoadDumps(folder, configuration.CassetteInterface, loadBasic),
                $"the Monitor's dump, {MonitorDump}"),
            () => new Apple1Dumps(
                Image(Apple1SdkModules.AssembleMonitor(Path.Join(sdk, "WozMonitor.asm"))),
                Cassette: null,
                Basic: null));

        byte[] characters = Image(Apple1SdkModules.AssembleCharacterGenerator(Path.Join(sdk, "CharacterGenerator.asm")));
        byte[] cassette = !configuration.CassetteInterface
            ? []
            : chips.Cassette ?? Image(Apple1SdkModules.AssembleCassette(Path.Join(sdk, "Aci.asm")));

        Apple1Machine machine = new(configuration, new(chips.Monitor, characters, cassette));
        string basicSource = Apple1SdkModules.BasicPath(sdk);
        Assembler.AssemblyResult? basic = configuration.HighRam && SdkFiles.Exists(basicSource)
            ? Apple1SdkModules.AssembleBasic(basicSource)
            : null;

        // With neither its dump nor a source, only a launch that asks for BASIC fails for want of it.
        if (loadBasic && (chips.Basic is not null || basic is not null || args.Bool("loadBasic") is true))
        {
            LoadBasic(machine, chips.Basic, basic);
        }

        // Power-up's reset sequence takes seven cycles, after which the Monitor's first instruction is next.
        machine.Run(7);
        Apple1DebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            SdkRoms = dumps is null
        };

        target.SetBasicSymbols(basic?.Symbols);
        if (args.String("cassette") is { } tape)
        {
            if (machine.CassetteDrive is null)
            {
                throw new ArgumentException("A cassette needs the cassette interface.");
            }

            target.Insert(tape);
        }

        return target;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RAM's refresh cycles are machine ticks but not the CPU's cycles, so the two counts differ though a cycle is
    ///   a tick.
    ///  </para>
    /// </remarks>
    public override bool HasOwnMachineClock => true;

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the Monitor sets up the PIA for the program's
    ///  calls to ECHO.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.RunFor(TimeSpan.FromSeconds(seconds));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Gets whether the Monitor was built from the SDK's sources rather than loaded from its dump.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while a tape plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc/>
    public override string ThreadName => "Apple-1 CPU";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _machine.Terminal;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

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
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    /// <remarks>
    ///  The machine runs as fast as it can while a tape plays or records, unless the launch asks not to.
    /// </remarks>
    public override bool Accelerated =>
        FastCassette && _machine.CassetteDrive?.Activity is DeviceActivity.Reading or DeviceActivity.Writing;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x0300;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Apple1MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Apple1";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The $E000 bank is <see cref="Apple1BasicArea.Basic"/> while Apple-1 BASIC is in it.
    ///  </para>
    /// </remarks>
    public override Enum ReadArea(uint address) => address is >= Apple1SdkModules.BasicOrigin and < 0xF000 && BasicActive
        ? Apple1BasicArea.Basic
        : _machine.Bus.Area((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack pointer points into page one.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Apple-1 BASIC counts as ROM while it is in memory, as it does on a machine whose tape loaded it.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is Apple1MemoryArea.Monitor or Apple1MemoryArea.CassetteRom
            || (address is >= Apple1SdkModules.BasicOrigin and < 0xF000 && BasicActive);

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 0 or > ushort.MaxValue || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in the address space.");
        }

        _machine.Bus.Load((ushort)address, bytes);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string roms = Apple1SdkModules.SdkDirectory(directory);
        const int PromSize = 0x100;
        if (Part(
            "WozMonitor",
            Path.Join(roms, "WozMonitor.asm"),
            Apple1SdkModules.AssembleMonitor,
            Apple1SdkModules.MonitorOrigin,
            PromSize,
            Apple1MemoryArea.Monitor) is { } monitor)
        {
            debug.Add(new SourceMapModule(monitor, Apple1MemoryArea.Monitor));
            if (InputFirmware.Matches(this, MonitorPoll, s_poll))
            {
                _monitorInput = PiaInput("wozMonitor", MonitorPoll);
            }
        }

        if (_machine.Configuration.CassetteInterface
            && Part(
                "Aci",
                Path.Join(roms, "Aci.asm"),
                Apple1SdkModules.AssembleCassette,
                Apple1SdkModules.CassetteOrigin,
                PromSize,
                Apple1MemoryArea.CassetteRom) is { } cassette)
        {
            debug.Add(new SourceMapModule(cassette, Apple1MemoryArea.CassetteRom));
        }

        if (!_machine.Configuration.HighRam) { return; }

        string source = Apple1SdkModules.BasicPath(roms);

        // BASIC is in RAM, so without a source its names are for what is there when the session starts.
        if (Part(
            "Basic",
            source,
            Apple1SdkModules.AssembleBasic,
            Apple1SdkModules.BasicOrigin,
            Apple1SdkModules.BasicSize,
            Apple1MemoryArea.Ram) is { } basic)
        {
            debug.Add(new SourceMapModule(basic, Apple1BasicArea.Basic));

            // A source of the user's own can build another BASIC than the one in memory, which is the SDK's or a dump.
            ReadOnlySpan<byte> bytes = InputFirmware.Bytes(basic, Apple1SdkModules.BasicOrigin, Apple1SdkModules.BasicSize);
            Assembler.AssemblyResult? running = basic;
            if (SdkFiles.IsUsers(SdkFiles.Chosen(source)) && !bytes.SequenceEqual(Memory(Apple1SdkModules.BasicOrigin, bytes.Length)))
            {
                running = SdkFiles.Exists(source)
                    ? Apple1SdkModules.AssembleBasic(source)
                    : Listing("Basic", Memory(Apple1SdkModules.BasicOrigin, Apple1SdkModules.BasicSize), Apple1SdkModules.BasicOrigin);
            }

            SetBasicSymbols(running?.Symbols);
            _basicInput = PiaInput("apple1Basic", 0xE003);
        }

        // The user's source, the SDK's, or the listing of the bytes in memory. A source maps the statements that agree.
        Assembler.AssemblyResult? Part(
            string part,
            string path,
            Func<string, Assembler.AssemblyResult> assemble,
            int origin,
            int size,
            Apple1MemoryArea area)
        {
            byte[] rom = Memory(origin, size);
            RomParts parts = new(debug, Apple1SdkModules.Symbols, roms, area, Cpu, (rom, origin), second: default);
            return parts.Build(path, assemble)() ?? Listing(part, rom, origin);
        }

        Assembler.AssemblyResult? Listing(string part, byte[] rom, int origin) =>
            RomListing.Find(Apple1SdkModules.Symbols, roms, part, rom, origin, Cpu);

        // The Apple-1 has no banks, so memory has each part's own bytes.
        byte[] Memory(int origin, int size)
        {
            byte[] bytes = new byte[size];
            for (int index = 0; index < size; index++) { bytes[index] = Peek((uint)(origin + index)); }
            return bytes;
        }
    }

    /// <inheritdoc cref="IInputService.SupportsGuestInput"/>
    public override bool SupportsGuestInput => _monitorInput is not null || _basicInput is not null;

    /// <inheritdoc cref="IInputService.WaitingForInput"/>
    public override GuestInputPath? WaitingForInput()
    {
        ushort pc = (ushort)ProgramCounter;
        if (pc is not (MonitorPoll or 0xE003) || PendingKeys != 0 || (_machine.Bus.Pia.ControlA & 6) != 6)
        {
            return null;
        }

        if (!InputFirmware.Matches(this, pc, s_poll)) { return null; }
        return pc == MonitorPoll ? _monitorInput : BasicActive ? _basicInput : null;
    }

    private GuestInputPath PiaInput(string profile, ushort poll) => new(profile, "keyboardDevice",
        code => Key(code) ? InputReceipt.Pending : InputReceipt.Rejected,
        code =>
        {
            if (PendingKeys != 0) { return InputReceipt.Pending; }
            int expected = (code is >= 'a' and <= 'z' ? code - 32 : code) | 0x80;
            ProcessorCycle last = LastCycle;
            return IsInstructionBoundary
                && ProgramCounter == poll + 8
                && last.Operation == BusOperation.Read
                && last.Address == 0xD010
                && last.Value == expected
                    ? InputReceipt.Accepted
                    : InputReceipt.Unconfirmed;
        });

    /// <inheritdoc cref="IInputService.SetConsoleSink"/>
    public override bool SetConsoleSink(string name, Action<byte>? sink)
    {
        if (name != "apple1Terminal") { return false; }
        _machine.Terminal.AcceptedByte = sink;
        return true;
    }

    /// <inheritdoc cref="IInputService.SetFastIo"/>
    public override bool SetFastIo(bool enabled)
    {
        _machine.Keyboard.FastTyping = enabled;
        _machine.Terminal.FastOutput = enabled;
        return true;
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface != "visibleText") { return null; }
        Apple1Terminal terminal = _machine.Terminal;
        return new(DebugMachines.Apple1, Model: null, "terminal", Apple1Terminal.Columns, Apple1Terminal.Rows, 0,
            TerminalRows(), "apple1TerminalAscii", (terminal.CursorRow, terminal.CursorColumn));
    }

    private string[] TerminalRows()
    {
        string[] rows = new string[Apple1Terminal.Rows];
        for (int row = 0; row < rows.Length; row++) { rows[row] = _machine.Terminal.Line(row); }
        return rows;
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Apple1,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        Apple1Terminal terminal = _machine.Terminal;
        return new JsonObject
        {
            ["columns"] = Apple1Terminal.Columns,
            ["rows"] = TerminalRows().ToJsonArray(),
            ["cursor"] = new JsonObject { ["row"] = terminal.CursorRow, ["column"] = terminal.CursorColumn },
            ["video"] = VideoState(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.Monochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Terminal.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Terminal.Width, _machine.Terminal.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Apple1Configuration configuration = _machine.Configuration;
        string bank = BasicActive ? "4 KB at $E000 with BASIC" : "4 KB at $E000";
        string memory = configuration.HighRam
            ? $"{configuration.RamKilobytes} KB at $0000, {bank}"
            : $"{configuration.RamKilobytes} KB at $0000";

        return
        [
            new("model", "Apple-1", "6502 at 1.023 MHz", "The board's processor, with the Monitor at $FF00."),
            new(
                "rom",
                "ROM",
                "Woz Monitor" + (SdkRoms ? ", from the SDK's sources" : ""),
                "The launch's roms option: the Monitor's dump, wozmon.bin (romDirectory, RETROCORE_APPLE1_ROMS or the "
                    + "cache's apple1-roms), with aci.bin and basic.bin beside it where they are there, or the SDK's build."),
            new(
                "memory",
                "Memory",
                memory,
                "The launch's ramKilobytes (4, 8, 16 or 32) and highRam options; BASIC loads and runs at $E000, and loadBasic puts it there."),
            new(
                "terminal",
                "Terminal",
                "40x24, Signetics 2513",
                "The video terminal on the PIA's port B: about 60 characters a second, uppercase only."),
            new(
                "cassette",
                "Cassette interface",
                configuration.CassetteInterface ? "Apple Cassette Interface" : "none",
                "The launch's cassetteInterface option: the ACI in the expansion slot, started with C100R.",
                _machine.CassetteDrive is { } drive ? [drive.Id] : null)
        ];
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (Apple1CassetteDrive, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (Apple1CassetteDrive cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                Apple1Tape blank = new();
                string full = TapeMedia.Record(path, blank, new Apple1TapeCodec(), args.Bool("new") == true, MediaActions.Authorized(args));
                cassette.Eject();
                cassette.Record(blank, full);
                break;
            case (Apple1CassetteDrive cassette, "eject"):
                cassette.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // The dumps in a folder: the Monitor, which must be there, and the cassette interface's PROM and BASIC where they
    // are and the launch uses them, each null for the SDK's build.
    private static Apple1Dumps LoadDumps(string folder, bool cassette, bool basic) => new(
        Rom(folder, MonitorDump, Apple1Roms.MonitorSize),
        cassette ? OptionalRom(folder, CassetteDump, Apple1Roms.CassetteSize) : null,
        basic ? OptionalRom(folder, BasicDump, Apple1SdkModules.BasicSize) : null);

    // A dump that must be there, of its size.
    private static byte[] Rom(string directory, string name, int size)
    {
        byte[] rom = File.ReadAllBytes(Path.Join(directory, name));
        return rom.Length == size ? rom : throw new InvalidDataException($"{name} is {rom.Length} bytes, not {size}.");
    }

    // A dump of its size where it is there, else null.
    private static byte[]? OptionalRom(string directory, string name, int size) =>
        File.Exists(Path.Join(directory, name)) ? Rom(directory, name, size) : null;

    private static byte[] Image(Assembler.AssemblyResult result) => result.Sections[0].Bytes.ToArray();

    // retro/media: inserts, records and ejects cassettes.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        if ((args.String("device") ?? "cassette") != "cassette" || _machine.CassetteDrive is not { } drive)
        {
            throw new ArgumentException("The Apple-1's only media is the cassette interface's tape.");
        }

        // A changed recording is held back and asked about, as from retro/device. One let go of is
        // ejected or replaced through the host, which keeps it for Undo.
        JsonObject? answer = MediaActions.Device(drive, action, args, (what, with) => DeviceAction(drive, what, with));
        if (answer is null)
        {
            DeviceAction(drive, action, args);
        }
        else if (answer.String("outcome") != "discarded")
        {
            return answer;
        }

        return MediaState();
    }

    // The new tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        Apple1CassetteDrive drive = _machine.CassetteDrive
            ?? throw new InvalidOperationException("This Apple-1 has no cassette interface.");

        byte[] bytes = File.ReadAllBytes(full);
        Apple1Tape tape = Apple1Tape.FromWave(bytes);
        MediaActions.Register(tape, full, new Apple1TapeCodec(), bytes);
        drive.Eject();
        drive.Play(tape, full);
    }

    private JsonObject MediaState()
    {
        if (_machine.CassetteDrive is not { } drive) { return new JsonObject { ["cassette"] = null }; }
        JsonObject cassette = new()
        {
            ["path"] = drive.Media?.Label,
            ["recording"] = drive.Transport.Mode == TapeMode.Recording,
            ["motor"] = drive.Transport.Motor,
            ["atEnd"] = _machine.Bus.Cassette?.AtEnd ?? true
        };

        return new JsonObject { ["cassette"] = cassette };
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject VideoState() => new JsonObject
    {
        ["width"] = _machine.Terminal.Width,
        ["height"] = _machine.Terminal.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        JsonObject frame = VideoState();
        frame["pixels"] = Convert.ToBase64String(RenderVideo());
        return frame;
    }
}
