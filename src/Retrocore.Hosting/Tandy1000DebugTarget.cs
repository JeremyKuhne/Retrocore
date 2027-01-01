// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Tandy 1000 or 1000 SX: its 8088, memory and ports, screen, floppy disks, sound, joysticks, printer and
///  serial port, and a VGA in a slot of the SX.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 8088's 20-bit ones, a segment times 16 plus an offset. The program counter is <c>CS:IP</c>'s, and
///   the stack pointer is <c>SP</c> alone, an offset in the stack segment.
///  </para>
/// </remarks>
internal sealed partial class Tandy1000DebugTarget
    : MachineDebugTarget<I8086Stepper<Tandy1000DebugTarget.Core>>, IControllerTarget, ISegmentedProgramLoader
{
    // Where the BIOS is, at the end of its space, and the hard disk card's.
    private const uint BiosAddress = 0xF_C000;
    private const uint HardDiskAddress = 0xC_8000;

    // The mode register's bits: 80 columns, graphics, and the video enabled.
    private const int WideBit = 0x01;
    private const int GraphicsBit = 0x02;
    private const int EnabledBit = 0x08;

    // Where a program loads unless the launch or the source says.
    private const int DefaultAddress = 0x1_0000;

    // The longest instruction is a repeated one of CX elements, each of two words at the most: REP CMPSW's 30 clocks and
    // the wait states of its four bytes of bus cycles, with DMA between them.
    private const int LongestInstruction = 0xFFFF * 128;

    private static readonly DebugRegisters s_registers = new(I8086Isa.Description);

    private readonly Tandy1000Machine _machine;
    private readonly Vga? _vga;
    private readonly JoystickPorts _joysticks;
    private readonly JoystickPosition[] _sticks = [JoystickPosition.Centered, JoystickPosition.Centered];
    private byte[] _pixels;
    private string _screen;
    private int _loaded = DefaultAddress;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Tandy1000DebugTarget(Tandy1000Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _vga = machine.Vga;
        (int width, int height) = VideoSize;
        _pixels = new byte[width * height * 4];
        Screens = _vga is { } card ? VgaView.Screens(card) : DebugScreens.WithComposite;
        _screen = Screens[0];
        _joysticks = new(count: 2, first: 1, SetJoystick);
        Dictionary<string, Func<JsonObject, JsonObject>> requests = new()
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/joystick"] = args => _joysticks.Request(args),
            ["tandy1000/key"] = PressKey,
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };

        if (machine.Bus.Serial?.Mouse is { } wired)
        {
            PcMouse mouse = new(wired);
            requests["tandy1000/mouse"] = args =>
            {
                ((int Steps, int Dots) across, (int Steps, int Lines) down) = MouseSteps();
                return mouse.Request(args, across, down);
            };
        }

        Requests = requests;
        Regions =
        [
            new("Interrupt vectors", 0x0_0000, 0x400, "ram"),
            new("BIOS data", 0x0_0400, 0x100, "ram"),
            new("Video window", 0xB_8000, 0x8000, "ram"),
            .. machine.Bus.FixedDisks is null
                ? (DebugRegion[])[]
                : [new("Hard disk card ROM", (int)HardDiskAddress, XtFixedDiskAdapter.RomSize, "rom")],
            .. _vga is null ? [] : VgaView.Regions,
            new("BIOS ROM", 0xF_0000, Tandy1000Roms.BiosSpace, "rom")
        ];
    }

    // The mouse's steps for some of the picture's dots and lines. A row of text is 8 of the driver's lines. The BIOS gives it
    // 8 or 9 scan lines, and each is two of the picture's.
    private ((int Steps, int Dots) Across, (int Steps, int Lines) Down) MouseSteps()
    {
        if (_vga is { } vga) { return VgaView.MouseSteps(vga); }
        Tandy1000Video video = _machine.Bus.Video;
        return (
            (1, 1),
            (video.Mode & GraphicsBit) != 0 ? (1, 1) : (16, 2 * ((video.Crtc.Registers[0x09] & 0x1F) + 1)));
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Tandy1000Machine Machine => _machine;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while a disk controller is busy.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    public override string ThreadName => "Tandy 1000 8088";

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
    ///   The video's rate is the same at either of the SX's speeds.
    ///  </para>
    /// </remarks>
    public override double FramesPerSecond => _vga is null
        ? MachineHertz / (double)Tandy1000Video.DotsPerFrame
        : base.FramesPerSecond;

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
    ///   The machine runs as fast as it can while a disk controller is busy, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        FastDisk && (_machine.Bus.Floppy.IsBusy || _machine.Bus.FixedDisks is { IsBusy: true });

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => DefaultAddress;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    /// <remarks>
    ///  <para>
    ///   A program can be in the RAM that the video shares, which is all that a 1000 without a memory board has.
    ///  </para>
    /// </remarks>
    public override Enum ProgramArea => _machine.Bus.AreaAt((uint)_loaded) is Tandy1000MemoryArea.SharedRam
        ? Tandy1000MemoryArea.SharedRam
        : Tandy1000MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => ModelName;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } =
        ["AX", "BX", "CX", "DX", "SI", "DI", "BP", "DS", "ES"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("BIOS data", 0x0400, 0x100);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions { get; }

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
        int size = _machine.Bus.Ram.Length + Tandy1000Bus.SharedSize;
        if (address < 0 || end > size)
        {
            throw new ArgumentException(
                $"A program must fit in the {size / 1024} KB of RAM; it is at ${address:X5}-${end - 1:X5}.");
        }

        for (int index = 0; index < bytes.Length; index++) { Poke((uint)(address + index), bytes[index]); }
        _loaded = address;
    }

    /// <summary>
    ///  Gets drive A, which the BIOS boots, or <see langword="null"/> in a machine without drives.
    /// </summary>
    internal FloppyDrive? BootDrive => _machine.Drives is [var first, ..] ? first : null;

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
        // The BIOS keeps the last 16K for the screen, unless a color display card has its own.
        int screen = _vga is { Monitor: VgaMonitor.Color } ? 0 : 16;
        int kilobytes = ((_machine.Bus.Ram.Length + Tandy1000Bus.SharedSize) / 1024) - screen;
        _machine.Processor.Registers = I8086ProgramStart.Registers(kilobytes, segment, entry);
        Stepper.Forget();
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The BIOS's source, whichever of its two versions the machine runs, the hard disk card's and the VGA's.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        Tandy1000SdkModules.Add(debug, directory, Read(BiosAddress, Tandy1000SdkModules.BiosSize));
        if (_vga is not null)
        {
            PcSdkModules.AddVga(
                debug,
                directory,
                Read(Vga.BiosAddress, PcRoms.VgaBiosSize),
                Tandy1000MemoryArea.DisplayCardRom);
        }

        if (_machine.Bus.FixedDisks is null) { return; }
        PcSdkModules.AddHardDisk(
            debug,
            directory,
            Read(HardDiskAddress, XtFixedDiskAdapter.RomSize),
            Tandy1000MemoryArea.AdapterRom);

        byte[] Read(uint address, int size)
        {
            byte[] bytes = new byte[size];
            for (int index = 0; index < size; index++) { bytes[index] = Peek(address + (uint)index); }
            return bytes;
        }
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
        ["machine"] = DebugMachines.Tandy1000,
        ["model"] = ModelName,
        ["mouse"] = _machine.Bus.Serial?.Mouse is not null,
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
        new(
            "model",
            ModelName,
            IsSx ? "8088-2 at 7.16 or 4.77 MHz" : "8088 at 4.77 MHz",
            IsSx
                ? "Tandy's 1000 SX (1986); a program chooses its speed, now "
                    + (_machine.Bus.DotsPerClock == 2 ? "7.16 MHz." : "4.77 MHz.")
                : "Tandy's 1000 (1984)."),
        new(
            "rom",
            "ROM",
            IsSx ? "BIOS 01.02.00" : "BIOS 01.01.00",
            "MAME's dumps from romDirectory, RETROCORE_TANDY1000_ROMS or the cache's tandy1000-roms/extract folder, or the "
                + "SDK's build of the same BIOS."),
        new(
            "memory",
            "Memory",
            $"{(_machine.Bus.Ram.Length + Tandy1000Bus.SharedSize) / 1024} KB of RAM",
            "The last 128 KB is the video's too. The launch's ramKilobytes option: 128 to 640."
                + (_machine.Bus.Dma is null ? " With 128 KB, the 1000 has no DMA controller." : "")),
        .. _machine.Drives.Select(drive => new HardwareRow(
            $"drive{drive.Drive}",
            drive.Info.Name,
            Path.GetFileName(drive.Media?.Label) ?? "empty",
            $"{drive.Info.Description}. The launch's floppyDrives option chooses the drives: 360 or 720 each.",
            [drive.Id])),
        .. HardDiskRows,
        LaunchPrinter.Row(_machine.Bus.PrinterPort),
        .. _machine.Bus.Serial is { } serial
            ? (HardwareRow[])[PcLaunch.SerialRow(serial, "Tandy's RS-232 board at port 3F8h")]
            : [],
        _vga is { } vga
            ? VgaView.Row(vga)
            : new(
                "video",
                "Video",
                "CGA modes and Tandy's 16-color ones",
                "160×200 and 320×200 with 16 colors and 640×200 with 4, from the RAM the CPU shares with it."
                    + (IsSx ? " The launch's displayAdapter option: tandy or vga." : "")),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "SN76489-type generator and speaker",
            "Three tones and noise, and the timer's beeps; the launch's sound option: speaker or off."),
        .. _machine.Bus.AdLib is { } card ? (HardwareRow[])[PcLaunch.SoundCardRow(card)] : [],
        .. _machine.Bus.Midi is { } midi ? (HardwareRow[])[PcLaunch.MidiCardRow(midi, MidiOut)] : [],
        new(
            "joysticks",
            "Joysticks",
            $"{_joysticks.ControllersText}; right {Held(0)}, left {Held(1)}",
            "The first game controller is the right joystick and the second the left, unless the launch's controllers "
                + "option is false. The display's keys can move them too.")
    ];

    private IEnumerable<HardwareRow> HardDiskRows => (_machine.Bus.FixedDisks?.Drives ?? []).Select(
        static (disk, number) => new HardwareRow(
            $"hardDisk{number}",
            disk.Info.Name,
            Path.GetFileName(disk.Media?.Label) ?? "none",
            disk.IsConnected
                ? $"{disk.Cylinders} cylinders, {disk.Heads} heads, 17 sectors a track, on Western Digital's WD1002S-WX2 "
                    + "card. The card's BIOS looks for drives when the machine starts."
                : "No drive is there without an image. The launch's hardDisks option, or an image inserted, connects one, "
                    + "which the card's BIOS finds at the next start.",
            [disk.Id]));

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   The characters of the text modes, from the page the 6845 shows; the ones that aren't ASCII are spaces. The
    ///   graphics modes have no text. With a VGA it is that card's page.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory")) { return null; }
        if (_vga is { } vga)
        {
            return VgaView.TextPage(vga) is { } page
                ? Surface(surface, page.Read(vga.PeekMemory), page.Columns, page.IsShown)
                : null;
        }

        Tandy1000Video video = _machine.Bus.Video;
        if ((video.Mode & GraphicsBit) != 0) { return null; }
        int columns = (video.Mode & WideBit) != 0 ? 80 : 40;
        string[] rows = new string[25];
        char[] text = new char[columns];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < columns; column++)
            {
                int address = video.Crtc.StartAddress + (row * columns) + column;
                byte code = video.Memory[video.FetchAddress(address, line: 0)];
                text[column] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
            }

            rows[row] = new(text);
        }

        return Surface(surface, rows, columns, (video.Mode & EnabledBit) != 0);
    }

    private DebugTextSurface Surface(string surface, string[] rows, int columns, bool isShown) => new(
        DebugMachines.Tandy1000,
        ModelName,
        isShown ? "text" : "blank",
        columns,
        rows.Length,
        0,
        isShown || surface == "textMemory" ? rows : [],
        "ascii");

    // tandy1000/key: presses or releases a key by the scan code it sends (Tandy1000Key), or with releaseAll lets go of
    // every key. A code no key has does nothing.
    private JsonObject PressKey(JsonObject args)
    {
        Tandy1000Keyboard keyboard = _machine.Bus.Keyboard;
        if (args.Bool("releaseAll") ?? false)
        {
            keyboard.ReleaseAll();
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (code is >= 0 and <= byte.MaxValue && Enum.IsDefined((Tandy1000Key)code))
        {
            keyboard.SetKey((Tandy1000Key)code, pressed);
        }

        return [];
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens { get; }

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set
        {
            _screen = DebugScreens.Require(value, Screens);
            _machine.Bus.Video.Monitor = DebugScreens.PcMonitor(_screen);
        }
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        Render(scanned: true);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => _vga is { } vga
        ? (vga.Width, vga.Height)
        : (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

    /// <inheritdoc cref="IDisplay.ScanLines"/>
    public override int ScanLines => _vga?.Height ?? base.ScanLines;

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _joysticks.Dispose();
            MidiOut?.Dispose();
        }

        base.Dispose(disposing);
    }

    /// <summary>
    ///  Gets the host's device that the MIDI card plays on, or null.
    /// </summary>
    internal MidiOutput? MidiOut { get; set; }

    private bool IsSx => _machine.Model == Tandy1000Model.Tandy1000Sx;

    private string ModelName => _vga is null ? ModelNameOf(_machine.Model) : $"{ModelNameOf(_machine.Model)} with VGA";

    private static string ModelNameOf(Tandy1000Model model) =>
        model == Tandy1000Model.Tandy1000Sx ? "Tandy 1000 SX" : "Tandy 1000";

    private void SetJoystick(int port, JoystickPosition stick)
    {
        const float Full = byte.MaxValue;
        _sticks[port - 1] = stick;
        _machine.Bus.Joysticks.Set(port - 1, stick.X / Full, stick.Y / Full, stick.Fire, stick.Second);
    }

    private string Held(int stick)
    {
        JoystickPosition held = _sticks[stick];
        return held == JoystickPosition.Centered
            ? "centered"
            : $"at {held.X},{held.Y}{(held.Fire ? ", button 1" : "")}{(held.Second ? ", button 2" : "")}";
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = VideoSize.Width,
        ["height"] = VideoSize.Height,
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
        if (_vga is { } vga)
        {
            // Its frame has the size of its mode.
            int size = vga.Width * vga.Height * 4;
            if (_pixels.Length != size) { _pixels = new byte[size]; }
            vga.Render(_pixels, scanned);
        }
        else
        {
            _machine.Bus.Video.Render(_pixels, scanned);
        }

        DebugScreens.Show(_pixels, _screen);
    }
}
