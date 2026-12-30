// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The TRS-80 Model II, 12 or 16 as the debugger sees it: a Z80, its banked memory, its 80x24 display, keyboard and
///  8-inch disks.
/// </summary>
internal sealed partial class Trs80Model2DebugTarget
    : MachineDebugTarget<Z80Stepper<Trs80Model2DebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly Trs80Model2Machine _machine;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.Green;

    /// <summary>
    ///  Creates the target for a launched machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Trs80Model2DebugTarget(Trs80Model2Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["trs80m2/key"] = HoldKey
        };
    }

    /// <summary>
    ///  Holds a key of the keyboard's matrix down, or lets it go, for as long as the screen's key is held: the
    ///  <c>trs80m2/key</c> request, with <c>key</c> the key's name (<see cref="Trs80Model2Keyboard.Position"/>, such
    ///  as <c>A</c>, <c>ENTER</c> or <c>REPEAT</c>) and <c>pressed</c> whether it is down, or <c>releaseAll</c> to let
    ///  go of every key.
    /// </summary>
    /// <param name="args">The request's arguments.</param>
    /// <returns>The key and whether it is down.</returns>
    private JsonObject HoldKey(JsonObject args)
    {
        Trs80Model2Keyboard keyboard = _machine.Bus.Keyboard;
        if (args.Bool("releaseAll") == true)
        {
            keyboard.ReleaseAll();
            return new JsonObject { ["releaseAll"] = true };
        }

        string name = args.String("key") ?? throw new ArgumentException("key is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (Trs80Model2Keyboard.Position(name) is not int position)
        {
            throw new ArgumentException($"The Model II's keyboard has no key {name}.");
        }

        if (pressed)
        {
            keyboard.Press(position);
        }
        else
        {
            keyboard.Release(position);
        }

        return new JsonObject { ["key"] = name, ["pressed"] = pressed };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Trs80Model2Machine Machine => _machine;

    private string ModelName => _machine.Configuration.Variant switch
    {
        Trs80Model2Variant.Model12 => "Model 12",
        Trs80Model2Variant.Model16 => "Model 16",
        _ => "Model II"
    };

    /// <inheritdoc/>
    public override string ThreadName => $"{ModelName} Z80";

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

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
    ///   The DMA takes the bus through BUSREQ, and the Z80 gives it up at the end of a machine cycle, part way through an
    ///   instruction or after its last, until the transfer ends.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Processor.IsBusReleased;

    /// <inheritdoc/>
    /// <remarks>
    ///  The machine runs as fast as it can while the disk controller works, unless the launch asks not to.
    /// </remarks>
    public override bool Accelerated => FastDisk && _machine.Bus.Disks.IsBusy;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the disk controller works.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x7000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Trs80Model2MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Model2";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Page zero", 0x0000, 256);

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

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _machine.Bus.Video;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            if (address + index > 0xFFFF || _machine.Bus.Area((ushort)(address + index)) != Trs80Model2MemoryArea.Ram)
            {
                throw new ArgumentException($"Program must fit in RAM; ${address + index:X4} is not RAM.");
            }
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The source is the build of <c>Model2Boot.asm</c> whose bytes are the running boot ROM's, so a dump the
    ///   source does not build (MAME's <c>cpu_fc86</c>) gets none.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string source = Path.Join(Trs80DebugTarget.SdkDirectory(directory), "Model2Boot.asm");
        if (!SdkFiles.Exists(source)) { return; }
        Func<AssemblyResult>[] builds =
        [
            () => Trs80SdkModules.AssembleModel2Boot(source, 5),
            () => Trs80SdkModules.AssembleModel2Boot(source, 3),
            () => Trs80SdkModules.AssembleModel2Boot(source, 3, fill11Be: true),
            () => Trs80SdkModules.AssembleModel2Boot(source, 2),
            () => Trs80SdkModules.AssembleModel2Boot(source, 1)
        ];

        if (Trs80SdkModules.Matching(BootRomImage, builds) is { } result)
        {
            debug.Add(new SourceMapModule(result, Trs80Model2MemoryArea.Rom));
        }
    }

    /// <summary>
    ///  Gets the boot ROM the machine was launched with.
    /// </summary>
    internal byte[] BootRomImage { get; init; } = [];

    /// <summary>
    ///  Gets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <inheritdoc/>
    public override bool InRom(uint address) => _machine.Bus.Area((ushort)address) == Trs80Model2MemoryArea.Rom;

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Trs80Model2,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        Trs80Model2Video video = _machine.Bus.Video;
        string[] rows = new string[video.Rows];
        for (int row = 0; row < rows.Length; row++)
        {
            char[] line = new char[video.Columns];
            for (int column = 0; column < line.Length; column++)
            {
                int code = video.Displayed(row, column) & 0x7F;
                line[column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            rows[row] = new string(line);
        }

        return new JsonObject
        {
            ["columns"] = video.Columns,
            ["rows"] = rows.ToJsonArray(),
            ["video"] = VideoObject(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Trs80Model2Configuration configuration = _machine.Configuration;
        return
        [
            new(
                "model",
                $"TRS-80 {ModelName}",
                configuration.Variant == Trs80Model2Variant.Model16 ? "Z80 at 4 MHz (the 68000 board is not emulated)" : "Z80 at 4 MHz",
                "The launch's model: 2 (the default), 12 or 16."),
            new(
                "rom",
                "ROM",
                "Boot ROM (2K)" + (SdkRoms ? ", from the SDK's sources" : ""),
                "MAME's dumps, from romDirectory, RETROCORE_TRS80_ROMS or the cache's trs80-roms folder, or the SDK's build of the same chips; the launch's roms option chooses, and its bootRom option names a dump."),
            new(
                "memory",
                "Memory",
                $"{configuration.RamKilobytes} KB",
                "The launch's ramKilobytes option: 32 to 512 KB in 32K banks, selected at $8000 through port $FF."),
            new(
                "chips",
                "Peripherals",
                "Z80 CTC, PIO, SIO and DMA",
                "The SIO's serial ports send to a file named with Record, and hold what they get until there is one.",
                [_machine.Bus.SerialA.Id, _machine.Bus.SerialB.Id]),
            LaunchPrinter.Row(_machine.Bus.PrinterPort),
            new(
                "disk",
                "Disk controller",
                "FD1791 with the Z80 DMA",
                "Four 8-inch drives.",
                [.. _machine.Drives.Select(drive => drive.Id)])
        ];
    }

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
