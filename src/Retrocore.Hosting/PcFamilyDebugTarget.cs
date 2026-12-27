// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What debugging an IBM PC, a PC AT and a PCjr has in common: the display adapters, the diskettes and fixed disks,
///  the cassette, the keyboard, the joysticks and the sound.
/// </summary>
/// <typeparam name="TStepper">The stepper of its processor.</typeparam>
internal abstract class PcFamilyDebugTarget<TStepper> : MachineDebugTarget<TStepper>, IControllerTarget
    where TStepper : struct, IStepper
{
    // Where a program loads unless the launch or the source says.
    private const int DefaultAddress = 0x1_0000;

    // The longest instruction is a repeated one of CX elements, each of two words at the most: REP CMPSW's 30 clocks and
    // the waits of its four bytes of bus cycles, which are long in a display adapter's memory, with DMA between them.
    private const int LongestInstruction = 0xFFFF * 256;

    private readonly IVideoSource _video;
    private readonly Cga? _cga;
    private readonly Ega? _ega;
    private readonly Vga? _vga;
    private readonly Mda? _mda;
    private readonly PcjrVideo? _pcjr;
    private readonly PcPrinterPort? _printer;
    private readonly PcGameAdapter? _game;
    private readonly PcSerialAdapter? _serial;
    private readonly PcCassetteDrive? _cassette;
    private readonly JoystickPorts _joysticks;
    private readonly JoystickPosition[] _sticks = [JoystickPosition.Centered, JoystickPosition.Centered];
    private readonly bool[] _isPluggedIn = new bool[2];
    private readonly bool _isMonochrome;
    private readonly IReadOnlyList<FloppyDrive> _diskettes;
    private readonly IReadOnlyList<IDevice> _hardDisks;
    private byte[] _pixels;
    private string _screen;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="video">Its display adapter.</param>
    /// <param name="printer">Its printer port, or null for none.</param>
    /// <param name="game">Its Game Control Adapter, or null for none.</param>
    /// <param name="serial">Its serial port's card, or null for none.</param>
    /// <param name="cassette">Its cassette recorder, or null for none.</param>
    /// <param name="diskettes">Its diskette drives.</param>
    /// <param name="hardDisks">Its places for fixed disks.</param>
    /// <param name="cartridges">Its cartridge slots, or null for none.</param>
    protected PcFamilyDebugTarget(
        IMachine machine,
        IVideoSource video,
        PcPrinterPort? printer,
        PcGameAdapter? game,
        PcSerialAdapter? serial,
        PcCassetteDrive? cassette,
        IReadOnlyList<FloppyDrive> diskettes,
        IReadOnlyList<IDevice> hardDisks,
        IReadOnlyList<IDevice>? cartridges = null)
        : base(machine)
    {
        _video = video;
        _cga = video as Cga;
        _ega = video as Ega;
        _vga = video as Vga;
        _mda = video as Mda;
        _pcjr = video as PcjrVideo;
        _printer = printer;
        _game = game;
        _serial = serial;
        _cassette = cassette;
        _joysticks = new(count: 2, first: 1, SetJoystick);
        _isMonochrome = _mda is not null || _ega is { Monitor: EgaMonitor.Monochrome };
        _diskettes = diskettes;
        _hardDisks = hardDisks;
        InstalledDevices =
        [
            .. diskettes,
            .. hardDisks,
            .. cartridges ?? [],
            .. cassette is null ? (IDevice[])[] : [cassette],
            .. printer is null ? (IDevice[])[] : [printer.Port.Device],
            .. serial is { Mouse: null } ? (IDevice[])[serial.Device] : []
        ];

        _pixels = new byte[video.Width * video.Height * 4];
        Screens = video switch
        {
            _ when _isMonochrome => DebugScreens.Monochrome,
            Vga { Monitor: VgaMonitor.Monochrome } => DebugScreens.WhiteMonochrome,
            Ega or Vga => DebugScreens.WithColor,
            _ => DebugScreens.WithComposite
        };

        _screen = Screens[0];
        Dictionary<string, Func<JsonObject, JsonObject>> requests = new()
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/joystick"] = args => _joysticks.Request(args),
            ["ibmpc/key"] = PressKey,
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };

        if (serial?.Mouse is { } wired)
        {
            PcMouse mouse = new(wired);
            requests["ibmpc/mouse"] = args => MoveMouse(mouse, args);
        }

        Requests = requests;
    }

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the disks' controllers are busy.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Both joysticks are plugged in then, with or without a controller for them.
    ///  </para>
    /// </remarks>
    public void ReadControllers()
    {
        for (int port = 1; port <= _sticks.Length; port++)
        {
            if (!_isPluggedIn[port - 1]) { SetJoystick(port, JoystickPosition.Centered); }
        }

        _joysticks.ReadControllers();
    }

    /// <summary>
    ///  Gets the machine's name without its adapter's.
    /// </summary>
    protected abstract string Name { get; }

    /// <summary>
    ///  Gets the bytes of RAM from address 0, where programs load.
    /// </summary>
    protected abstract int RamSize { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices { get; }

    /// <summary>
    ///  Gets the display adapter's memory and ROM.
    /// </summary>
    protected IReadOnlyList<DebugRegion> VideoRegions => _video switch
    {
        Ega =>
        [
            new("EGA memory", 0xA_0000, 0x2_0000, "ram"),
            new("EGA BIOS", (int)Ega.BiosAddress, PcRoms.EgaBiosSize, "rom")
        ],
        Vga =>
        [
            new("VGA memory", 0xA_0000, 0x2_0000, "ram"),
            new("VGA BIOS", (int)Vga.BiosAddress, PcRoms.VgaBiosSize, "rom")
        ],
        Mda => [new("MDA memory", (int)Mda.MemoryAddress, Mda.MemorySize, "ram")],
        _ => [new("CGA memory", (int)Cga.MemoryAddress, Cga.MemorySize, "ram")]
    };

    /// <summary>
    ///  Gets the hardware rows of the drives, the cassette recorder, the printer and serial ports, the display adapter, the speaker, the
    ///  sound card and the joysticks.
    /// </summary>
    protected IReadOnlyList<HardwareRow> DeviceRows =>
    [
        .. _diskettes.Select(drive => new HardwareRow(
            $"drive{drive.Drive}",
            drive.Info.Name,
            Path.GetFileName(drive.Media?.Label) ?? "empty",
            $"{drive.Info.Description}. The launch's floppyDrives option says how many there are.",
            [drive.Id])),
        .. HardDiskRows,
        .. CartridgeRows,
        .. _cassette is { } cassette
            ? (HardwareRow[])
            [
                new(
                    "cassette",
                    "Cassette",
                    Path.GetFileName(cassette.Media?.Label) ?? "empty",
                    "A .wav recording, with PLAY or RECORD down while the machine runs the motor. Cassette BASIC, which "
                        + "starts without a disk, loads a program with LOAD\"CAS1:\" and saves one with "
                        + "SAVE\"NAME\".",
                    [cassette.Id])
            ]
            : [],
        .. _printer is { } printer ? (HardwareRow[])[LaunchPrinter.Row(printer.Port)] : [],
        .. _serial is { } serial ? (HardwareRow[])[PcLaunch.SerialRow(serial, SerialPortText)] : [],
        VideoRow,
        SoundRow,
        .. SoundCard is { } card ? (HardwareRow[])[PcLaunch.SoundCardRow(card)] : [],
        .. _game is null
            ? (HardwareRow[])[]
            :
            [
                new(
                    "joysticks",
                    "Joysticks",
                    $"{_joysticks.ControllersText}; first {Held(0)}, second {Held(1)}",
                    $"{JoystickPortText}. The first game controller is the first joystick and the "
                        + "second the other, unless the launch's controllers option is false. The display's keys can move "
                        + "them too.")
            ]
    ];

    private HardwareRow VideoRow => _video switch
    {
        Ega ega => new(
            "video",
            "Video",
            $"Enhanced Graphics Adapter, {ega.Memory.PlaneSize * 4 / 1024} KB, {MonitorText(ega.Monitor)}",
            "Text, and 640×350 with 16 colors of 64 on the 5154, or 4 with 64 KB. The launch's displayAdapter, "
                + "egaKilobytes and monitor options."),
        Vga vga => new(
            "video",
            "Video",
            $"Video Graphics Array, 256 KB, {(vga.Monitor == VgaMonitor.Color ? "color" : "monochrome")} display",
            "IBM's PS/2 Display Adapter: text of 720×400 dots, and up to 640×480 with 16 colors or 320×200 with 256, of "
                + "262,144. The launch's displayAdapter and vgaMonitor options."),
        PcjrVideo => new(
            "video",
            "Video",
            "CGA modes and the PCjr's 16-color ones",
            "160×200 and 320×200 with 16 colors and 640×200 with 4, from the RAM the CPU shares with it."),
        Mda => new(
            "video",
            "Video",
            "Monochrome Display and Printer Adapter, 5151 monochrome display",
            "Text of 80 columns and 25 lines, with underlined, bright, blinking and reversed characters. The launch's "
                + "displayAdapter option: cga, ega, vga or mda."),
        _ => new(
            "video",
            "Video",
            _cga is { Version: CgaVersion.New }
                ? "Color/Graphics Monitor Adapter, the new version"
                : "Color/Graphics Monitor Adapter",
            "Text, 320×200 with 4 colors and 640×200 with 2. The screen menu's composite monitor and television show "
                + "its composite output. The launch's displayAdapter option, cga, ega, vga or mda, and cgaVersion, "
                + "old or new.")
    };

    /// <summary>
    ///  Gets the hardware rows of the fixed disks.
    /// </summary>
    protected virtual IReadOnlyList<HardwareRow> HardDiskRows => [];

    /// <summary>
    ///  Gets the hardware rows of the cartridge slots.
    /// </summary>
    protected virtual IReadOnlyList<HardwareRow> CartridgeRows => [];

    /// <summary>
    ///  Gets the Ad Lib card, or null.
    /// </summary>
    protected virtual AdLibCard? SoundCard => null;

    /// <summary>
    ///  Gets the hardware row of the sound.
    /// </summary>
    protected virtual HardwareRow SoundRow => new(
        "sound",
        "Sound",
        SoundMode == "off" ? "off" : "speaker",
        "The timer's tones and what a program sends to port 61h; the launch's sound option: speaker or off.");

    /// <summary>
    ///  Gets what the serial port is, without a full stop.
    /// </summary>
    protected virtual string SerialPortText => "An Asynchronous Communications Adapter at port 3F8h";

    /// <summary>
    ///  Gets where the joysticks are, without a full stop.
    /// </summary>
    protected virtual string JoystickPortText => "On the Game Control Adapter at port 201h";

    /// <summary>
    ///  Gets the launch's <c>machine</c>.
    /// </summary>
    protected virtual string MachineKind => DebugMachines.IbmPc;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override int StackMask => ushort.MaxValue;

    /// <inheritdoc/>
    public override int InstructionSteps => LongestInstruction;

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

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        int size = RamSize;
        if (address < 0 || end > size)
        {
            throw new ArgumentException(
                $"A program must fit in the {size / 1024} KB of RAM; it is at ${address:X5}-${end - 1:X5}.");
        }

        for (int index = 0; index < bytes.Length; index++) { Poke((uint)(address + index), bytes[index]); }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The source of an Enhanced Graphics Adapter's BIOS, in a machine that has one.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        if (_video is Ega)
        {
            PcSdkModules.AddEga(debug, directory, PeekRom((int)Ega.BiosAddress, PcRoms.EgaBiosSize));
        }
        else if (_video is Vga)
        {
            PcSdkModules.AddVga(debug, directory, PeekRom((int)Vga.BiosAddress, PcRoms.VgaBiosSize));
        }
    }

    /// <summary>
    ///  Reads a ROM as the processor sees it.
    /// </summary>
    /// <param name="address">Where it starts.</param>
    /// <param name="size">Its bytes.</param>
    /// <returns>The bytes.</returns>
    protected byte[] PeekRom(int address, int size)
    {
        byte[] rom = new byte[size];
        for (int index = 0; index < size; index++) { rom[index] = Peek((uint)(address + index)); }
        return rom;
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = MachineKind,
        ["model"] = ModelName,
        ["mouse"] = _serial?.Mouse is not null,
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
                byte code = Peek(page.Window + (uint)(address & (page.WindowSize - 1)));
                text[column] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
            }

            rows[row] = new(text);
        }

        return new(
            MachineKind,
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
        if (_ega is { } ega)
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

        if (_vga is { } vga)
        {
            // As the EGA's, with another bit for the lines and one that shows each of a character's lines twice.
            int window = vga.Memory.Graphics[6];
            ReadOnlySpan<byte> crtc = vga.Crtc.Registers;
            int height = VgaCharacterLines(crtc);
            int lines = (((crtc[0x07] & 0x40) << 3) | ((crtc[0x07] & 0x02) << 7) | crtc[0x12]) + 1;
            return (window & 1) != 0 || (window & 8) == 0
                ? null
                : ((window & 4) != 0 ? 0xB_8000u : 0xB_0000u,
                    0x8000,
                    (crtc[0x0C] << 8) | crtc[0x0D],
                    crtc[0x13] * 2,
                    crtc[0x01] + 1,
                    lines / height,
                    // The sequencer's clocking mode register has a bit for the screen off.
                    vga.IsPictureOn && (vga.Memory.Sequencer[1] & 0x20) == 0);
        }

        if (_mda is { } mda)
        {
            // The mode register's bits: the picture on, and the dot clock.
            return (Mda.MemoryAddress, Mda.MemorySize, mda.Crtc.StartAddress, 80, 80, 25, (mda.Mode & 0x09) == 0x09);
        }

        if (_pcjr is { } pcjr)
        {
            // The page is the 6845's, which the processor's window may not show.
            int width = (pcjr.Mode & 0x01) != 0 ? 80 : 40;
            uint page = (uint)pcjr.FetchAddress(address: 0, line: 0);
            return (pcjr.Mode & 0x02) != 0
                ? null
                : (page, 0x4000, pcjr.Crtc.StartAddress, width, width, 25, (pcjr.Mode & 0x08) != 0);
        }

        // The mode register's bits: 80 columns, graphics, and the picture on.
        if (_cga is not { } cga || (cga.Mode & 0x02) != 0) { return null; }
        int columns = (cga.Mode & 0x01) != 0 ? 80 : 40;
        return (Cga.MemoryAddress, Cga.MemorySize, cga.Crtc.StartAddress, columns, columns, 25, (cga.Mode & 0x08) != 0);
    }

    // The lines of the frame that a character of the VGA's text has.
    private static int VgaCharacterLines(ReadOnlySpan<byte> crtc) =>
        ((crtc[0x09] & 0x1F) + 1) * ((crtc[0x09] & 0x80) != 0 ? 2 : 1);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _joysticks.Dispose(); }
        base.Dispose(disposing);
    }

    private void SetJoystick(int port, JoystickPosition stick)
    {
        const float Full = byte.MaxValue;
        _sticks[port - 1] = stick;
        _isPluggedIn[port - 1] = true;
        _game?.Set(port - 1, stick.X / Full, stick.Y / Full, stick.Fire, stick.Second);
    }

    private string Held(int stick)
    {
        if (!_isPluggedIn[stick]) { return "not plugged in"; }
        JoystickPosition held = _sticks[stick];
        return held == JoystickPosition.Centered
            ? "centered"
            : $"at {held.X},{held.Y}{(held.Fire ? ", button 1" : "")}{(held.Second ? ", button 2" : "")}";
    }

    // ibmpc/key: presses or releases a key by the scan code it sends (PcKey), or with releaseAll lets go of every key. A
    // code no key has does nothing.
    private JsonObject PressKey(JsonObject args)
    {
        if (args.Bool("releaseAll") ?? false)
        {
            ReleaseAll();
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (code is >= 0 and <= byte.MaxValue && IsKey((PcKey)code)) { SetKey((PcKey)code, pressed); }
        return [];
    }

    /// <summary>
    ///  Presses or lets go of a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="isDown">Whether it is down.</param>
    protected abstract void SetKey(PcKey key, bool isDown);

    /// <summary>
    ///  Lets go of every key.
    /// </summary>
    protected abstract void ReleaseAll();

    /// <summary>
    ///  Gets whether the keyboard has a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>Whether it has it.</returns>
    protected virtual bool IsKey(PcKey key) => Enum.IsDefined(key);

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   The color/graphics adapter's color monitor is IBM's 5153, on the RGB output, and the PCjr's outputs are alike.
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
            CgaMonitor monitor = DebugScreens.PcMonitor(_screen);
            if (_cga is { } cga) { cga.Monitor = monitor; }
            else if (_video is PcjrVideo pcjr) { pcjr.Monitor = monitor; }
        }
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        Render(scanned: true);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_video.Width, _video.Height);

    /// <inheritdoc cref="IDisplay.ScanLines"/>
    public override int ScanLines => _ega?.ScanLines
        ?? (_isMonochrome || _vga is not null ? _video.Height : _video.Height / 2);

    private string ModelName => _video switch
    {
        Ega => $"{Name} with EGA",
        Vga => $"{Name} with VGA",
        Mda => $"{Name} with MDA",
        _ => Name
    };

    private static string MonitorText(EgaMonitor monitor) => monitor switch
    {
        EgaMonitor.Enhanced => "5154 enhanced color display",
        EgaMonitor.Color => "5153 color display",
        _ => "5151 monochrome display"
    };

    private JsonObject VideoObject() => new()
    {
        ["width"] = _video.Width,
        ["height"] = _video.Height,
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
        // The VGA's frame has the size of its mode.
        int size = _video.Width * _video.Height * 4;
        if (_pixels.Length != size) { _pixels = new byte[size]; }
        _video.Render(_pixels, scanned);
        if (_isMonochrome)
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

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (FloppyDrive drive, "insert"):
                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                FloppyMedia.Insert(drive, path, FloppyFamily.Pc);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

                break;
            case (PcCassetteDrive drive, "insert"):
                (LevelTape tape, string full) = TapeMedia.ReadLevels(args.String("path"));
                drive.Eject();
                drive.Play(tape, full);
                break;
            case (PcCassetteDrive drive, "record"):
                (LevelTape blank, string written) = TapeMedia.RecordLevels(drive, args);
                drive.Eject();
                drive.Record(blank, written);
                break;
            case (PcCassetteDrive drive, "eject"):
                drive.Eject();
                break;
            case (HardDiskSlot disk, _) when HardDiskMedia.Act(disk, action, args):
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // ibmpc/mouse: one of the EGA's 350 lines, or of the VGA's 480, is a line of the picture, and a character is 8 of
    // the driver's dots by 8 of its lines whatever its size.
    private JsonObject MoveMouse(PcMouse mouse, JsonObject args)
    {
        (int Steps, int Dots) across = (1, 1);
        (int Steps, int Lines) down = (1, 1);
        if (_mda is not null)
        {
            across = (8, 9);
            down = (16, 14);
        }
        else if (_ega is { } ega)
        {
            bool isText = TextPage() is not null;
            if (isText && ega.CharacterPixels == 9) { across = (8, 9); }
            if (ega.ScanLines == ega.Height)
            {
                down = isText ? (16, (ega.Crtc.Registers[0x09] & 0x1F) + 1) : (2, 1);
            }
        }
        else if (_vga is { } vga)
        {
            ReadOnlySpan<byte> crtc = vga.Crtc.Registers;
            if (TextPage() is not null)
            {
                if (vga.CharacterPixels == 9) { across = (8, 9); }
                down = (16, VgaCharacterLines(crtc));
            }
            else if ((crtc[0x09] & 0x9F) == 0)
            {
                // A graphics mode that shows no line twice has 350 or 480 of them.
                down = (2, 1);
            }
        }

        return mouse.Request(args, across, down);
    }

    // retro/media: inserts, ejects, saves, reverts and undoes the disk in a diskette drive, 0 for A, a fixed
    // disk or the tape, which it can also record.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        IReadOnlyList<IDevice> devices = args.String("device") switch
        {
            "disk" => _diskettes,
            "hardDisk" when _hardDisks.Count != 0 => _hardDisks,
            "cassette" when _cassette is not null => [_cassette],
            _ => throw new ArgumentException(
                $"device must be {DeviceNames}; actions include insert, eject, writeProtect, "
                    + $"{(_cassette is null ? "" : "record, ")}save, revert and undo.")
        };

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= devices.Count)
        {
            throw new ArgumentException($"There is no drive {number}.");
        }

        // The host keeps a changed disk for Undo only after the machine has acted.
        IDevice device = devices[number];
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private string DeviceNames =>
        "disk" + (_hardDisks.Count == 0 ? "" : " or hardDisk") + (_cassette is null ? "" : " or cassette");

    private JsonObject MediaState()
    {
        JsonObject state = new()
        {
            ["disks"] = _diskettes.Select(drive => new JsonObject
            {
                ["drive"] = drive.Drive,
                ["path"] = drive.Media?.Label,
                ["mounted"] = drive.Disk is not null,
                ["cylinder"] = drive.Head.Track,
                ["selected"] = drive.Head.Selected
            }).ToJsonArray()
        };

        if (_hardDisks.Count != 0) { state["hardDisks"] = HardDiskMedia.State(_hardDisks); }
        if (_cassette is { } cassette)
        {
            TapeTransport transport = cassette.Transport;
            state["cassette"] = new JsonObject
            {
                ["path"] = cassette.Media?.Label,
                ["motor"] = transport.Motor,
                ["recording"] = transport.Mode == TapeMode.Recording,
                ["position"] = transport.Position,
                ["length"] = transport.Length
            };
        }

        return state;
    }
}
