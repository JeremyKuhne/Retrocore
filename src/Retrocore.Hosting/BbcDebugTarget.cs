// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The BBC Micro as the debugger sees it: a 6502 at 2 MHz, the MOS and the paged ROM ROMSEL selects, the screen in
///  every mode, the keyboard, sound, cassette and disks.
/// </summary>
/// <remarks>
///  <para>
///   The paged ROM sockets are separate memory areas, so a source module for BASIC or the DFS applies, and its
///   breakpoints stop, only while ROMSEL has its socket paged in.
///  </para>
/// </remarks>
internal sealed partial class BbcDebugTarget
    : MachineDebugTarget<Mos6502Stepper<BbcDebugTarget.Core>>, IControllerTarget
{
    /// <summary>
    ///  The BBC Micro's code for £, which its character set shows in place of the backquote: SHIFT with the _ key.
    /// </summary>
    internal const int Pound = 0x60;

    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly BbcMachine _machine;
    private readonly JoystickPorts _joysticks;
    private BbcMosInput? _mosInput;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.Color;

    /// <summary>
    ///  Creates the target for a launched BBC Micro.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal BbcDebugTarget(BbcMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(this, machine), machine.Bus.Peek);
        _pixels = new byte[machine.Video.Width * machine.Video.Height * 4];
        _joysticks = new(count: 2, first: 1, SetJoystick);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/joystick"] = args => _joysticks.Request(args),
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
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
    internal BbcMachine Machine => _machine;

    // The analogue port's joystick 1 is channels 1 and 2, and joystick 2 channels 3 and 4, each low for right and down.
    // A Model A has no analogue port.
    private void SetJoystick(int port, JoystickPosition stick)
    {
        if (_machine.Bus.Analogue is not { } analogue) { return; }
        int channel = (port - 1) * 2;
        analogue[channel] = Level(stick.X);
        analogue[channel + 1] = Level(stick.Y);
        analogue.Buttons = stick.Fire || stick.Second ? analogue.Buttons | port : analogue.Buttons & ~port;

        static ushort Level(byte position) => position == 128 ? (ushort)0x8000 : (ushort)((255 - position) * 0x101);
    }

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _joysticks.Dispose(); }
        base.Dispose(disposing);
    }

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <inheritdoc/>
    public override string ThreadName => _machine.Model == BbcModel.ModelA ? "Model A 6502" : "Model B 6502";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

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
    ///  <para>
    ///   The machine runs as fast as it can while the cassette plays or records, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => FastCassette && _machine.Cassette.Activity != DeviceActivity.Idle;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$2000</c>, where <c>*RUN</c> conventionally puts machine code: above PAGE with the DFS (<c>$1900</c>) and
    ///   below every mode's screen on both models.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x2000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => BbcMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Bbc";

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
    /// <remarks>
    ///  <para>
    ///   The MOS and the languages raise errors with BRK: an error number and a message, ending in a zero, follow it.
    ///  </para>
    /// </remarks>
    public override string? Trap(uint address)
    {
        if (Peek(address) != BrkOpcode) { return null; }

        // BASIC's own messages hold its keywords as tokens, such as "No " then FN's; the MOS's and the DFS's are text.
        bool basic = address is >= 0x8000 and < 0xC000 && BasicPagedIn;
        System.Text.StringBuilder message = new();
        for (int at = (int)address + 2; at < (int)address + 2 + 255 && Peek((ushort)at) is byte value and not 0; at++)
        {
            if (basic && BasicDialect.BbcBasic.Keyword(value) is { Length: > 0 } word) { message.Append(word); }
            else { message.Append(value is >= 0x20 and < 0x7F ? (char)value : '?'); }
        }

        return $"BRK at ${address:X4}: error {Peek((ushort)(address + 1))}, \"{message}\".";
    }

    /// <inheritdoc/>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is not BbcMemoryArea.Ram and not BbcMemoryArea.None;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || address + bytes.Length > _machine.Bus.Ram.Length)
        {
            throw new ArgumentException($"Program must fit in RAM, $0000-${_machine.Bus.Ram.Length - 1:X4}.");
        }

        _machine.Bus.Load((ushort)address, bytes);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The MOS debugs against <c>Mos.asm</c>, BASIC II against <c>BbcBasic.asm</c> and DNFS 1.20 against
    ///   <c>Dnfs.asm</c>, each when the ROM fitted is the one the SDK's source builds, or the user's own. With no
    ///   source, its symbol file gives the names. A paged ROM's module belongs to its socket.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (_, socket) => socket switch
        {
            "os" => [new(BbcMemoryArea.Mos, BbcSdkModules.MosOrigin, BbcRoms.RomSize)],
            "basic" => [new(BbcMemoryArea.PagedRom0 + BasicSocket, BbcSdkModules.PagedOrigin, BbcRoms.RomSize)],
            "dnfs" => [new(BbcMemoryArea.PagedRom0 + DiskSocket, BbcSdkModules.PagedOrigin, BbcRoms.RomSize)],
            _ => []
        });

        string sdk = BbcSdkModules.SdkDirectory(directory);
        byte[] mos = [.. _machine.Bus.MosRom];
        if ((BbcSdkModules.IsMos(mos) || IsUsers(BbcSdkModules.MosSource, mos, BbcSdkModules.MosOrigin))
            && Add(BbcSdkModules.MosSource, mos, BbcSdkModules.MosOrigin, BbcMemoryArea.Mos) is { } input)
        {
            _mosInput = new(this, input);
        }

        bool hasBasic = false;
        for (int socket = 0; socket < BbcRoms.Sockets; socket++)
        {
            byte[] rom = [.. _machine.Bus.SocketRom(socket)];
            BbcMemoryArea area = BbcMemoryArea.PagedRom0 + socket;
            if (BbcSdkModules.IsBasic(rom) || IsUsers(BbcSdkModules.BasicSource, rom, BbcSdkModules.PagedOrigin))
            {
                if (Add(BbcSdkModules.BasicSource, rom, BbcSdkModules.PagedOrigin, area) is { } basic)
                {
                    SetBasic(basic, socket);
                    hasBasic = true;
                }
            }
            else if (BbcSdkModules.IsDnfs(rom) || IsUsers(BbcSdkModules.DnfsSource, rom, BbcSdkModules.PagedOrigin))
            {
                Add(BbcSdkModules.DnfsSource, rom, BbcSdkModules.PagedOrigin, area);
            }
        }

        // ROMs that an SDK folder built have its names.
        if (_mosInput is null && FolderSource(BbcSdkModules.InputNames) is { } ownMos)
        {
            _mosInput = new(this, ownMos);
        }

        if (!hasBasic && FolderSource(BbcSdkModules.BasicNames) is { } ownBasic) { SetBasic(ownBasic, BasicSocket); }

        // Whether a ROM is what a source of the user's own builds.
        bool IsUsers(string source, byte[] rom, int origin) => SdkFamily.UsersVersion(
            Path.Join(sdk, source),
            [0],
            (path, _) => BbcSdkModules.AssembleRom(path, origin),
            rom,
            origin) is not null;

        // Adds the lines and names of a ROM, and gets the assembly that is exactly that ROM's, if there is one.
        Assembler.AssemblyResult? Add(string source, byte[] rom, int origin, BbcMemoryArea area)
        {
            Assembler.AssemblyResult? shown = SdkRomPart.Find(debug, BbcSdkModules.Symbols, sdk, source, Assemble, area, rom, origin, Cpu);
            if (shown is null) { return null; }
            debug.Add(new SourceMapModule(shown, area));
            return SdkFamily.Installed(shown, BbcSdkModules.Symbols, Path.Join(sdk, source), Assemble, rom, origin, Cpu);

            Assembler.AssemblyResult Assemble(string path) => BbcSdkModules.AssembleRom(path, origin);
        }
    }

    /// <inheritdoc cref="IInputService.SupportsGuestInput"/>
    public override bool SupportsGuestInput => true;

    /// <inheritdoc cref="IInputService.WaitingForInput"/>
    public override GuestInputPath? WaitingForInput() => _mosInput?.Waiting((ushort)ProgramCounter);

    /// <inheritdoc cref="IInputService.SetFastIo"/>
    public override bool SetFastIo(bool enabled)
    {
        _machine.Keyboard.FastTyping = enabled;
        return true;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BREAK: the CPU and the user VIA reset, and RAM is kept.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        Reset(ResetKind.Warm);
    }

    /// <summary>
    ///  Presses SHIFT-BREAK, which boots the disk in drive 0, or the tape.
    /// </summary>
    internal void ShiftReset()
    {
        Reset(ResetKind.Alternate);
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Bbc,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        string[] rows = _machine.ReadTextScreen();
        return new JsonObject
        {
            ["columns"] = rows.Length == 0 ? 40 : rows[0].Length,
            ["rows"] = rows.ToJsonArray(),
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

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface != "visibleText") { return null; }
        BbcVideo video = _machine.Video;
        int rows = video.Crtc[6];
        int bytesPerCharacter = video.Teletext ? 1 : Math.Max(1, 8 / ((2 << ((video.Control >> 2) & 3)) / (video.FastClock ? 2 : 1)));
        int columns = video.Crtc[1] / bytesPerCharacter;
        bool fontHeight = (video.Crtc[9] & 31) == 7;
        return new(DebugMachines.Bbc, ModelName, video.Teletext ? "teletext" : "bitmap", columns, rows, 0,
            video.Teletext || fontHeight ? _machine.ReadTextScreen() : [],
            video.Teletext ? "bbcTeletextCodes" : fontHeight ? "bbcMosFontInference" : "unsupportedRasterHeight");
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WithColor;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Video.Width, _machine.Video.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        bool modelB = _machine.Model == BbcModel.ModelB;
        return
        [
            new("model", "BBC Micro", ModelName, "The launch's model: bbcb or bbca."),
            new("cpu", "Processor", "6502 at 2 MHz", "Slowed to 1 MHz for the 1 MHz bus and most of SHEILA."),
            RomRow(
                "rom",
                "ROM",
                RomText(),
                "MAME's dumps, from romDirectory, RETROCORE_BBC_ROMS or the cache's bbc-roms folder, or the SDK's "
                    + "build of the same chips; the launch's roms option chooses."),
            new("memory", "Memory", modelB ? "32 KB" : "16 KB", "The Model B has 32 KB, the Model A 16 KB."),
            new("video", "Video", "6845 CRTC, video ULA and SAA5050 teletext", "Modes 0-7."),
            new("sound", "Sound", "SN76489", "Three tones and noise, through the internal speaker."),
            new(
                "cassette",
                "Cassette",
                "Cassette recorder",
                "The serial ULA's cassette port, at 1200 or 300 baud.",
                [_machine.Cassette.Id]),
            new(
                "disk",
                "Disk interface",
                _machine.Bus.DiskController is not null ? "Intel 8271, two drives" : "none",
                "The launch's diskInterface option, on by default on the Model B.",
                _machine.Drives.Count != 0 ? [.. _machine.Drives.Select(drive => drive.Id)] : null),
            .. _machine.Bus.PrinterPort is { } port ? (HardwareRow[])[LaunchPrinter.Row(port)] : []
        ];
    }

    private string ModelName => _machine.Model == BbcModel.ModelA ? "Model A" : "Model B";

    // The ROMs' row: the MOS, then the paged ROMs by socket.
    private string RomText()
    {
        List<string> names = [BbcSdkModules.IsMos(_machine.Bus.MosRom) ? "MOS 1.20" : "MOS"];
        for (int socket = BbcRoms.Sockets - 1; socket >= 0; socket--)
        {
            ReadOnlySpan<byte> rom = _machine.Bus.SocketRom(socket);
            if (BbcSdkModules.IsBasic(rom)) { names.Add("BASIC II"); }
            else if (BbcSdkModules.IsDnfs(rom)) { names.Add("DNFS 1.20"); }
            else if (!rom.IsEmpty) { names.Add($"ROM in socket {socket}"); }
        }

        return string.Join(", ", names) + (SdkRoms ? ", from the SDK's sources" : "");
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject VideoState() => new JsonObject
    {
        ["width"] = _machine.Video.Width,
        ["height"] = _machine.Video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Video.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        JsonObject frame = VideoState();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
