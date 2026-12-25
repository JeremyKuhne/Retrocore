// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an IBM PC: its 8088, memory and ports, screen, diskettes and speaker.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 8088's 20-bit ones, a segment times 16 plus an offset. The program counter is <c>CS:IP</c>'s, and
///   the stack pointer is <c>SP</c> alone, an offset in the stack segment.
///  </para>
/// </remarks>
internal sealed partial class PcDebugTarget : MachineDebugTarget<I8086Stepper<PcDebugTarget.Core>>, ISegmentedProgramLoader
{
    // Where a program loads unless the launch or the source says.
    private const int DefaultAddress = 0x1_0000;

    private const int BasicAddress = 0xF_6000;

    // The longest instruction is a repeated one of CX elements, each of two words at the most: REP CMPSW's 30 clocks and
    // the waits of its four bytes of bus cycles, which are long in a display adapter's memory, with DMA between them.
    private const int LongestInstruction = 0xFFFF * 256;

    private static readonly DebugRegisters s_registers = new(I8086Isa.Description);

    private readonly PcMachine _machine;
    private readonly byte[] _pixels;
    private readonly bool _hasBasic;
    private string _screen;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal PcDebugTarget(PcMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _hasBasic = machine.Bus.AreaAt(BasicAddress) == PcMemoryArea.Rom;
        _pixels = new byte[machine.Video.Width * machine.Video.Height * 4];
        Screens = machine.Ega switch
        {
            null => DebugScreens.WithComposite,
            { Monitor: EgaMonitor.Monochrome } => DebugScreens.Monochrome,
            _ => DebugScreens.WithColor
        };

        _screen = Screens[0];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["ibmpc/key"] = PressKey,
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
    internal PcMachine Machine => _machine;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the diskette controller is busy.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc/>
    public override string ThreadName => "IBM PC 8088";

    /// <inheritdoc/>
    public override string Cpu => I8086Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8086Isa.InstructionSet;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => I8086Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public override int StackMask => ushort.MaxValue;

    /// <inheritdoc/>
    public override int InstructionSteps => LongestInstruction;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new address keeps the code segment when its 64K holds the address, and otherwise gets the segment of the 64K
    ///   it is in.
    ///  </para>
    /// </remarks>
    public override uint ProgramCounter
    {
        get
        {
            I8086Registers registers = _machine.Processor.Registers;
            return I8086Frames.Address(registers.CS, registers.IP);
        }
        set
        {
            I8086Registers registers = _machine.Processor.Registers;
            _machine.Processor.Registers = I8086Frames.MovedTo(registers, value);
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while the diskette controller is busy, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => FastDisk && _machine.Bus.Diskettes.Drives.IsBusy;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => DefaultAddress;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => PcMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => ModelName;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } =
        ["AX", "BX", "CX", "DX", "SI", "DI", "BP", "DS", "ES"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("BIOS data", 0x0400, 0x100);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("Interrupt vectors", 0x0_0000, 0x400, "ram"),
        new("BIOS data", 0x0_0400, 0x100, "ram"),
        .. _machine.Ega is null
            ? (ReadOnlySpan<DebugRegion>)[new("CGA memory", (int)Cga.MemoryAddress, Cga.MemorySize, "ram")]
            :
            [
                new("EGA memory", 0xA_0000, 0x2_0000, "ram"),
                new("EGA BIOS", (int)Ega.BiosAddress, PcRoms.EgaBiosSize, "rom")
            ],
        .. _hasBasic
            ? (ReadOnlySpan<DebugRegion>)[new("Cassette BASIC", BasicAddress, PcRoms.BasicSize, "rom")]
            : [],
        new("BIOS", 0xF_E000, PcRoms.BiosSize, "rom")
    ];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        I8086Frames.PointsTo(_machine.Processor.Registers, register.Name, (ushort)value);

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        I8086CallStack.CallAt(this, I8086Frames.MovedTo(_machine.Processor.Registers, address).CS, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        int size = _machine.Bus.Ram.Length;
        if (address < 0 || end > size)
        {
            throw new ArgumentException(
                $"A program must fit in the {size / 1024} KB of RAM; it is at ${address:X5}-${end - 1:X5}.");
        }

        for (int index = 0; index < bytes.Length; index++) { Poke((uint)(address + index), bytes[index]); }
    }

    /// <summary>
    ///  Gets drive A, which the BIOS boots, or <see langword="null"/> in a machine without drives.
    /// </summary>
    internal FloppyDrive? BootDrive => _machine.Bus.Diskettes.Slots is [var first, ..] ? first : null;

    /// <inheritdoc/>
    public ushort CodeSegment => _machine.Processor.Registers.CS;

    /// <inheritdoc/>
    public void Settle()
    {
        I8086ProgramStart.Settle(new Core(_machine), _machine.Bus.Interrupts);
        Stepper.Forget();
    }

    /// <inheritdoc/>
    public void Enter(ushort segment, ushort entry)
    {
        _machine.Processor.Registers = I8086ProgramStart.Registers(_machine.Bus.Ram.Length / 1024, segment, entry);
        Stepper.Forget();
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The SDK has no source for IBM's ROMs.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.IbmPc,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", "IBM PC", "8088 at 4.77 MHz", "IBM's Personal Computer, the 5150 (1981)."),
        new(
            "rom",
            "ROM",
            _hasBasic ? "BIOS 10/27/82 and Cassette BASIC" : "BIOS 10/27/82",
            "MAME's dumps from romDirectory, RETROCORE_IBMPC_ROMS or the cache's ibmpc-roms/extract folder."),
        new(
            "memory",
            "Memory",
            $"{_machine.Bus.Ram.Length / 1024} KB of RAM",
            "On the system board and cards. The launch's ramKilobytes option: 16, 32, 48, or 64 to 640 in steps of 32."),
        .. _machine.Bus.Diskettes.Slots.Select(drive => new HardwareRow(
            $"drive{drive.Drive}",
            drive.Info.Name,
            Path.GetFileName(drive.Media?.Label) ?? "empty",
            $"{drive.Info.Description}. The launch's floppyDrives option says how many there are.",
            [drive.Id])),
        _machine.Ega is { } ega
            ? new(
                "video",
                "Video",
                $"Enhanced Graphics Adapter, {ega.Memory.PlaneSize * 4 / 1024} KB, {MonitorText(ega.Monitor)}",
                "Text, and 640×350 with 16 colors of 64 on the 5154, or 4 with 64 KB. The launch's displayAdapter, egaKilobytes and monitor "
                    + "options.")
            : new(
                "video",
                "Video",
                "Color/Graphics Monitor Adapter",
                "Text, 320×200 with 4 colors and 640×200 with 2. The screen menu's composite monitor and television show "
                    + "its composite output. The launch's displayAdapter option: cga or ega."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "speaker",
            "The timer's tones and what a program sends to port 61h; the launch's sound option: speaker or off.")
    ];

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   The characters of the text modes, from the page the adapter shows; the ones that aren't ASCII are spaces. The
    ///   graphics modes have no text.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory") || TextPage() is not { } page) { return null; }
        string[] rows = new string[page.Rows];
        char[] text = new char[page.Columns];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < text.Length; column++)
            {
                int address = (page.Start + (row * page.Pitch) + column) * 2;
                byte code = _machine.Bus.Peek(page.Window + (uint)(address & (page.WindowSize - 1)));
                text[column] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
            }

            rows[row] = new(text);
        }

