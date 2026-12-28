// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Isa;
using Retrocore.Machines.Alto;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Xerox Alto, an Alto II or an Alto I, as a debug target: the emulated instruction set that the emulator task's
///  standard microcode runs (Alto Hardware Manual, section 3.1), its registers, memory and instructions, with the
///  machine's display and keyboard.
/// </summary>
/// <remarks>
///  <para>
///   The debugger addresses memory by byte, as it does every machine's: byte 2N is word N's high byte and 2N+1 its
///   low one, so the emulator's 64K words of the normal bank are bytes 0-1FFFFh, and the I/O page, 177000B and up,
///   starts at byte 1FC00h. The registers show word addresses, as the Alto's documents and its programs use them.
///   The Disassembly view writes each word in ASM's notation, in octal (<see cref="AltoEmulatorDisassembler"/>).
///  </para>
///  <para>
///   An instruction step runs one emulated instruction, with the microinstructions of the other tasks that run within
///   it (<see cref="EmulatorStepper"/>).
///  </para>
/// </remarks>
internal sealed partial class AltoDebugTarget : MachineDebugTarget<AltoDebugTarget.EmulatorStepper>, IDebugDisassembly
{
    // The emulator's registers in the standard microcode (Alto Hardware Manual 3.1): PC is R6 and AC0-AC3 are R3-R0.
    private const int PcRegister = 6;

    // Page 0, words 0-377B, which the memory group addresses directly (3.1).
    private const int PageZeroBytes = 0x100 * 2;

    // Where a program goes by default: word 1000B, past page 0 and the words the microcode and the display use there.
    private const int ProgramStart = 0x200 * 2;

    // More than an emulated instruction takes, in cycles, with the other tasks' microinstructions within it: a BITBLT
    // of the operating system's as Bitsavers' tdisk4.dsk boots takes 1.8 million. But one that starts Mesa lasts as
    // long as Mesa runs without an interrupt or a call to the emulated instructions (IBesideProcessor's
    // RunsWithinInstruction).
    private const int LongestInstruction = 1 << 24;

    private static readonly DebugRegisters s_registers = new(AltoEmulatorIsa.Description);

    private readonly AltoMachine _machine;
    private readonly AltoCallStack _calls;
    private readonly byte[] _pixels;
    private readonly IReadOnlyList<IDebugProcessor> _processors;
    private readonly IReadOnlyList<DebugMemoryBank> _banks;
    private string _screen = DebugScreens.White;
    private bool _resetPending;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal AltoDebugTarget(AltoMachine machine)
        : base(machine)
    {
        _machine = machine;
        Mesa = new(this, AltoMachine.MesaStarts);
        _processors = [this, Mesa];
        _banks = [Mesa.Bank];
        _calls = new(machine);
        Stepper = new(machine, _calls, Mesa);
        _pixels = new byte[AltoDisplay.Width * AltoDisplay.Height * 4];
        Dictionary<string, Func<JsonObject, JsonObject>> requests = new()
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["alto/mouse"] = Mouse,
            ["alto/keyset"] = Keyset,
            ["retro/media"] = Media
        };

