// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an MSX, the Spectravideo SVI-728: its Z80, the memory its slots show, its screen, cartridge, disks, cassette,
///  joysticks and printer.
/// </summary>
internal sealed partial class MsxDebugTarget
    : MachineDebugTarget<Z80Stepper<MsxDebugTarget.Core>>, IRecordingTarget, IControllerTarget
{
    // Where a program may load: the RAM that BASIC selects, above its ROM.
    private const int RamStart = 0x8000;

    // SCREEN 0's 40 columns are the video display processor's text mode, its M1 bit in register 1.
    private const int TextModeBit = 0x10;
    private const int DisplayBit = 0x40;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly MsxMachine _machine;
    private readonly byte[] _pixels;
    private readonly JoystickPorts _joysticks;
    private string _screen = DebugScreens.Color;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal MsxDebugTarget(MsxMachine machine)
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
    internal MsxMachine Machine => _machine;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets whether the ROM is the SDK's build rather than a dump.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    public override string ThreadName => "MSX Z80";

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
    ///   The machine runs as fast as it can while the cassette plays or records, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        FastCassette && _machine.Bus.CassetteDrive.Activity != DeviceActivity.Idle;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0xC000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => MsxMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "MSX";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", RamStart, MsxBus.RamSize - RamStart);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The memory as BASIC selects it; a program that selects other slots changes what is there.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("BIOS and BASIC ROM", 0x0000, MsxRoms.BiosSize, "rom"),
        new("RAM", RamStart, MsxBus.RamSize - RamStart, "ram")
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
    ///   A program goes in the RAM that BASIC selects, from <c>$8000</c>; one below that belongs in a cartridge.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        if (address < RamStart || end > MsxBus.RamSize)
        {
            throw new ArgumentException(
                $"A program goes in RAM, $8000-$FFFF; it is at ${address:X4}-${end - 1:X4}. "
                    + "Launch a cartridge's image with the cartridge option.");
        }

        bytes.CopyTo(_machine.Bus.Ram[address..]);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory) =>
        MsxSdkModules.Add(debug, directory, _machine.Bus.Bios);

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Msx,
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
        new("model", ModelName, "Z80A at 3.58 MHz", "Spectravideo's SVI-728 (1984), an MSX."),
        new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 1.0 (32K)" + (SdkRoms ? ", from the SDK's source" : ""),
            SdkRoms
                ? "Built from the SDK's Msx.asm. Slot 0."
                : "MAME's dump from romDirectory, RETROCORE_MSX_ROMS or the cache's msx-roms/extract folder. Slot 0."),
        new("memory", "Memory", "64 KB of RAM, 16 KB of video RAM", "Slot 1; BASIC uses the half from $8000."),
        new(
            "cartridge",
            "Cartridge",
            CartridgeText(),
            "A ROM cartridge in slot 2, which the BIOS starts at the next reset; its board, as its program tells it or the "
                + "launch's cartridgeBoard names it, and the bank in each 8K from $4000.",
            [CartridgeSlotIds.Cartridge]),
        new(
            "cartridgeRam",
            "Cartridge RAM file",
            CartridgeRamPath ?? "none",
            "The launch's cartridgeRam option: the file that keeps the cartridge's RAM between sessions, as its battery "
                + "does; saved as the session ends, at checkpoints, and as the cartridge comes out."),
        new(
            "disks",
            "Disks",
            DisksText(),
            "The disk interface at $4000 of slot 3, from the launch's diskController option or its disks (.dsk, IMD, DMK, HFE or "
                + "flux captures), with MAME's fscf351 ROM in romDirectory or its fscf351 folder. The machine starts the "
                + "MSX-DOS disk in drive A, or else Disk BASIC.",
            [.. _machine.Bus.DiskInterface?.Drives.Select(drive => drive.Id) ?? []]),
        new(
            "cassette",
            "Cassette",
            Path.GetFileName(_machine.Bus.CassetteDrive.Media?.Label) ?? "empty",
            "A .cas tape or a .wav recording. BASIC loads a program with CLOAD, RUN\"CAS:\" or BLOAD\"CAS:\",R.",
            [_machine.Bus.CassetteDrive.Id]),
        LaunchPrinter.Row(_machine.Bus.PrinterPort, "the printer port"),
        new("video", "Video", IsPal ? "TMS9929A" : "TMS9918A", "Its interrupt is the Z80's INT."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "AY-3-8910",
            "Three tones and noise, the key click and a cartridge's SCC; the launch's sound option: speaker or off."),
        new(
            "joysticks",
            "Joysticks",
            JoysticksText(),
            "The first game controller is joystick 1 and the second joystick 2, unless the launch's controllers "
                + "option is false. The display's keys can move them too.")
    ];

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    /// <remarks>
    ///  <para>
    ///   The characters of SCREEN 0 and SCREEN 1, whose names are their codes, as BASIC's patterns draw them; the ones
    ///   that aren't ASCII are spaces. The other modes have no text.
    ///  </para>
    /// </remarks>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory")) { return null; }
        if (_machine.Bus.Tms9918 is not { } video) { return null; }

        // M3 is register 0's bit 1, and M1 and M2 register 1's bits 4 and 3.
        bool wide = (video.Registers[1] & TextModeBit) != 0;
        if ((video.Registers[0] & 2) != 0 || (video.Registers[1] & 8) != 0) { return null; }
        int columns = wide ? 40 : 32;
        int names = (video.Registers[2] & 0x0F) * 0x400;
        string[] rows = new string[24];
        for (int row = 0; row < rows.Length; row++)
        {
            ReadOnlySpan<byte> line = video.Memory.Slice(names + (row * columns), columns);
            char[] text = new char[columns];
            for (int column = 0; column < columns; column++)
            {
                text[column] = line[column] is >= 0x20 and < 0x7F ? (char)line[column] : ' ';
            }

            rows[row] = new string(text);
        }

        bool enabled = (video.Registers[1] & DisplayBit) != 0;
        return new(
            DebugMachines.Msx,
            ModelName,
            enabled ? "text" : "blank",
            columns,
            rows.Length,
            0,
            enabled || surface == "textMemory" ? rows : [],
            "ascii");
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

    private bool IsPal => _machine.Bus.Tms9918?.Model == Tms9918Model.Tms9929A;

    private string ModelName => IsPal ? "SVI-728 (PAL)" : "SVI-728";

    private string CartridgeText()
    {
        ICartridgeSlot<MsxCartridge> slot = _machine.Bus.CartridgeSlot;
        if (slot.Cartridge is not { } cartridge) { return "none"; }
        string name = Path.GetFileName(slot.Mount?.Label) ?? "ROM cartridge";
        if (cartridge.Board == MsxCartridgeBoard.Standard) { return $"{name} (${cartridge.Start:X4})"; }
        string banks = string.Join(' ', cartridge.Banks.ToArray());
        return $"{name} ({MsxCartridgeBoards.NameOf(cartridge.Board)}, banks {banks})";
    }

    private void SetJoystick(int port, JoystickPosition stick) => _machine.Bus.SetJoystick(port - 1, Switches(stick));

    // A joystick's closed switches: past half way is a direction, and the two buttons are the triggers.
    private static MsxJoystick Switches(JoystickPosition stick) =>
        (stick.Y < 64 ? MsxJoystick.Up : MsxJoystick.None)
            | (stick.Y > 192 ? MsxJoystick.Down : MsxJoystick.None)
            | (stick.X < 64 ? MsxJoystick.Left : MsxJoystick.None)
            | (stick.X > 192 ? MsxJoystick.Right : MsxJoystick.None)
            | (stick.Fire ? MsxJoystick.TriggerA : MsxJoystick.None)
            | (stick.Second ? MsxJoystick.TriggerB : MsxJoystick.None);

    private string JoysticksText() =>
        $"{_joysticks.ControllersText}; joystick 1 {Held(0)}, joystick 2 {Held(1)}";

    private string Held(int port)
    {
        MsxJoystick held = _machine.Bus.Joystick(port);
        return held == MsxJoystick.None
            ? "centered"
            : held.ToString().Replace("Trigger", "trigger ").ToLowerInvariant();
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
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
