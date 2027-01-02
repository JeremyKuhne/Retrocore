// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Machines.JupiterAce;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Jupiter Ace: its Z80, memory, screen and cassette.
/// </summary>
internal sealed partial class JupiterAceDebugTarget : MachineDebugTarget<Z80Stepper<JupiterAceDebugTarget.Core>>
{
    // The 1K that the dictionary starts in, by the last of its four addresses, which the ROM uses.
    private const int RamStart = 0x3C00;
    private const int PackStart = 0x4000;

    /// <summary>
    ///  The code that types the pound sign.
    /// </summary>
    internal const int Pound = 0x60;

    // The character set's own at the codes of ASCII's grave accent and DEL, and the bit of a character shown white on
    // black or black on white, the other way round than the rest.
    private const byte CopyrightCode = 0x7F;
    private const byte InverseBit = 0x80;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly JupiterAceMachine _machine;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal JupiterAceDebugTarget(JupiterAceMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine, this), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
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
    internal JupiterAceMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => "Jupiter Ace Z80";

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The picture holds the Z80 for up to 128 T-states of a line's 208, and a held T-state is a step too.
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
    ///   Between the dictionary, from the RAM's start, and the stack at its end.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => _machine.Bus.RamPack.IsEmpty ? 0x3E00 : 0x6000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea =>
        _machine.Bus.RamPack.IsEmpty ? JupiterAceMemoryArea.Ram : JupiterAceMemoryArea.RamPack;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => ModelName;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", RamStart, RamEnd - RamStart);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("ROM", 0x0000, _machine.Bus.Rom.Length, "rom"),
        new("Screen", 0x2400, _machine.Bus.Video.Screen.Length, "ram"),
        new("Characters", 0x2C00, _machine.Bus.Video.Characters.Length, "ram"),
        new("RAM", RamStart, RamEnd - RamStart, "ram")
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
        if (address < RamStart || end > RamEnd)
        {
            throw new ArgumentException(
                $"A program goes in RAM, ${RamStart:X4}-${RamEnd - 1:X4}; it is at ${address:X4}-${end - 1:X4}.");
        }

        int inside = Math.Clamp(PackStart - address, 0, bytes.Length);
        if (inside > 0) { bytes[..inside].CopyTo(_machine.Bus.Ram[(address - RamStart)..]); }
        if (inside < bytes.Length) { bytes[inside..].CopyTo(_machine.Bus.RamPack[(address + inside - PackStart)..]); }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        DebugInfo folder = new();
        AddFolderModules(folder, static (_, socket) =>
            [new(JupiterAceMemoryArea.Rom, socket == "low" ? 0 : JupiterAceRoms.ChipSize, JupiterAceRoms.ChipSize)]);

        AddForth(debug, RomNames(directory), [.. folder.Modules, JupiterAceSdkModules.Module(directory, _machine, debug)]);
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.JupiterAce,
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
    ///   The text is the codes in the screen's RAM, whatever shapes a program has given them, with spaces for those
    ///   below ASCII's.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not "visibleText") { return null; }
        string[] rows = new string[JupiterAceVideo.Rows];
        for (int row = 0; row < rows.Length; row++)
        {
            ReadOnlySpan<byte> codes = _machine.Bus.Video.Screen.Slice(row * JupiterAceVideo.Columns, JupiterAceVideo.Columns);
            char[] text = new char[JupiterAceVideo.Columns];
            for (int column = 0; column < text.Length; column++)
            {
                text[column] = (codes[column] & ~InverseBit) switch
                {
                    Pound => '\u00A3',
                    CopyrightCode => '\u00A9',
                    < ' ' => ' ',
                    int code => (char)code
                };
            }

            rows[row] = new string(text);
        }

        return new(
            DebugMachines.JupiterAce,
            ModelName,
            "text",
            JupiterAceVideo.Columns,
            JupiterAceVideo.Rows,
            0,
            rows,
            "ascii");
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
        _machine.Bus.Video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

    private const string ModelName = "Jupiter Ace";

    private int RamEnd => PackStart + _machine.Bus.RamPack.Length;

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Bus.Video.Width,
        ["height"] = _machine.Bus.Video.Height,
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
