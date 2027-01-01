// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an Atari ST, Mega ST, STacy, STE or Mega STE: its 68000 and memory, the screen, the keyboard, the mouse and
///  joysticks, the floppy and hard disks, and the printer, serial and MIDI ports.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 68000's 24-bit addresses. Memory reads as it does in supervisor mode, so the system variables
///   below <c>$800</c> and the chips' registers show in user mode too, where the 68000 would have a bus error.
///  </para>
/// </remarks>
internal sealed partial class StDebugTarget : MachineDebugTarget<M68000Stepper<StDebugTarget.Core>>, IDmaHeldProcessor
{
    private const string VariablesSource = "SystemVariables.asm";

    private static readonly DebugRegisters s_registers = new(M68000Isa.Description);

    private readonly StMachine _machine;
    private readonly string _tos;
    private readonly StMonitor _monitor;
    private readonly StPointer _pointer;
    private readonly byte[] _pixels;
    private string _screen;
    private bool _leftButton;
    private bool _rightButton;
    private int _mouseAcross;
    private int _mouseDown;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="tos">The version of TOS in its ROM, such as <c>1.04</c>, or <c>boot</c> for the boot ROM.</param>
    /// <param name="monitor">The monitor it was given.</param>
    internal StDebugTarget(StMachine machine, string tos, StMonitor monitor)
        : base(machine)
    {
        _machine = machine;
        _tos = tos;
        _monitor = monitor;
        _pointer = new(machine, tos);
        _screen = Screens.Contains(DebugScreens.Color) ? DebugScreens.Color : DebugScreens.White;
        Stepper = new(new Core(machine), (address, _) => machine.Peek(address));

        // The view follows the keyboard's instructions from the start, for its call stack.
        Keyboard = new(
            StepMachine,
            machine.Bus.Keyboard.Processor,
            StDebugArea.Keyboard,
            "keyboard",
            "Keyboard HD6301",
            isHD6301: true);

        Processors = [this, Keyboard];
        Banks = [Keyboard.Bank];
        _pixels = new byte[machine.Bus.Shifter.Width * machine.Bus.Shifter.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["atarist/key"] = PressKey,
            ["atarist/mouse"] = Mouse,
            ["retro/joystick"] = Joystick,
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal StMachine Machine => _machine;

    /// <summary>
    ///  Gets the keyboard's processor.
    /// </summary>
    internal M6801DebugProcessor Keyboard { get; }

    /// <inheritdoc/>
    public override void RunCycles(int cycles)
    {
        Keyboard.PauseTracking();
        try
        {
            _machine.RunSteps(cycles);
            Stepper.Forget();
        }
        finally
        {
            Keyboard.ResumeTracking();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 68000, then the keyboard's HD6301.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The keyboard's address space, such as <c>keyboard:$0080</c>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The clocks of a 68000 step too long for the keyboard to be a cycle behind, such as a division's.
    ///  </para>
    /// </remarks>
    public bool RunDmaCycle() => _machine.RunDevices();

    /// <inheritdoc/>
    public override string ThreadName => "Atari ST 68000";

    /// <inheritdoc/>
    public override string Cpu => M68000Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M68000Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M68000Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter & M68000Frames.AddressMask;
        set
        {
            M68000Registers registers = _machine.Processor.Registers;
            registers.ProgramCounter = value & M68000Frames.AddressMask;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Between boundaries, the 68000 runs an interrupt's or a trace's sequence rather than an instruction. An
    ///   address error's is not one: it cuts short the instruction it faults in.
    ///  </para>
    /// </remarks>
    public override bool IsTakingInterrupt =>
        !_machine.Processor.IsInstructionBoundary
            && _machine.Processor.Sequence is M68000Sequence.Interrupt or M68000Sequence.Trace;

    /// <inheritdoc/>
    public override int InstructionSteps => LisaDebugTarget.StepsPerInstruction;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   In the memory TOS leaves for programs, above its own variables and below the screen of the smallest machine. A
    ///   program loaded there starts from the desktop, which runs in supervisor mode, so it can reach the chips, and
    ///   ends by looping or resetting, as GEMDOS didn't start it.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x01_0000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => StMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => _machine.Model.Name;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } =
        ["D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7", "A0", "A1", "A2", "A3", "A4", "A5", "A6"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("System variables", 0x0400, 0x100);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The exception vectors are the 68000's. TOS keeps its documented variables from <c>$400</c> (<em>A
    ///   Hitchhiker's Guide to the BIOS</em>, Atari, 1985, "System Variables"), and only supervisor mode reaches memory
    ///   below <c>$800</c>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("Exception vectors", 0x0000, 0x400, "ram"),
        new("System variables", 0x0400, 0x400, "ram")
    ];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => M68000CallStack.CallAt(this, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <exception cref="ArgumentException">The program does not fit in memory.</exception>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        int end = address + bytes.Length;
        if (address < 0
            || (bytes.Length != 0 && !(CanPoke((uint)address) && CanPoke((uint)(end - 1))))
            || end > _machine.Bus.MemoryController.Ram.Length)
        {
            throw new ArgumentException(
                $"Program must fit in the {_machine.Model.Name}'s {_machine.Bus.MemoryController.Ram.Length / 1024} KB "
                    + $"of RAM, above the reset vectors; it is at ${address:X6} to ${end - 1:X6}.");
        }

        for (int i = 0; i < bytes.Length; i++) { Poke((uint)(address + i), bytes[i]); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The SDK has the keyboard's program, the boot ROM and every version of TOS, whose sources also have TOS's system
    ///   variables. Where a source isn't there, a listing made from the ROM's symbol file takes its place. For another
    ///   edition of TOS than the SDK's it has only the names of the variables.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        StSdkModules.AddKeyboard(debug, directory, Keyboard);
        if (StSdkModules.AddSystem(debug, directory, _tos == BootRom ? null : _tos, _machine.Bus)) { return; }

        string source = StSdkModules.SourcePath(directory, VariablesSource);
        if (!SdkFiles.Exists(source)) { return; }

        AssemblyResult result = AssembleVariables(source);
        if (result.Success) { debug.Add(new SourceMapModule(result, area: null, equates: M68000Isa.Description)); }
    }

    /// <summary>
    ///  Assembles the SDK's equates of TOS's system variables, which give no code, so any space that holds them will
    ///  do.
    /// </summary>
    /// <param name="path">The <c>SystemVariables</c> source.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleVariables(string path) =>
        LisaDebugTarget.AssembleChip(path, origin: 0, size: 0x800);

    /// <inheritdoc/>
    public override IReadOnlyList<SystemCallSet> SystemCallSets => StTraps.Sets;

    /// <inheritdoc/>
    public override SystemCall? SystemCall(uint address)
    {
        M68000Registers registers = _machine.Processor.Registers;
        return StTraps.Find(WordAt(address), registers.A7, registers.D0, registers.D1, Peek);
    }

    /// <inheritdoc/>
    public override string? DescribeSystemCall(uint address)
    {
        M68000Registers registers = _machine.Processor.Registers;
        return SystemCall(address) is { } call
            ? StTraps.Describe(call, registers.A7, registers.D1, Peek)
            : null;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TOS's routine that the caller's trap or Line-A word calls. The stack still has the function's number.
    ///  </para>
    /// </remarks>
    public override string? SystemCallMade(in DebugFrame caller)
    {
        // M68000Frames puts D0 and D1 first.
        ushort word = WordAt(caller.ProgramCounter);
        return StTraps.Find(word, (uint)caller.StackPointer, caller[0], caller[1], Peek) is { } call
            ? call.Set.Name(call.Number) ?? $"{call.Set.Title} {call.Name}"
            : null;
    }

    /// <inheritdoc/>
    public override string? SystemCallWord(ushort word) =>
        StTraps.LineA.Name(word) is { } name ? $".dbyt ${word:X4} ; {name}" : null;

    /// <inheritdoc/>
    public override string? SystemCallAt(uint address, Func<uint, byte> peek) => StTraps.NameAt(address, peek);

    // Runs the machine by no more than a cycle of the keyboard's, or by a bus cycle of the 68000's.
    private void StepMachine()
    {
        if (!RunDmaCycle()) { StepCycle(); }
    }

    private ushort WordAt(uint address) => (ushort)((Peek(address) << 8) | Peek(address + 1));

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.AtariSt,
        ["model"] = _machine.Model.Name,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    /// <remarks>
    ///  <para>
    ///   The ST's screen is all graphics, so it has no rows of text.
    ///  </para>
    /// </remarks>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = 0,
        ["rows"] = new JsonArray(),
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        StPorts ports = _machine.Bus.Ports;
        int disks = _machine.Bus.HardDisks.Count(disk => disk.Disk is not null);
        string[] portIds =
        [
            ports.Serial.Id,
            ports.Midi.Id,
            .. _machine.Bus.Modem2 is { } modem ? (string[])[modem.Device.Id] : [],
            .. _machine.Bus.Serial2 is { } serial ? (string[])[serial.Device.Id] : []
        ];

        return
        [
            new(
                "model",
                "Model",
                _machine.Model.Name,
                "The launch's model option: st, Atari's 520ST or 1040ST, megast, the Mega ST, stacy, the portable "
                    + "STacy, ste, the 520STE or 1040STE, or megaste, the Mega STE. A 68000 at 8 MHz, or on the Mega "
                    + "STE at 16 too, with the GLUE, the memory controller, the Shifter and the DMA chip, and on all "
                    + "but the ST and STacy the blitter."),
            new(
                "rom",
                "ROM",
                _tos == BootRom ? "The first 520STs' boot ROM" : $"TOS {_tos}",
                $"The launch's tos option: {string.Join(", ", VersionsOf(_machine.Model).Keys)}, from MAME's "
                    + $"{SetOf(_machine.Model)} set in romDirectory, "
                    + "RETROCORE_ATARIST_ROMS or the cache's atarist-roms/extract folder"
                    + (_tos == BootRom
                        ? ". The boot ROM, which loads TOS from a disk, can be the SDK's build."
                        : $". TOS {_tos} can be the SDK's build.")),
            new(
                "memory",
                "Memory",
                $"{_machine.Bus.MemoryController.Ram.Length / 1024} KB",
                "RAM, which the screen is read from too. The launch's ramKilobytes option: 512 (the 520ST or 520STE), "
                    + "1024 (the 1040ST or 1040STE), 2048 or 4096, on the Mega ST the last two and on the "
                    + "STacy and Mega STE all but the first."),
            new(
                "monitor",
                "Monitor",
                (_machine.Bus.Lcd, _monitor) switch
                {
                    (not null, _) => "The LCD panel, monochrome",
                    (_, StMonitor.Monochrome) => "SM124, monochrome",
                    _ => "SC1224, color"
                },
                "The launch's monitor option: color, for 320 by 200 and 640 by 200, or monochrome, for 640 by 400, "
                    + "which is the STacy's own panel. The ST looks at which it has as it starts."),
            new(
                "chips",
                "Peripherals",
                "An MK68901, a YM2149, a WD1772, two 6850s"
                    + $"{(_machine.Bus.Clock is null ? "" : ", an RP5C15 clock")}"
                    + $"{(_machine.Bus.Lcd is null ? "" : ", a SHADOW LCD controller")}"
                    + $"{(_machine.Bus.SerialController is null ? "" : ", a Z8530")} and the keyboard's HD6301",
                "The 68901 gathers the interrupts and has the timers and the serial port; the YM2149 has the sound, "
                    + "the drive selects and the printer port; the 6850s talk to the keyboard and the MIDI ports."),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : "speaker",
                _machine.Model.IsEnhanced
                    ? "The launch's sound option: the YM2149's three channels and the sampled sound, in stereo, at the "
                        + "LMC1992's volumes."
                    : "The launch's sound option: the YM2149's three channels, through the monitor's speaker."),
            new(
                "disk",
                "Floppy drives",
                _machine.Model.IsAccelerated ? "Two, double- and high-density" : "Two, double-sided",
                "Each takes an .st, .msa, .stx, .ipf, .dmk, .imd or .hfe image of a 3½-inch disk, or a flux capture, with the disks "
                    + "option. Only the Mega STE reads high-density ones.",
                [.. _machine.Drives.Select(drive => drive.Id)]),
            new(
                "hardDisk",
                "Hard disks",
                disks == 0 ? "none" : $"{disks}",
                "The launch's hardDisks option: images of the disks' 512-byte blocks alone, by their controllers' "
                    + "numbers on the hard disk port, from 0. TOS starts one whose first block starts Atari's driver.",
                [.. _machine.Bus.HardDisks.Select(disk => disk.Id)]),
            new(
                "cartridge",
                "Cartridge",
                _machine.Bus.CartridgePort.Media is { } cartridge ? Path.GetFileName(cartridge.Label) : "none",
                "The launch's cartridge option: an image of up to 128 KB of ROM, high byte first, at $FA0000. TOS looks "
                    + "for one as it starts.",
                [CartridgeSlotIds.Cartridge]),
            LaunchPrinter.Row(ports.PrinterPort),
            new(
                "ports",
                "Serial and MIDI ports",
                _machine.Model.IsAccelerated ? "Three RS-232 and MIDI" : "RS-232 and MIDI",
                "Each sends to a file named with Record, holding what it sends until there is one.",
                portIds),
            new(
                "joysticks",
                "Joysticks",
                JoysticksText(),
                "Game controllers drive port 1, which most games read, and then port 0, the mouse's"
                    + (_machine.Bus.Controllers is null ? ". " : ", and the controller ports' joysticks 0 to 3. ")
                    + "The display's keys can drive the first two too.")
        ];
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   The STacy's monochrome monitor is its own liquid crystal panel, which has no phosphor to choose.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Screens => _monitor != StMonitor.Monochrome
        ? DebugScreens.WithColor
        : _machine.Model == StModel.Stacy ? DebugScreens.Panel : DebugScreens.WhiteMonochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        Render(scanned: true);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Shifter.Width, _machine.Bus.Shifter.Height);

    private void Render(bool scanned)
    {
        _machine.Bus.Shifter.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
    }

    // atarist/key: presses or releases a key by the scan code its firmware sends for it (StKey), or with releaseAll
    // lets go of every key. A code no key has does nothing.
    private JsonObject PressKey(JsonObject args)
    {
        StKeyboard keyboard = _machine.Bus.Keyboard;
        if (args.Bool("releaseAll") ?? false)
        {
            keyboard.ReleaseAll();
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (code is >= 0 and <= byte.MaxValue && Enum.IsDefined((StKey)code)) { keyboard.SetKey((StKey)code, pressed); }
        return [];
    }

    // atarist/mouse: moves the mouse by dx dots right and dy lines down of the picture, and with pressed sets its left
    // button, or with button 2 its right. TOS moves its pointer a dot of the screen for a step of the mouse, and the
    // picture has two for each dot across in low resolution and for each line in color; what is left of a step waits
    // for the next move. With x and y, the host's pointer's place in the picture, TOS's pointer goes there instead, while
    // it follows the mouse (StPointer).
    private JsonObject Mouse(JsonObject args)
    {
        StKeyboard keyboard = _machine.Bus.Keyboard;
        int across = _machine.Bus.Shifter.Resolution == 0 ? 2 : 1;
        int down = _monitor == StMonitor.Color ? 2 : 1;
        _mouseAcross += args.Int("dx") ?? 0;
        _mouseDown += args.Int("dy") ?? 0;
        (int Right, int Down) steps = (_mouseAcross / across, _mouseDown / down);
        _mouseAcross %= across;
        _mouseDown %= down;
        if (args.Int("x") is { } x && args.Int("y") is { } y)
        {
            (int left, int top) = _machine.Bus.Shifter.Origin;
            if (_pointer.TryAim(
                (int)Math.Floor((x - left) / (double)across),
                (int)Math.Floor((y - top) / (double)down),
                out (int Right, int Down) aimed))
            {
                steps = aimed;
            }

            _pointer.Moved(steps.Right, steps.Down);
        }

        keyboard.MoveMouse(steps.Right, steps.Down);
        if (args.Bool("pressed") is { } pressed)
        {
            switch (args.Int("button") ?? 0)
            {
                case 0:
                    _leftButton = pressed;
                    break;
                case 2:
                    _rightButton = pressed;
                    break;
                default:
                    throw new ArgumentException("button must be 0, the left, or 2, the right.");
            }

            keyboard.SetMouseButtons(_leftButton, _rightButton);
        }

        return [];
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Bus.Shifter.Width,
        ["height"] = _machine.Bus.Shifter.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        Render(scanned);
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