        // Only an Alto with the music hardware has a sound to turn off.
        if (machine.Audio is not null)
        {
            requests["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            };
        }

        Requests = requests;
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal AltoMachine Machine => _machine;

    /// <summary>
    ///  Gets the view of Mesa. An Alto without ROM1 has Mesa's microcode in the control RAM once a program puts it
    ///  there.
    /// </summary>
    internal MesaDebugProcessor Mesa { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The emulated instruction set, then <see cref="Mesa"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors => _processors;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Memory in the order of Mesa's bytes, <c>mesa</c>, with <see cref="Mesa"/>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks => _banks;

    /// <inheritdoc/>
    public override string ThreadName => "Alto emulator";

    /// <inheritdoc/>
    public override string Cpu => AltoEmulatorIsa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => AltoEmulatorIsa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => default;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   PC is the word the next instruction is fetched from, PC+1 when SKIP is set, as the emulator fetches it; the
    ///   frame's program counter is its byte address. The emulator keeps no stack, so the stack pointer is 0.
    ///  </para>
    /// </remarks>
    public override DebugFrame Frame => FrameOf(_machine);

    /// <inheritdoc/>
    public override int StackPointer => 0;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => Stepper.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The byte address of the word the emulator fetches next: R6, plus 1 when SKIP is set. Between instructions
    ///   that is the next instruction; within one, R6 is already past the instruction. Setting it sets R6 to the word
    ///   and clears SKIP.
    ///  </para>
    /// </remarks>
    public override uint ProgramCounter
    {
        get => (uint)NextWord * 2;
        set
        {
            _machine.Engine.R[PcRegister] = (ushort)(value >> 1);
            _machine.Engine.Skip = false;
        }
    }

    /// <inheritdoc/>
    public override int StackMask => 0;

    /// <inheritdoc/>
    public override int InstructionSteps => LongestInstruction;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc/>
    public override int DefaultLoadAddress => ProgramStart;

    /// <inheritdoc/>
    public override Enum ProgramArea => AltoMemoryArea.Ram;

    /// <inheritdoc/>
    public override string ContractModel => IsAltoI ? "Alto I" : "Alto II";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["AC0", "AC1", "AC2", "AC3"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Page 0", 0, PageZeroBytes);

    /// <inheritdoc/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    int IDebugDisassembly.InstructionAlignment => 2;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An instruction is a word; an odd address, the low byte of one, starts none and is written as that byte.
    ///  </para>
    /// </remarks>
    (int Size, string Text) IDebugDisassembly.Disassemble(uint address, int available)
    {
        if ((address & 1) != 0 || available < 2)
        {
            return (1, $".byte {Convert.ToString(Peek(address), 8)}");
        }

        ushort word = (ushort)((Peek(address) << 8) | Peek(address + 1));
        return (2, AltoEmulatorDisassembler.Disassemble(word));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   PC and AC0-AC3 hold word addresses, at twice their value as bytes; CARRY holds none.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Bits == 16 ? (int)(value & 0xFFFF) * 2 : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Calls are JSR, JSRII and JSRIS, which put the return address in AC3. <see cref="AltoCallStack"/> follows
    ///   them as they run; this has none, so their cycles aren't counted.
    ///  </para>
    /// </remarks>
    public override (uint Target, int Length)? CallAt(uint address) => null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">The bytes don't fit in main memory, below the I/O page.</exception>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty)
        {
            return;
        }

        int end = address + bytes.Length;
        if (address < 0 || end > AltoMemory.IoPage * 2)
        {
            throw new ArgumentException(
                $"A program goes in the Alto's main memory, bytes 0-{AltoMemory.IoPage * 2 - 1} (words 0-176777B); "
                    + $"its {bytes.Length} bytes at {address} don't fit.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            Poke((uint)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Alto,
        ["model"] = ContractModel,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc/>
    public override JsonObject ScreenState() => new()
    {
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new(
            "model",
            "Model",
            ContractModel,
            (IsAltoI ? "Xerox's Alto of 1973" : "Xerox's Alto II (1976)")
                + ": the microcoded processor at 5.88 MHz, its emulator task running the Nova-like instruction set."),
        MicrocodeRow(),
        new(
            "memory",
            "Memory",
            _machine.Memory.Extended ? "4 banks of 64K words" : "64K words",
            "16-bit words; the debugger shows them as bytes, high byte first, or low byte first in Mesa's order."),
        new("video", "Display", "606x808 bitmap", "Black on white, from the display control blocks in memory."),
        new(
            "disk",
            "Disk",
            HasModel44 ? "One Diablo Model 44 drive" : "Two Diablo Model 31 drives",
            HasModel44
                ? "A removable and a fixed 5 MB pack, .dsk images; the boot button boots the removable one's."
                : "Removable 2.5 MB packs, .dsk images; the boot button boots drive 0's.",
            [.. _machine.Disk.Drives.Select(drive => drive.Id)]),
        TridentRow(),
        EthernetRow(),
        PrinterRow(),
        MusicRow()
    ];

    private bool IsAltoI => _machine.Engine.Model == AltoModel.AltoI;

    private HardwareRow MicrocodeRow()
    {
        (string value, string detail) = _machine.Engine.Configuration switch
        {
            _ when IsAltoI => (
                "1K ROM, from the SDK's source",
                "The Alto I's ROM0 from AltoIRom0.mu, with 1K of control RAM."),
            AltoControlStoreConfiguration.TwoKRom => (
                "2K ROM, from the SDK's source",
                "ROM0 from AltoIIRom0.mu, and ROM1, the Mesa emulator, from AltoIIRom1.mu; with 1K of control RAM."),
            AltoControlStoreConfiguration.ThreeKRam => (
                "1K ROM, from the SDK's source, and 3K RAM",
                "ROM0 from AltoIIRom0.mu, with 3K of control RAM."),
            _ => (
                "1K ROM, from the SDK's source",
                "ROM0 from AltoIIRom0.mu, with 1K of control RAM."),
        };

        return new HardwareRow("microcode", "Microcode", value, detail);
    }

    private HardwareRow TridentRow() => _machine.Trident is { } trident
        ? new(
            "trident",
            "Trident disks",
            trident.Drives.Length == 1 ? "One drive" : $"{trident.Drives.Length} drives",
            "The Trident controller, for T-80 (.dsk80) and T-300 (.dsk300) packs. TFU, Xerox's utility for them, wants the "
                + "Ethernet board too.",
            [.. trident.Drives.Select(drive => drive.Id)])
        : new(
            "trident",
            "Trident disks",
            "None",
            "The launch's tridentDrives option fits the controller and its drives.");

    private HardwareRow EthernetRow() => _machine.Ethernet is { } board
        ? new(
            "ethernet",
            "Ethernet",
            $"Host {board.HostAddress} ({Convert.ToString(board.HostAddress, 8)}B)",
            "The 2.94 Mb/s Ethernet board, over UDP. The launch's ethernet option picks what its cable reaches.")
        : new(
            "ethernet",
            "Ethernet",
            "None",
            "The launch's ethernet option fits the board and picks what its cable reaches.");

    private HardwareRow PrinterRow() => _machine.Dover is { } dover
        ? new(
            "printer",
            "Printer",
            "Dover laser printer",
            "On the Orbit, the image generator that Xerox's Orbit and Spruce programs drive. Its pages are held until "
                + "Record names a PDF file.",
            [dover.Device.Id])
        : new(
            "printer",
            "Printer",
            "None",
            "The launch's doverPrinter option fits the Orbit and a Dover laser printer.");

    private HardwareRow MusicRow() => _machine.Audio is not null
        ? new(
            "music",
            "Music hardware",
            SoundMode == "off" ? "Fitted, sound off" : "Fitted",
            "The digital-to-analog converter and organ keyboard of the Smalltalk-72 music system, which plays on an "
                + "Alto I. No organ key is ever held.")
        : new(
            "music",
            "Music hardware",
            "None",
            "The launch's musicHardware option fits the converter and organ keyboard of the Smalltalk-72 music system.");

    /// <inheritdoc/>
    public override JsonNode? SoundState => _machine.Audio is null ? null : SoundMode;

    private bool HasModel44 => _machine.Disk.Model == DiabloModel.Model44;

    /// <inheritdoc/>
    public override IReadOnlyList<string> Screens => DebugScreens.WhiteMonochrome;

    /// <inheritdoc/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Display.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The video's frame is an even and an odd field, so this is their mean rate; they are two half lines apart in length.
    ///  </para>
    /// </remarks>
    public override double FramesPerSecond => 2 * base.FramesPerSecond;

    /// <inheritdoc/>
    public override (int Width, int Height) VideoSize => (AltoDisplay.Width, AltoDisplay.Height);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The boot button restarts the microcode, which sets up the boot and then starts the emulator, so the reset
    ///   stops at the first instruction boundary after it. On a disk boot (BS up), the SDK's ROM0 starts the emulator
    ///   at location 1 as the disk starts, with <c>JMP 1</c> there (<c>EmuBootLink</c>), which it runs until the disk
    ///   reads the boot record over it; the manual (section 3.3) says only that PC is then 1.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        base.Reset();
        Mesa.Forget();
        _calls.Reset();
        Stepper = new(_machine, _calls, Mesa);
        _resetPending = true;
    }

    /// <inheritdoc/>
    public override bool TakeResetStop()
    {
        if (!_resetPending || !IsInstructionBoundary)
        {
            return false;
        }

        _resetPending = false;
        return true;
    }

    // The mouse: dx and dy move it, in points of the display, right and down; pressed presses or lets go of button,
    // 0 (the default) for the left, red, 1 the middle, yellow, and 2 the right, blue.
    private JsonObject Mouse(JsonObject args)
    {
        AltoMouseButtons button = (args.Int("button") ?? 0) switch
        {
            0 => AltoMouseButtons.Red,
            1 => AltoMouseButtons.Yellow,
            2 => AltoMouseButtons.Blue,
            _ => throw new ArgumentException("button must be 0 (red, left), 1 (yellow, middle) or 2 (blue, right).")
        };

        _machine.Mouse.Move(args.Int("dx") ?? 0, args.Int("dy") ?? 0);
        if (args.Bool("pressed") is { } pressed)
        {
            _machine.Mouse.SetButtons(button, pressed);
        }

        return [];
    }

    // The keyset: presses or lets go of the key in code, 0 for the left-most to 4, or with releaseAll all of them.
    private JsonObject Keyset(JsonObject args)
    {
        if (args.Bool("releaseAll") ?? false)
        {
            for (int key = 0; key < AltoMouse.KeysetKeys; key++)
            {
                _machine.Mouse.SetKeyset(key, down: false);
            }

            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (code is < 0 or >= AltoMouse.KeysetKeys)
        {
            throw new ArgumentException("code must be 0 (the left-most key) to 4.");
        }

        _machine.Mouse.SetKeyset(code, pressed);
        return [];
    }

    /// <summary>
    ///  Gets the emulated instruction set's registers, as <see cref="Frame"/>.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The registers.</returns>
    internal static DebugFrame FrameOf(AltoMachine machine)
    {
        AltoEngine<AltoMachine> engine = machine.Engine;
        ushort word = NextWordOf(machine);
        DebugFrame frame = new() { ProgramCounter = (uint)word * 2, StackPointer = 0 };
        frame[0] = word;
        for (int accumulator = 0; accumulator < 4; accumulator++)
        {
            frame[1 + accumulator] = engine.R[3 - accumulator];
        }

        frame[5] = engine.Carry ? 1u : 0u;
        return frame;
    }

    /// <summary>
    ///  Gets the word the emulator fetches next: R6, plus 1 when SKIP is set.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The word's address.</returns>
    internal static ushort NextWordOf(AltoMachine machine) =>
        (ushort)(machine.Engine.R[PcRegister] + (machine.Engine.Skip ? 1 : 0));

    private ushort NextWord => NextWordOf(_machine);

    private JsonObject VideoObject() => new()
    {
        ["width"] = AltoDisplay.Width,
        ["height"] = AltoDisplay.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Display.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
