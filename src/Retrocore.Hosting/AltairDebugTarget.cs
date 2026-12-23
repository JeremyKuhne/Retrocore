// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Devices;
using Retrocore.Media.Altair;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  An MITS Altair 8800 under the debugger: the 8080, RAM, and the terminal on the 88-2SIO.
/// </summary>
/// <remarks>
///  <para>
///   The Altair has no ROM, so a launch with no <c>source</c> or <c>program</c> starts at address 0 in empty RAM. Its
///   options are <c>ramKilobytes</c> (1-64, default 64), <c>switches</c> (the front panel's 16 switches, whose high 8
///   are the sense switches) and <c>baudRate</c> (the 88-2SIO's, default 9600).
///  </para>
///  <para>
///   The boot PROMs <c>proms</c> fits, DBL and MBL, are MITS's dumps or the SDK's build of the same PROMs, by
///   <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_ALTAIR_ROMS</c> or the cache's
///   <c>altair-disk</c>, holding <c>dbl.bin</c> and <c>mbl.bin</c>.
///  </para>
/// </remarks>
internal sealed partial class AltairDebugTarget
    : MachineDebugTarget<I8080Stepper<AltairDebugTarget.Core>>
{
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
            () => machine.Processor is { IsInstructionBoundary: true, IsWaiting: false },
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
    }

    /// <summary>
    ///  Builds a target from a launch configuration.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The target.</returns>
    internal static AltairDebugTarget Launch(JsonObject args)
    {
        AltairConfiguration configuration = new()
        {
            RamKilobytes = args.Int("ramKilobytes") ?? 64,
            Switches = checked((ushort)(args.Int("switches") ?? 0)),
            BaudRate = args.Int("baudRate") ?? 9600,
            Console = (args.String("console") ?? "2sio") switch
            {
                "2sio" => AltairConsole.Serial2Sio,
                "sio" => AltairConsole.Sio,
                _ => throw new ArgumentException("console must be 2sio or sio.")
            },
            CassetteInterface = args.Bool("cassetteInterface") ?? true,
            UpperCase = args.Bool("upperCase") ?? false
        };

        // The 88-DCDD, with four drives, is fitted when the launch gives disks or asks for it.
        string?[] disks = args.ImagePaths("disks", "cpm.dsk");
        bool controller = args.Bool("diskController") ?? disks.Length > 0;
        if (!controller && disks.Length > 0)
        {
            throw new ArgumentException("Disks need the 88-DCDD (diskController).");
        }

        if (disks.Length > DiskDrives)
        {
            throw new ArgumentException($"The 88-DCDD has {DiskDrives} drives here.");
        }

        configuration.DiskDrives = controller ? DiskDrives : 0;

        string? sdkRoms = args.FullPath("sdkRoms");
        (AltairRoms proms, bool sdkProms) = Proms(args, controller, sdkRoms);
        AltairMachine machine = new(configuration, proms);
        AltairDebugTarget target = new(machine)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            SdkProms = sdkProms
        };

        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } path) { InsertDisk(target.Drives[drive], path); }
        }

        // With DBL, the machine starts as an operator boots it, from the PROM at $FF00, which waits for a disk in drive 0.
        if (!machine.Roms.Dbl.IsEmpty)
        {
            I8080Registers registers = machine.Processor.Registers;
            registers.PC = AltairBus.DblAddress;
            machine.Processor.Registers = registers;
        }

        if (args.String("cassette") is { } tape)
        {
            if (target._machine.Bus.Cassette is null)
            {
                throw new ArgumentException("A cassette needs the 88-ACR cassette interface.");
            }

            target.Insert(tape);
        }

        return target;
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
        ulong begin = _machine.Processor.CycleCount;
        ulong end = begin + (ulong)(seconds * AltairTiming.ClockHertz);
        while (!AtPrompt())
        {
            if (_machine.Processor.CycleCount >= end)
            {
                throw new TimeoutException(
                    $"CP/M did not show its prompt within {seconds} seconds to type {command}; is a system disk in drive 0?");
            }

            _machine.Run(AltairTiming.ClockHertz / 50);
            pace?.Invoke((long)(_machine.Processor.CycleCount - begin));
        }

        foreach (char character in command) { _machine.Terminal.Type((byte)character); }
        _machine.Terminal.Type(13);
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    // Whether the terminal's last line with text on it is CP/M's prompt, A> and nothing after it.
    private bool AtPrompt()
    {
        for (int row = AltairTerminal.Rows - 1; row >= 0; row--)
        {
            string line = _machine.Terminal.Line(row).TrimEnd();
            if (line.Length != 0) { return line == "A>"; }
        }

        return false;
    }

    /// <summary>
    ///  The 88-DCDD's drives, when it is there.
    /// </summary>
    internal const int DiskDrives = 4;

    /// <summary>
    ///  Gets the 88-DCDD's drives, or none without it.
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
    internal AltairDiskDrive? ActiveDisk => _machine.Bus.Disk is { IsBusy: true } disk ? disk.Selected : null;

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
        while (cycles > 0)
        {
            int batch = _panel.Batch(cycles);
            base.RunCycles(batch);
            _panel.Ran(batch);
            cycles -= batch;
        }
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.Monochrome;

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
    public override (uint Target, int Length)? CallAt(uint address)
    {
        byte opcode = Peek(address);
        return I8080CallStack.CallLength(opcode, is8085: false) switch
        {
            3 => ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3),
            1 => ((ushort)(opcode & 0x38), 1),
            _ => null
        };
    }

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

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  DBL's loader runs in RAM at $2C00 once it has copied itself there, which has no source map; the PROM's copy
    ///  loop and all of MBL map to their sources. A PROM maps to its source only when the source assembles to its
    ///  bytes, as MITS's dumps do, so other dumps get no map.
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string folder = directory ?? AltairSdkModules.RomDirectory;
        AltairRoms roms = _machine.Roms;
        string dbl = Path.Join(folder, AltairSdkModules.DblSource);
        string mbl = Path.Join(folder, AltairSdkModules.MblSource);
        AddModule(debug, dbl, roms.Dbl, AltairSdkModules.AssembleDbl, AltairMemoryArea.Dbl);
        AddModule(debug, mbl, roms.Mbl, AltairSdkModules.AssembleMbl, AltairMemoryArea.Mbl);
    }

    // A fitted PROM's source, mapped when the source assembles to its bytes.
    private static void AddModule(
        DebugInfo debug,
        string source,
        ReadOnlyMemory<byte> prom,
        Func<string, Assembler.AssemblyResult> assemble,
        AltairMemoryArea area)
    {
        if (prom.IsEmpty || !File.Exists(source)) { return; }
        Assembler.AssemblyResult assembly = assemble(source);
        if (assembly.Sections[0].Bytes.Span.SequenceEqual(prom.Span))
        {
            debug.Add(new SourceMapModule(assembly, area));
        }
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
        DebugScreens.Show(_pixels, _screen);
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
                "MITS's S-100 computer; it has no ROM, so it starts at $0000 in RAM, or at DBL's $FF00 to boot a disk."),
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
                "disk",
                "88-DCDD",
                _machine.Bus.Disk is { } disk ? $"Floppy controller at ports $08-$0A, {disk.Drives.Count} 8-inch drives" : "none",
                "The launch's diskController option and disks: Pertec FD-400 drives for SIMH .dsk images, 77 tracks of 32 "
                    + "137-byte sectors.",
                Drives.Count > 0 ? [.. Drives.Select(drive => drive.Id)] : null),
            new(
                "proms",
                "Boot PROMs",
                PromsValue(),
                "The launch's proms option: DBL boots drive 0 from $FF00, MBL loads a tape from $FE00; MITS's dumps "
                    + "(romDirectory, RETROCORE_ALTAIR_ROMS or the cache's altair-disk), or built from the SDK's sources, "
                    + "as roms chooses."),
            new(
                "terminal",
                "Terminal",
                configuration.UpperCase ? "80x24, ADM-3A controls, caps lock" : "80x24, ADM-3A controls",
                "A glass teletype: ^H ^J ^K ^L move the cursor, ^Z clears, ESC = row column places it."),
            new(
                "panel",
                "Front panel",
                $"Switches ${_machine.FrontPanel.Switches:X4}",
                "The launch's switches option; IN $FF reads the high 8, the sense switches.")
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
            case (AltairCassette, "insert"):
                Insert(path ?? throw new ArgumentException("path is required."));
                break;
            case (AltairCassette cassette, "record"):
                // The recording's file is written blank first, so a bad path leaves the tape in the recorder.
                AltairTape blank = new();
                string full = TapeMedia.Record(path, blank, new AltairTapeCodec(), args.Bool("new") == true, MediaActions.Authorized(args));
                cassette.Eject();
                cassette.Record(blank, full);
                break;
            case (AltairCassette cassette, "eject"):
                cassette.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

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

    // retro/media: the 88-ACR's cassette (device cassette), and the 88-DCDD's disks, by device disk0-disk3 or by
    // device disk with drive 0-3.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string id = args.String("device") ?? "cassette";
        if (id == "disk") { id = $"disk{args.Int("drive") ?? 0}"; }
        IDevice device = id == "cassette"
            ? _machine.Bus.Cassette ?? throw new ArgumentException("This Altair has no 88-ACR.")
            : Drives.FirstOrDefault(drive => drive.Id == id)
                ?? throw new ArgumentException("device must be cassette, or a drive of the 88-DCDD, such as disk0.");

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

    // The PROMs a launch fits: its proms option, or DBL with the 88-DCDD and none without. They are MITS's dumps or
    // the SDK's build by LaunchRoms' rule, built from the SDK's sources or from sdkRoms, the folder AddSdkModules maps
    // them from too; with none fitted there is nothing to load. True when the SDK built them.
    private static (AltairRoms Roms, bool Sdk) Proms(JsonObject args, bool controller, string? directory)
    {
        string[] proms = args["proms"] switch
        {
            null => controller ? ["dbl"] : [],
            JsonArray list => [.. list.Select(entry => entry is JsonValue value && value.TryGetValue(out string? name)
                ? name
                : throw new ArgumentException("proms lists dbl and mbl."))],
            _ => throw new ArgumentException("proms lists dbl and mbl.")
        };

        if (proms.Any(prom => prom is not ("dbl" or "mbl")))
        {
            throw new ArgumentException("proms lists dbl and mbl.");
        }

        bool dbl = proms.Contains("dbl");
        bool mbl = proms.Contains("mbl");
        if (proms.Length == 0)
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
                () => new AltairRoms
                {
                    Dbl = dbl ? Prom(folder, DblDump) : null,
                    Mbl = mbl ? Prom(folder, MblDump) : null
                },
                $"MITS's PROMs as {(dbl && mbl ? $"{DblDump} and {MblDump}" : dbl ? DblDump : MblDump)}"),
            () => AltairSdkModules.Build(directory, dbl, mbl));

        return (roms, dumps is null);
    }

    // A PROM's dump, which must be the whole PROM: AltairRoms takes an empty one as no PROM at all.
    private static byte[] Prom(string folder, string name)
    {
        byte[] bytes = File.ReadAllBytes(Path.Join(folder, name));
        return bytes.Length == AltairRoms.PromSize
            ? bytes
            : throw new InvalidDataException($"{name} is {bytes.Length} bytes, not {AltairRoms.PromSize}.");
    }

    /// <summary>
    ///  The variable naming the folder of the PROMs' dumps when the launch gives no <c>romDirectory</c>.
    /// </summary>
    internal const string RomVariable = "RETROCORE_ALTAIR_ROMS";

    /// <summary>
    ///  DBL's dump, from deramp.com's <c>DBL.HEX</c>.
    /// </summary>
    internal const string DblDump = "dbl.bin";

    /// <summary>
    ///  MBL's dump, from deramp.com's <c>MBL.HEX</c>.
    /// </summary>
    internal const string MblDump = "mbl.bin";

    private string PromsValue()
    {
        List<string> fitted = [];
        if (!_machine.Roms.Dbl.IsEmpty) { fitted.Add("DBL at $FF00"); }
        if (!_machine.Roms.Mbl.IsEmpty) { fitted.Add("MBL at $FE00"); }
        return fitted.Count == 0 ? "none" : string.Join(", ", fitted) + (SdkProms ? ", from the SDK's sources" : "");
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

    // The new tape is read before the one in the recorder comes out, so a file that cannot be read leaves it in.
    private void Insert(string path)
    {
        string full = Path.GetFullPath(path);
        AltairCassette drive = _machine.Bus.Cassette
            ?? throw new InvalidOperationException("This Altair has no 88-ACR.");

        byte[] bytes = File.ReadAllBytes(full);
        AltairTape tape = new(bytes);
        MediaActions.Register(tape, full, new AltairTapeCodec(), bytes);
        drive.Eject();
        drive.Play(tape, full);
    }

    private JsonObject MediaState()
    {
        JsonArray disks = Drives.Select(drive => (JsonNode)new JsonObject
        {
            ["drive"] = drive.Number,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["writeProtected"] = drive.Disk?.IsWriteProtected ?? false,
            ["cylinder"] = drive.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray();

        if (_machine.Bus.Cassette is not { } tape) { return new JsonObject { ["cassette"] = null, ["disks"] = disks }; }
        JsonObject cassette = new()
        {
            ["path"] = tape.Media?.Label,
            ["recording"] = tape.Transport.Mode == TapeMode.Recording,
            ["motor"] = tape.Transport.Motor,
            ["atEnd"] = tape.AtEnd
        };

        return new JsonObject { ["cassette"] = cassette, ["disks"] = disks };
    }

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
