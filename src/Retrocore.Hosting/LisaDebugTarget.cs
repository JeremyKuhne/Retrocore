// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;
using Retrocore.Machines.Lisa;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Lisa 2: its 68000 through the MMU as the 68000's mode reads memory, the screen, the keyboard, the mouse,
///  the floppy drive (400K, or Sun Remarketing's 800K one) and the ProFile on the parallel port.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 68000's 24-bit logical addresses, translated by the MMU as the 68000's mode now does, so a
///   breakpoint at an address meets whatever that mode's context maps there. The machine starts with the power off;
///   the I/O board's COP turns it on, and the 68000 then takes its reset exception, which the launch runs to.
///  </para>
/// </remarks>
internal sealed partial class LisaDebugTarget
    : MachineDebugTarget<M68000Stepper<LisaDebugTarget.Core>>, IRecordingTarget
{
    /// <summary>
    ///  The most 68000 steps an instruction takes, with an exception it takes: a <c>MOVEM.L</c> of every register and
    ///  an exception's sequence together take fewer.
    /// </summary>
    internal const int StepsPerInstruction = 256;

    // Where the boot ROM runs once the MMU maps segment 127 to special I/O space.
    private const int BootRomOrigin = 0xFE_0000;

    private static readonly DebugRegisters s_registers = new(M68000Isa.Description);

    private readonly LisaMachine _machine;
    private (string Path, TaggedBlockDevice Medium)? _pendingProfileCreation;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.White;
    private string? _parameterMemoryPath;
    private byte[]? _savedParameterMemory;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal LisaDebugTarget(LisaMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), machine.Bus.Peek);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["lisa/mouse"] = Mouse,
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
    internal new LisaMachine Machine => _machine;

    /// <summary>
    ///  Gets whether the launch built the ROMs from the SDK's sources rather than loading the dumps.
    /// </summary>
    internal bool BuiltRoms { get; init; }

    /// <inheritdoc/>
    public override string ThreadName => "Lisa 68000";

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
    ///   address or bus error's is not one: it cuts short the instruction it faults in.
    ///  </para>
    /// </remarks>
    public override bool IsTakingInterrupt =>
        !_machine.Processor.IsInstructionBoundary
            && _machine.Processor.Sequence is M68000Sequence.Interrupt or M68000Sequence.Trace;

    /// <inheritdoc/>
    public override int InstructionSteps => StepsPerInstruction;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramService.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   The LisaTest disk's program starts there, in main memory.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x02_0000;

    /// <inheritdoc cref="IProgramService.ProgramArea"/>
    public override Enum ProgramArea => LisaMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Lisa";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } =
        ["D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7", "A0", "A1", "A2", "A3", "A4", "A5", "A6"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Exception vectors", 0x0000, 0x400);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions { get; } = [new("Exception vectors", 0x0000, 0x400, "ram")];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => M68000CallStack.CallAt(this, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramService.Load"/>
    /// <remarks>
    ///  <para>
    ///   A program loads into main memory at its physical address, past the MMU, whatever the MMU maps there now; it
    ///   runs where a segment maps that memory. In setup mode, as the 68000 leaves reset, an address with bits 14-16
    ///   clear bypasses the MMU and reads the boot ROM.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The program does not fit in main memory.</exception>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        Span<byte> ram = _machine.Bus.Ram;
        if (address < 0 || address + bytes.Length > ram.Length)
        {
            throw new ArgumentException(
                $"Program must fit in the Lisa's {ram.Length / 1024} KB of main memory; it ends at "
                    + $"${address + bytes.Length - 1:X6}.");
        }

        bytes.CopyTo(ram[address..]);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The SDK's source of the boot ROM, <c>BootRom.asm</c> in the <c>Lisa</c> folder (or in
    ///   <paramref name="directory"/> itself, when that is the source's folder), maps the running boot ROM when it
    ///   assembles to the same bytes: revision H. Another revision, or a source that no longer assembles, gets none.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string source = Path.Join(SourceFolder(directory), "BootRom.asm");
        if (!File.Exists(source)) { return; }

        AssemblyResult result = AssembleBootRom(source);
        if (result.Success && result.Sections[0].Bytes.Span.SequenceEqual(_machine.Bus.BootRom))
        {
            debug.Add(new SourceMapModule(result, LisaMemoryArea.Rom));
        }
    }

    /// <summary>
    ///  Gets the folder of the SDK's sources of the Lisa's chips.
    /// </summary>
    /// <param name="directory">
    ///  The SDK's ROM folder, which holds them in its <c>Lisa</c> folder, or their folder itself; null for the host's.
    /// </param>
    /// <returns>The folder.</returns>
    internal static string SourceFolder(string? directory)
    {
        string root = directory ?? SdkModules.RomDirectory;
        return File.Exists(Path.Join(root, "BootRom.Kernel.asm")) ? root : Path.Join(root, "Lisa");
    }

    /// <summary>
    ///  Assembles the boot ROM's source where the ROM runs, at <c>$FE0000</c>.
    /// </summary>
    /// <param name="path">The <c>BootRom.asm</c> source.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleBootRom(string path) => AssembleChip(path, BootRomOrigin, LisaBus.BootRomSize);

    /// <summary>
    ///  Assembles one of the SDK's sources of the Lisa's chips.
    /// </summary>
    /// <param name="path">The source, such as <c>VideoStateProm.asm</c>.</param>
    /// <param name="origin">Where the chip's first byte is.</param>
    /// <param name="size">The chip's size.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleChip(string path, int origin, int size)
    {
        string full = Path.GetFullPath(path);
        return SourceBuild.AssembleForMachine(
            new AssemblySource(File.ReadAllText(full), full),
            new AssemblyOptions(M68000Isa.Name, origin, size)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Lisa,
        ["model"] = "Lisa 2",
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    /// <remarks>
    ///  <para>
    ///   The Lisa's screen is all graphics, so it has no rows of text.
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

    /// <summary>
    ///  Gets the file the disk controller's RAM is kept in between sessions, or null when the launch named none.
    /// </summary>
    internal string? ParameterMemoryPath => _parameterMemoryPath;

    /// <inheritdoc/>
    public string RecordingName => "The parameter memory file";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Writes the floppy disk controller's RAM, parameter memory among it, to the launch's <c>parameterMemory</c>
    ///   file, as the battery keeps it while the Lisa is off: to a file beside it first, then over it, so a save that
    ///   fails leaves the file as it was.
    ///  </para>
    /// </remarks>
    public void SaveRecordings() => SaveParameterMemory(onlyChanged: false);

    /// <inheritdoc/>
    public void CheckpointRecordings() => SaveParameterMemory(onlyChanged: true);

    private void SaveParameterMemory(bool onlyChanged)
    {
        if (_parameterMemoryPath is not { } path) { return; }
        byte[] ram = _machine.Bus.Floppy.Ram.ToArray();
        if (onlyChanged && _savedParameterMemory is not null && ram.AsSpan().SequenceEqual(_savedParameterMemory))
        {
            return;
        }

        string temporary = $"{path}.{Environment.ProcessId}.tmp";
        try
        {
            File.WriteAllBytes(temporary, ram);
            File.Move(temporary, path, overwrite: true);
            _savedParameterMemory = ram;
        }
        finally
        {
            if (File.Exists(temporary)) { File.Delete(temporary); }
        }
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", "Lisa 2", "68000 at 5 MHz", "Apple's Lisa 2 (1984), with boot ROM revision H."),
        new(
            "rom",
            "ROMs",
            "Boot ROM 341-0175-H and 341-0176-H",
            (BuiltRoms
                ? "The SDK's build of every chip, from BootRom.asm and the other chips' sources"
                : "MAME's lisa2, lisa2fdc and lisavideo sets, from romDirectory, RETROCORE_LISA_ROMS or the cache's "
                    + "lisa-roms/extract folder")
                + (_machine.Bus.Floppy.Drive.IsDoubleSided
                    ? ", with Sun Remarketing's 341-8003-B for the 800K drive."
                    : ".")),
        new(
            "memory",
            "Memory",
            $"{_machine.Bus.RamSize / 1024} KB",
            "Main memory, which the MMU maps into each context's segments."),
        new(
            "chips",
            "Peripherals",
            "Two 6522 VIAs, a Z8530 SCC and two COP421s",
            "The I/O board's COP reads the mouse, keeps the clock and switches the power; the keyboard's scans the "
                + "keys. The SCC runs the serial ports, and a VIA the parallel port."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "speaker",
            "The launch's sound option: the keyboard VIA's CB2 tone at the volume on its PB1-PB3."),
        new(
            "disk",
            "Disk controller",
            _machine.Bus.Floppy.Drive.IsDoubleSided
                ? "6504 and Sun Remarketing's 800K Sony drive"
                : "6504 and a 400K Sony drive",
            "The floppy drive takes a DiskCopy 4.2 image, with the disks option; the floppyDrive option picks the "
                + "400K drive or the 800K one.",
            [_machine.Bus.Floppy.Drive.Id]),
        new(
            "profile",
            "ProFile",
            "On the parallel port",
            "A hard disk image, raw 532-byte blocks or DiskCopy 4.2, with the profile option; the profileSize option "
                + "makes a blank one, 5 MB or 10 MB as Apple's were, or larger.",
            [_machine.Bus.ProFile.Drive.Id]),
        new(
            "serial",
            "Serial ports",
            _machine.Bus.SerialA.FarEndReady ? "Z8530 channels A and B, to a ready device" : "Z8530 channels A and B",
            "Each port sends to a file named with Record, holding what it sends until there is one, and takes what "
                + "the host sends at its rate. The launch's serialLines option: ready (the default) asserts each "
                + "port's DCD and CTS, none neither.",
            [_machine.Bus.SerialA.Device.Id, _machine.Bus.SerialB.Device.Id]),
        new(
            "parameterMemory",
            "Parameter memory",
            _parameterMemoryPath ?? "none",
            "The launch's parameterMemory option: the file that keeps the disk controller's RAM, parameter memory "
                + "among it, between sessions, as the battery does; saved as the session ends.")
    ];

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
        _machine.Bus.Video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

    // lisa/mouse: moves the mouse by dx steps right and dy steps down, and sets its button when pressed is given.
    private JsonObject Mouse(JsonObject args)
    {
        _machine.Mouse.Move(args.Int("dx") ?? 0, args.Int("dy") ?? 0);
        if (args.Bool("pressed") is { } pressed) { _machine.Mouse.ButtonPressed = pressed; }
        return [];
    }

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _machine.Bus.Video.Width,
        ["height"] = _machine.Bus.Video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Bus.Video.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        return new JsonObject
        {
            ["width"] = _machine.Bus.Video.Width,
            ["height"] = _machine.Bus.Video.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }
}
