// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an MSX, the Spectravideo SVI-728, the Yamaha CX5M, the Philips NMS 8250 or the Panasonic FS-A1WX or
///  FS-A1ST: its Z80, or the FS-A1ST's processor that runs, the memory its slots show, its screen, cartridge, disks,
///  cassette, joysticks and printer.
/// </summary>
internal sealed partial class MsxDebugTarget
    : MachineDebugTarget<Z80Stepper<MsxDebugTarget.Core>>, IRecordingTarget, IControllerTarget
{
    // Where a program may load: the RAM that BASIC selects, above its ROM.
    private const int RamStart = 0x8000;
    private const int MemoryEnd = 0x10000;

    // The TMS9918A's text mode, SCREEN 0, is its M1 bit in register 1.
    private const int TextModeBit = 0x10;
    private const int DisplayBit = 0x40;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly MsxMachine _machine;
    private readonly byte[] _pixels;
    private readonly JoystickPorts _joysticks;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal MsxDebugTarget(MsxMachine machine)
        : base(machine)
    {
        _machine = machine;
        _launchCartridge = new(machine.Bus.CartridgeSlot, "cartridge", LaunchMedia.LaunchCartridge);
        if (machine.Bus.SecondCartridgeSlot is { } second)
        {
            _secondLaunchCartridge = new(second, "cartridge2", LaunchMedia.SecondLaunchCartridge);
        }

        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        _joysticks = new(count: 2, first: 1, SetJoystick);
        Dictionary<string, Func<JsonObject, JsonObject>> requests = new()
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/joystick"] = args => _joysticks.Request(args),
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };

        if (machine.Bus.FmUnit is { } unit) { requests["msx/music"] = args => PlayMusicKey(unit.Keyboard, args); }
        Requests = requests;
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

    /// <summary>
    ///  Gets whether the ROM of the CX5M's FM unit is the SDK's build rather than a dump.
    /// </summary>
    internal bool SdkFmUnit { get; init; }

    /// <summary>
    ///  Gets whether a Panasonic's ROMs have its built-in programs.
    /// </summary>
    internal bool HasPrograms { get; init; }

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    public override string ThreadName => _machine.Bus.SystemIc is null ? "MSX Z80" : "MSX Z80 and R800";

    /// <inheritdoc/>
    public override string Cpu => _machine.Bus.SystemIc is null ? Z80Isa.Name : Z80Isa.NameR800;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.Get(_machine.Processor.Model);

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
    ///   The FS-A1ST's PAUSE key holds the Z80 until it is pressed again.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Bus.SystemIc?.HoldsZ80 == true
        && _machine.Processor is { Model: Z80Model.Z80, IsInstructionBoundary: false };

    /// <inheritdoc/>
    public override int LineCycles => _machine.LastTicks;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A frame is counted in the Z80's clocks, and the FS-A1ST's clock in the R800's, two for each.
    ///  </para>
    /// </remarks>
    public override double FramesPerSecond => (double)MsxTiming.ClockHertz / _machine.Bus.Video.CyclesPerFrame;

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
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", RamStart, MemoryEnd - RamStart);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The memory as BASIC selects it; a program that selects other slots changes what is there.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("BIOS and BASIC ROM", 0x0000, MsxRoms.BiosSize, "rom"),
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
    ///   A program goes in the RAM that BASIC selects, from <c>$8000</c>; one below that belongs in a cartridge.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        if (address < RamStart || end > MemoryEnd)
        {
            throw new ArgumentException(
                $"A program goes in RAM, $8000-$FFFF; it is at ${address:X4}-${end - 1:X4}. "
                    + "Launch a cartridge's image with the cartridge option.");
        }

        // An MSX2's mapper can have each 16K page's RAM anywhere.
        MsxBus bus = _machine.Bus;
        for (int index = 0; index < bytes.Length; index++)
        {
            bus.Ram[bus.RamIndex((ushort)(address + index))] = bytes[index];
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The SDK has every model's BIOS and BASIC, the extension ROM of the models that have one, the program of the
    ///   CX5M's FM unit, the FS-A1WX's and the FS-A1ST's Kanji driver and FM music, and the ROM of every model's disk
    ///   interface, of which it has all four banks for the FS-A1ST.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (hardware, socket) => (hardware, socket) switch
        {
            (DiskHardware, _) or (_, "disk") => [new(MsxMemoryArea.DiskInterface, 0x4000, MsxDiskInterface.RomSize)],
            (FmUnitHardware, _) => [new(MsxMemoryArea.FmRom, 0, MsxFmUnit.LargeRomSize)],
            (_, "bios") => [new(MsxMemoryArea.Rom, 0, MsxRoms.BiosSize)],
            (_, "extension") => [new(MsxMemoryArea.SubRom, 0, MsxRoms.SubRomSize)],
            (_, "kanji-driver") => [new(MsxMemoryArea.KanjiDriver, 0x4000, MsxRoms.KanjiDriverSize)],
            (_, "music") => [new(MsxMemoryArea.Music, 0x4000, MsxRoms.MusicSize)],
            _ => []
        });

        MsxSdkModules.Add(debug, directory, _machine.Bus);
        if (_machine.Bus.FmUnit is { } unit) { MsxSdkModules.AddFmUnit(debug, directory, unit); }
        ReadOnlySpan<byte> disk = _machine.Bus.DiskInterface switch
        {
            MsxDiskInterface western => western.Rom,
            MsxTc8566DiskInterface panasonic => panasonic.Rom,
            _ => []
        };

        MsxSdkModules.AddDiskRom(debug, directory, _machine.Bus.Model, disk);
        if (_machine.Bus.DiskInterface is MsxTc8566DiskInterface) { MsxSdkModules.AddDos2(debug, directory, disk); }
    }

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
        ["musicKeyboard"] = _machine.Bus.FmUnit is not null,
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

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
        if (TextScreen() is not { } screen) { return null; }
        ReadOnlySpan<byte> memory = _machine.Bus.V9938 is { } v9938
            ? v9938.Memory
            : _machine.Bus.Tms9918 is { } tms9918 ? tms9918.Memory : [];

        string[] rows = new string[screen.Rows];
        for (int row = 0; row < rows.Length; row++)
        {
            char[] text = new char[screen.Columns];
            for (int column = 0; column < text.Length; column++)
            {
                // The addresses wrap at the end of the memory.
                int address = screen.Names + (row * screen.Columns) + column;
                byte name = memory[address & (memory.Length - 1)];
                text[column] = name is >= 0x20 and < 0x7F ? (char)name : ' ';
            }

            rows[row] = new string(text);
        }

        return new(
            DebugMachines.Msx,
            ModelName,
            screen.IsOn ? "text" : "blank",
            screen.Columns,
            rows.Length,
            0,
            screen.IsOn || surface == "textMemory" ? rows : [],
            "ascii");
    }

    // The text on the screen: where its names are, and how many, or null when the mode has none.
    private (int Names, int Columns, int Rows, bool IsOn)? TextScreen()
    {
        if (_machine.Bus.V9938 is { } v9938)
        {
            // TEXT 2's name table is 4K long, so register 2's two low bits aren't part of its address.
            int table = v9938.Registers[2] & 0x7F;
            (int Names, int Columns)? text = v9938.Mode switch
            {
                V9938Mode.Text1 => (table << 10, 40),
                V9938Mode.Text2 => ((table & 0x7C) << 10, 80),
                V9938Mode.Graphic1 => (table << 10, 32),
                _ => null
            };

            bool isOn = (v9938.Registers[1] & DisplayBit) != 0;
            return text is { } found ? (found.Names, found.Columns, v9938.PictureHeight / 8, isOn) : null;
        }

        // M3 is register 0's bit 1, and M1 and M2 register 1's bits 4 and 3.
        if (_machine.Bus.Tms9918 is not { } tms9918
            || (tms9918.Registers[0] & 2) != 0
            || (tms9918.Registers[1] & 8) != 0)
        {
            return null;
        }

        int columns = (tms9918.Registers[1] & TextModeBit) != 0 ? 40 : 32;
        return ((tms9918.Registers[2] & 0x0F) << 10, columns, 24, (tms9918.Registers[1] & DisplayBit) != 0);
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens =>
        IsPalPicture ? DebugScreens.WithColor : DebugScreens.WithTelevision;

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
        ShowOnScreen();
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

    private void ShowOnScreen() => DebugScreens.Show(
        _pixels,
        VideoSize.Width,
        _screen,
        ref _television,
        IsMsx2 ? V9938.ClockHertz / 2 : Tms9918.ColecoClockHertz / Tms9918.ClocksPerDot,
        IsMsx2 ? V9938.ClocksPerLine / 2 : Tms9918.DotsPerLine);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _joysticks.Dispose(); }
        base.Dispose(disposing);
    }

    private bool IsMsx2 => !_machine.Bus.IsFirstGeneration;

    // Whether an SVI-728 or CX5M is a PAL one.
    private bool IsPal => _machine.Bus.Tms9918?.Model != Tms9918Model.Tms9918A;

    // Whether the picture is for a PAL set. The NMS 8250 is a European machine, and the other MSX2s are Japanese.
    private bool IsPalPicture => IsMsx2 ? _machine.Bus.Model == MsxModel.Nms8250 : IsPal;

    private string ModelName => _machine.Bus.Model switch
    {
        MsxModel.Cx5m => IsPal ? "CX5M" : "CX5MU",
        MsxModel.Nms8250 => "NMS 8250",
        MsxModel.FsA1wx => "FS-A1WX",
        MsxModel.FsA1st => "FS-A1ST",
        _ => IsPal ? "SVI-728 (PAL)" : "SVI-728"
    };

    // The CX5M's music keyboard: presses or lets go of the key in code, 0 for the lowest C to 48 for the highest, or
    // with releaseAll all of them.
    private static JsonObject PlayMusicKey(MsxMusicKeyboard keyboard, JsonObject args)
    {
        if (args.Bool("releaseAll") ?? false)
        {
            keyboard.ReleaseAll();
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        if (code is < 0 or >= MsxMusicKeyboard.Keys)
        {
            throw new ArgumentException("code must be 0 (the lowest key) to 48.");
        }

        keyboard.SetKey(code, pressed);
        return [];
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
        ShowOnScreen();
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