        return new(
            DebugMachines.IbmPc,
            ModelName,
            page.IsShown ? "text" : "blank",
            page.Columns,
            rows.Length,
            0,
            page.IsShown || surface == "textMemory" ? rows : [],
            "ascii");
    }

    // The page of text the adapter shows, as the processor sees it, or null in a graphics mode.
    private (uint Window, int WindowSize, int Start, int Pitch, int Columns, int Rows, bool IsShown)? TextPage()
    {
        if (_machine.Ega is { } ega)
        {
            // The graphics controllers' miscellaneous register: graphics in bit 0, and the window in bits 2 and 3.
            int window = ega.Memory.Graphics[6];
            ReadOnlySpan<byte> crtc = ega.Crtc.Registers;
            int height = (crtc[0x09] & 0x1F) + 1;
            int lines = (((crtc[0x07] & 0x02) << 7) | crtc[0x12]) + 1;
            return (window & 1) != 0 || (window & 8) == 0
                ? null
                : ((window & 4) != 0 ? 0xB_8000u : 0xB_0000u,
                    0x8000,
                    (crtc[0x0C] << 8) | crtc[0x0D],
                    crtc[0x13] * 2,
                    crtc[0x01] + 1,
                    lines / height,
                    ega.IsPictureOn);
        }

        // The mode register's bits: 80 columns, graphics, and the picture on.
        if (_machine.Cga is not { } cga || (cga.Mode & 0x02) != 0) { return null; }
        int columns = (cga.Mode & 0x01) != 0 ? 80 : 40;
        return (Cga.MemoryAddress, Cga.MemorySize, cga.Crtc.StartAddress, columns, columns, 25, (cga.Mode & 0x08) != 0);
    }

    // ibmpc/key: presses or releases a key by the scan code it sends (PcKey), or with releaseAll lets go of every key. A
    // code no key has does nothing.
    private JsonObject PressKey(JsonObject args)
    {
        PcKeyboard keyboard = _machine.Bus.Keyboard;
        if (args.Bool("releaseAll") ?? false)
        {
            keyboard.ReleaseAll();
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (code is >= 0 and <= byte.MaxValue && Enum.IsDefined((PcKey)code)) { keyboard.SetKey((PcKey)code, pressed); }
        return [];
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   The color/graphics adapter's color monitor is IBM's 5153, on the RGB output.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Screens { get; }

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set
        {
            _screen = DebugScreens.Require(value, Screens);
            if (_machine.Cga is { } cga)
            {
                cga.Monitor = _screen switch
                {
                    DebugScreens.Composite => CgaMonitor.Composite,
                    DebugScreens.Television => CgaMonitor.Television,
                    _ => CgaMonitor.Rgb
                };
            }
        }
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        Render(scanned: true);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Video.Width, _machine.Video.Height);

    /// <inheritdoc cref="IDisplay.ScanLines"/>
    public override int ScanLines => _machine.Ega?.ScanLines ?? _machine.Video.Height / 2;

    private string ModelName => _machine.Ega is null ? "IBM PC" : "IBM PC with EGA";

    private static string MonitorText(EgaMonitor monitor) => monitor switch
    {
        EgaMonitor.Enhanced => "5154 enhanced color display",
        EgaMonitor.Color => "5153 color display",
        _ => "5151 monochrome display"
    };

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Video.Width,
        ["height"] = _machine.Video.Height,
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

    private void Render(bool scanned)
    {
        _machine.Video.Render(_pixels, scanned);
        if (_machine.Ega is { Monitor: EgaMonitor.Monochrome })
        {
            // The 5151's picture is green alone, and its brightness is what another phosphor shows.
            for (int index = 0; index < _pixels.Length; index += 4)
            {
                _pixels[index] = _pixels[index + 1];
                _pixels[index + 2] = _pixels[index + 1];
            }
        }

        DebugScreens.Show(_pixels, _screen);
    }
}
