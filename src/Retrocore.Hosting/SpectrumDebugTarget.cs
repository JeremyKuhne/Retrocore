// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using System.Buffers.Binary;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a ZX Spectrum, 16K, 48K, 128, +2, +2A or +3: its Z80, memory, screen, cassette, cartridge, disks, printer and
///  joysticks.
/// </summary>
internal sealed partial class SpectrumDebugTarget
    : MachineDebugTarget<Z80Stepper<SpectrumDebugTarget.Core>>, IControllerTarget
{
    // Where a program may load: after the screen, in the RAM that BASIC uses.
    private const int RamStart = 0x5B00;

    /// <summary>
    ///  The code that types the pound sign, SYMBOL SHIFT with X, which the ROM's character set has in the backquote's
    ///  place.
    /// </summary>
    internal const int Pound = 0x60;

    /// <summary>
    ///  Gets how many joysticks the machine's interface has.
    /// </summary>
    internal int Joysticks => _machine.Bus.JoystickInterface switch
    {
        SpectrumJoystickInterface.None => 0,
        SpectrumJoystickInterface.Sinclair => 2,
        _ => 1
    };

    // The characters' patterns in the ROM, from the space's.
    private const int Characters = 0x3D00;

    private const int Columns = 32;
    private const int Rows = 24;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly SpectrumMachine _machine;
    private readonly byte[] _pixels;
    private readonly JoystickPorts _joysticks;
    private string _screen = DebugScreens.Color;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal SpectrumDebugTarget(SpectrumMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Ula.Width * machine.Bus.Ula.Height * 4];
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
    internal SpectrumMachine Machine => _machine;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette's tape moves.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    public override string ThreadName => "Spectrum Z80";

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The ULA holds the Z80's clock for up to six of every eight T-states as it draws, a gate array for seven, and a
    ///   held T-state is a step too. A block instruction in the RAM they share takes up to 64 steps, and more with a
    ///   prefix before it.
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
    public override int DefaultLoadAddress => Is16K ? 0x6000 : 0x8000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => SpectrumMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Spectrum";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", SpectrumBus.PageSize, MemoryEnd - SpectrumBus.PageSize);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("ROM", 0x0000, SpectrumBus.PageSize, "rom"),
        new("Screen", SpectrumBus.PageSize, RamStart - SpectrumBus.PageSize, "ram"),
        new("RAM", RamStart, MemoryEnd - RamStart, "ram")
    ];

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
    ///   A program goes in RAM after the screen; one for the ROM's place belongs in a cartridge, which a +2A
    ///   or +3 doesn't take.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        if (address < RamStart || end > MemoryEnd)
        {
            throw new ArgumentException(
                $"A program goes in RAM, ${RamStart:X4}-${MemoryEnd - 1:X4}; it is at ${address:X4}-${end - 1:X4}."
                    + (_machine.Bus.TakesCartridges ? " Launch a cartridge's image with the cartridge option." : ""));
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (hardware, socket) => (hardware, socket) switch
        {
            ("zx-interface1", _) => [new(SpectrumMemoryArea.Interface1, 0, SpectrumInterface1.RomSize)],
            (_, "rom-1") => [new(SpectrumMemoryArea.Rom1, 0, SpectrumRoms.RomSize)],
            (_, "rom-01") => Halves(SpectrumMemoryArea.Rom, SpectrumMemoryArea.Rom1),
            (_, "rom-23") => Halves(SpectrumMemoryArea.Rom2, SpectrumMemoryArea.Rom3),
            _ => [new(SpectrumMemoryArea.Rom, 0, SpectrumRoms.RomSize)]
        });

        SpectrumSdkModules.Add(debug, directory, _machine);

        // Each of a +3's two chips has two ROMs.
        static IEnumerable<RomChipPart> Halves(SpectrumMemoryArea first, SpectrumMemoryArea second) =>
            [new(first, 0, SpectrumRoms.RomSize), new(second, 0, SpectrumRoms.RomSize, SpectrumRoms.RomSize)];
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Spectrum,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray(),
        ["joysticks"] = Joysticks
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   The Spectrum has no text screen: the characters are those whose patterns are the ROM's, dark or light, and
    ///   every other square is a space.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not "visibleText") { return null; }
        Dictionary<ulong, char> characters = Patterns();
        ReadOnlySpan<byte> screen = _machine.Bus.Page(_machine.Bus.ShownPage);
        string[] rows = new string[Rows];
        for (int row = 0; row < Rows; row++)
        {
            char[] text = new char[Columns];
            for (int column = 0; column < Columns; column++)
            {
                ulong pattern = 0;
                for (int line = 0; line < 8; line++)
                {
                    pattern = (pattern << 8) | screen[SpectrumUla.BitmapAddress((row * 8) + line, column)];
                }

                text[column] = characters.TryGetValue(pattern, out char character)
                    || characters.TryGetValue(~pattern, out character) ? character : ' ';
            }

            rows[row] = new string(text);
        }

        return new(DebugMachines.Spectrum, ModelName, "bitmap", Columns, Rows, 0, rows, "ascii");
    }

    // The ROM's characters by their patterns: ASCII, but for the pound sign at $60 and the copyright sign at $7F.
    private Dictionary<ulong, char> Patterns()
    {
        Dictionary<ulong, char> characters = [];
        ReadOnlySpan<byte> rom = _machine.Bus.BasicRom;
        for (int code = ' '; code < 0x80; code++)
        {
            ulong pattern = BinaryPrimitives.ReadUInt64BigEndian(rom[(Characters + ((code - ' ') * 8))..]);
            char character = code switch
            {
                0x60 => '\u00A3',
                0x7F => '\u00A9',
                _ => (char)code
            };

            characters.TryAdd(pattern, character);
        }

        return characters;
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
        _machine.Bus.Ula.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Ula.Width, _machine.Bus.Ula.Height);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _joysticks.Dispose(); }
        base.Dispose(disposing);
    }

    private bool Is16K => _machine.Model == SpectrumModel.Spectrum16K;

    private int MemoryEnd => Is16K ? 0x8000 : 0x10000;

    private string ModelName => _machine.Model switch
    {
        SpectrumModel.Spectrum16K => "ZX Spectrum 16K",
        SpectrumModel.Spectrum128 => "ZX Spectrum 128",
        SpectrumModel.Plus2 => "ZX Spectrum +2",
        SpectrumModel.Plus2A => "ZX Spectrum +2A",
        SpectrumModel.Plus3 => "ZX Spectrum +3",
        _ => "ZX Spectrum 48K"
    };

    private void SetJoystick(int port, JoystickPosition stick) => _machine.Bus.SetJoystick(port - 1, Switches(stick));

    // A joystick's closed switches: past half way is a direction, and either button fires.
    private static SpectrumJoystick Switches(JoystickPosition stick) =>
        (stick.Y < 64 ? SpectrumJoystick.Up : SpectrumJoystick.None)
            | (stick.Y > 192 ? SpectrumJoystick.Down : SpectrumJoystick.None)
            | (stick.X < 64 ? SpectrumJoystick.Left : SpectrumJoystick.None)
            | (stick.X > 192 ? SpectrumJoystick.Right : SpectrumJoystick.None)
            | (stick.Fire || stick.Second ? SpectrumJoystick.Fire : SpectrumJoystick.None);

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _machine.Bus.Ula.Width,
        ["height"] = _machine.Bus.Ula.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Bus.Ula.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
