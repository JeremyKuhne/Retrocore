// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Zx81;
using System.Buffers.Binary;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Sinclair ZX80 or ZX81, or a Timex Sinclair 1000 or 1500: its Z80, memory, screen and cassette.
/// </summary>
internal sealed partial class Zx81DebugTarget : MachineDebugTarget<Z80Stepper<Zx81DebugTarget.Core>>
{
    // Where the RAM is that programs use; above $8000 the board takes the bytes that the Z80 fetches for characters.
    private const int RamStart = 0x4000;

    /// <summary>
    ///  The code that types the pound sign.
    /// </summary>
    internal const int Pound = 0x60;

    private const int Columns = 32;
    private const int Rows = 24;

    // The ROM's 64 characters in their order: spaces for the block graphics, and the ZX80's differ up to the digits.
    private const string Zx80Characters = " \"          \u00A3$:?()-+*/=><;,.0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    private const string Zx81Characters = "           \"\u00A3$:?()><=+-*/;,.0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly Zx81Machine _machine;
    private readonly byte[] _pixels;
    private readonly Dictionary<ulong, char> _characters;
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Zx81DebugTarget(Zx81Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Display.Width * machine.Bus.Display.Height * 4];
        _characters = Patterns();
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame()
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Zx81Machine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => $"{ShortName} Z80";

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The ULA holds the Z80 for up to 16 T-states of a line's 207, and a held T-state is a step too.
    ///  </para>
    /// </remarks>
    public override int InstructionSteps => 128;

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
        set => _machine.Processor.Registers = _machine.Processor.Registers with { PC = (ushort)value };
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette's tape moves.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while the tape moves, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        FastCassette && _machine.Bus.CassetteDrive.Activity != DeviceActivity.Idle;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   Between BASIC, from the RAM's start, and the stack at its end.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => _machine.Bus.Ram.Length == 0x4000 ? 0x6000 : 0x4200;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Zx81MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => ShortName;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", RamStart, _machine.Bus.Ram.Length);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("ROM", 0x0000, _machine.Bus.Rom.Length, "rom"),
        new("RAM", RamStart, _machine.Bus.Ram.Length, "ram")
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
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        int ramEnd = RamStart + _machine.Bus.Ram.Length;
        if (address < RamStart || end > ramEnd)
        {
            throw new ArgumentException(
                $"A program goes in RAM, ${RamStart:X4}-${ramEnd - 1:X4}; it is at ${address:X4}-${end - 1:X4}.");
        }

        bytes.CopyTo(_machine.Bus.Ram[(address - RamStart)..]);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, (_, _) => [new(Zx81MemoryArea.Rom, 0, _machine.Bus.Rom.Length)]);
        Zx81SdkModules.Add(debug, directory, _machine);
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Zx81,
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

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   The text is what the television shows: the characters whose patterns are the ROM's, black or white, and a
    ///   space in every other square. While the machine makes no picture, there is none.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not "visibleText") { return null; }
        Zx81Display display = _machine.Bus.Display;
        display.Render(_pixels, scanned: true);
        int top = (display.Height - (Rows * 8)) / 2;
        string[] rows = new string[Rows];
        for (int row = 0; row < Rows; row++)
        {
            char[] text = new char[Columns];
            for (int column = 0; column < Columns; column++)
            {
                ulong pattern = 0;
                for (int dot = 0; dot < 64; dot++)
                {
                    int y = top + (row * 8) + (dot / 8);
                    int x = Zx81Display.SideBorder + (column * 8) + (dot % 8);
                    pattern = (pattern << 1) | (_pixels[((y * display.Width) + x) * 4] == 0 ? 1ul : 0);
                }

                text[column] = _characters.TryGetValue(pattern, out char character)
                    || _characters.TryGetValue(~pattern, out character) ? character : ' ';
            }

            rows[row] = new string(text);
        }

        return new(DebugMachines.Zx81, ModelName, "bitmap", Columns, Rows, 0, rows, "ascii");
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WhiteMonochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Bus.Display.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Display.Width, _machine.Bus.Display.Height);

    private bool HasZx80Rom => _machine.Bus.Rom.Length == Zx81Roms.Zx80Size;

    private string ModelName => _machine.Model switch
    {
        Zx81Model.Zx80 => "Sinclair ZX80",
        Zx81Model.Ts1000 => "Timex Sinclair 1000",
        Zx81Model.Ts1500 => "Timex Sinclair 1500",
        _ => "Sinclair ZX81"
    };

    private string ShortName => _machine.Model switch
    {
        Zx81Model.Zx80 => "ZX80",
        Zx81Model.Ts1000 => "TS1000",
        Zx81Model.Ts1500 => "TS1500",
        _ => "ZX81"
    };

    // The ROM's characters by their patterns, which are its last 512 bytes.
    private Dictionary<ulong, char> Patterns()
    {
        Dictionary<ulong, char> characters = [];
        ReadOnlySpan<byte> patterns = _machine.Bus.Rom[^512..];
        string names = HasZx80Rom ? Zx80Characters : Zx81Characters;
        for (int code = 0; code < names.Length; code++)
        {
            characters.TryAdd(BinaryPrimitives.ReadUInt64BigEndian(patterns[(code * 8)..]), names[code]);
        }

        return characters;
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Bus.Display.Width,
        ["height"] = _machine.Bus.Display.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(RenderVideo());
        return frame;
    }
}
