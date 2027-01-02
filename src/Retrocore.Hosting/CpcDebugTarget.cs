// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Cpc;
using System.Buffers.Binary;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an Amstrad CPC 464, 664 or 6128: its Z80, memory, screen, cassette, disks, printer and joysticks.
/// </summary>
internal sealed partial class CpcDebugTarget
    : MachineDebugTarget<Z80Stepper<CpcDebugTarget.Core>>, IControllerTarget
{
    /// <summary>
    ///  The code that types the pound sign, SHIFT with the up arrow character.
    /// </summary>
    internal const int Pound = CpcTyping.PoundSign;

    // Where a program may load, after the firmware's restarts, and where BASIC's loads one of its own machine code
    // programs as a rule: clear of the firmware's memory, from $B100, and the disk interface's.
    private const int ProgramStart = 0x0040;
    private const int UsualLoadAddress = 0x4000;
    private const int MemoryEnd = 0x1_0000;

    // The characters' patterns in the firmware's ROM, from code 0's.
    private const int Characters = 0x3800;

    // A 6845's registers: the characters shown on a line, the rows shown, the last line of a row and the screen's start.
    private const int ShownCharacters = 1;
    private const int ShownRows = 6;
    private const int LastRowLine = 9;
    private const int StartHigh = 12;
    private const int StartLow = 13;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly CpcMachine _machine;
    private readonly byte[] _pixels;
    private readonly JoystickPorts _joysticks;
    private string _screen = DebugScreens.Color;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal CpcDebugTarget(CpcMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        _joysticks = new(count: 2, first: 1, SetJoystick);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/joystick"] = args => _joysticks.Request(args),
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
    internal CpcMachine Machine => _machine;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette's tape moves.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    public override string ThreadName => "CPC Z80";

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The gate array has each access to the memory or a port wait for its T-state of every four, and a T-state the Z80
    ///   waits is a step too. A block instruction takes up to 24 steps, and more with a prefix before it.
    ///  </para>
    /// </remarks>
    public override int InstructionSteps => 256;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => Trs80DebugTarget.FrameOf(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set
        {
            Z80Registers registers = _machine.Processor.Registers;
            registers.PC = (ushort)value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while the tape moves, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        FastCassette && _machine.Bus.CassetteDrive.Activity != DeviceActivity.Idle;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => UsualLoadAddress;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => CpcMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "CPC";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", 0, MemoryEnd);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the Z80 reads them now: a ROM is over the RAM only while it is switched on.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions
    {
        get
        {
            List<DebugRegion> regions = [];
            for (int start = 0; start < MemoryEnd; start += CpcBus.BlockSize)
            {
                regions.Add(_machine.Bus.AreaAt((ushort)start) switch
                {
                    CpcMemoryArea.Firmware => new("Firmware", start, CpcBus.BlockSize, "rom"),
                    CpcMemoryArea.Basic => new("BASIC", start, CpcBus.BlockSize, "rom"),
                    CpcMemoryArea.DiskRom => new("AMSDOS", start, CpcBus.BlockSize, "rom"),
                    _ => new($"RAM block {_machine.Bus.BlockAt((ushort)start)}", start, CpcBus.BlockSize, "ram")
                });
            }

            return regions;
        }
    }

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is not ("AF" or "AF'") ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address)
    {
        byte opcode = Peek(address);
        return Z80CallStack.CallLength(opcode) switch
        {
            3 => ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3),
            1 => ((ushort)(opcode & 0x38), 1),
            _ => null
        };
    }

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <remarks>
    ///  <para>
    ///   A program goes in the RAM the Z80 writes to, under the ROMs too.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        if (address < ProgramStart || end > MemoryEnd)
        {
            throw new ArgumentException(
                $"A program goes in RAM after the firmware's restarts, ${ProgramStart:X4}-${MemoryEnd - 1:X4}; "
                    + $"it is at ${address:X4}-${end - 1:X4}.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The SDK has the sources of the firmware, Locomotive BASIC and the disk interface's ROM.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (_, socket) => socket == "system"
            ? [new(CpcMemoryArea.Firmware, 0, CpcRoms.RomSize), new(CpcMemoryArea.Basic, BasicRomStart, CpcRoms.RomSize, CpcRoms.RomSize)]
            : [new(CpcMemoryArea.DiskRom, BasicRomStart, CpcRoms.RomSize)]);

        foreach (AssemblyResult built in RomFolderModules.SourcesOf(RomSelections.FirstOrDefault()))
        {
            CpcSdkModules.AddHighKernel(debug, built);
        }

        CpcSdkModules.Add(
            debug,
            directory,
            _machine.Model,
            _machine.Bus.FirmwareRom,
            _machine.Bus.BasicRom,
            _machine.Bus.DiskRom);
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Cpc,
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

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   The CPC has no text screen: the characters are those whose patterns are the firmware's, in any two pens, and
    ///   every other square is a space. The screen is where and as large as the 6845 has it.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        CpcVideo video = _machine.Bus.Video;
        if (surface is not "visibleText" || video.Crtc[LastRowLine] != 7) { return null; }

        // A pixel is a dot wide in mode 2, two in mode 1 and four in the others, so a character's 8 are that many bytes.
        int width = video.Mode switch { 1 => 2, 2 => 1, _ => 4 };
        int characters = video.Crtc[ShownCharacters];
        int columns = characters * 2 / width;
        int start = (video.Crtc[StartHigh] << 8) | video.Crtc[StartLow];
        Dictionary<ulong, char> patterns = Patterns();
        string[] rows = new string[video.Crtc[ShownRows]];
        for (int row = 0; row < rows.Length; row++)
        {
            char[] text = new char[columns];
            for (int column = 0; column < columns; column++)
            {
                ulong pattern = Pattern(video, start + (row * characters), column, width);
                text[column] = patterns.TryGetValue(pattern, out char character)
                    || patterns.TryGetValue(~pattern, out character) ? character : ' ';
            }

            rows[row] = new string(text);
        }

        return new(DebugMachines.Cpc, ModelName, "bitmap", columns, rows.Length, 0, rows, "ascii");
    }

    // The pixels of a character's square that are in its first pixel's pen, or none if it has more than two pens.
    private ulong Pattern(CpcVideo video, int rowAddress, int column, int width)
    {
        ReadOnlySpan<byte> ram = _machine.Bus.Ram;
        ulong pattern = 0;
        int? first = null;
        int? second = null;
        for (int line = 0; line < 8; line++)
        {
            for (int pixel = 0; pixel < 8; pixel++)
            {
                int dot = pixel * width;
                int offset = (column * width) + (dot / 8);
                byte value = ram[CpcVideo.ScreenAddress(rowAddress + (offset / 2), line) + (offset & 1)];
                int pen = CpcVideo.Pen(video.Mode, value, dot & 7);
                first ??= pen;
                if (pen != first) { second ??= pen; }
                if (pen != first && pen != second) { return 0; }
                pattern = (pattern << 1) | (pen == first ? 1UL : 0);
            }
        }

        return pattern;
    }

    // The firmware's characters by their patterns: ASCII, whose ^ is an up arrow here, and the pound sign.
    private Dictionary<ulong, char> Patterns()
    {
        Dictionary<ulong, char> characters = [];
        ReadOnlySpan<byte> rom = _machine.Bus.FirmwareRom;
        for (int code = ' '; code < 0x7F; code++) { Add(code, rom, (char)code); }
        Add(Pound, rom, '\u00A3');
        return characters;

        void Add(int code, ReadOnlySpan<byte> rom, char character) =>
            characters.TryAdd(BinaryPrimitives.ReadUInt64BigEndian(rom[(Characters + (code * 8))..]), character);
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
        _machine.Bus.Video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _joysticks.Dispose(); }
        base.Dispose(disposing);
    }

    private string ModelName => _machine.Model switch
    {
        CpcModel.Cpc464 => "Amstrad CPC 464",
        CpcModel.Cpc664 => "Amstrad CPC 664",
        _ => "Amstrad CPC 6128"
    };

    private void SetJoystick(int port, JoystickPosition stick) =>
        _machine.Bus.Keyboard.SetJoystick(port - 1, Switches(stick));

    // A joystick's closed switches: past half way is a direction. The first button is fire 2, which a joystick with one
    // button has.
    private static CpcJoystick Switches(JoystickPosition stick) =>
        (stick.Y < 64 ? CpcJoystick.Up : CpcJoystick.None)
            | (stick.Y > 192 ? CpcJoystick.Down : CpcJoystick.None)
            | (stick.X < 64 ? CpcJoystick.Left : CpcJoystick.None)
            | (stick.X > 192 ? CpcJoystick.Right : CpcJoystick.None)
            | (stick.Fire ? CpcJoystick.Fire2 : CpcJoystick.None)
            | (stick.Second ? CpcJoystick.Fire1 : CpcJoystick.None);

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
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
