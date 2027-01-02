// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a ColecoVision: its Z80, OS7, the cartridge, the screen, the sound and the two controllers.
/// </summary>
/// <remarks>
///  <para>
///   A program loads as a cartridge, from <c>$8000</c>, or into RAM. Typed keys go to the first controller's keypad;
///   the display's keys hold the controllers' joysticks and buttons through <c>retro/joystick</c>, which also takes
///   a spinner's speed, and game controllers hold them as well, turning the spinners with their right sticks.
///  </para>
/// </remarks>
internal sealed partial class ColecoDebugTarget
    : MachineDebugTarget<Z80Stepper<ColecoDebugTarget.Core>>, IControllerTarget
{
    private const ushort RamStart = 0x6000;
    private const ushort CartridgeStart = 0x8000;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly ColecoVisionMachine _machine;
    private readonly byte[] _pixels;
    private readonly ColecoControllerInput _input;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal ColecoDebugTarget(ColecoVisionMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        _input = new(machine.Bus.Controller1, machine.Bus.Controller2);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/joystick"] = args => _input.Joystick(args),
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
    internal ColecoVisionMachine Machine => _machine;

    /// <summary>
    ///  Gets the cartridge's file names for the Machine view, or null with none.
    /// </summary>
    internal string? CartridgeName { get; private set; }

    /// <inheritdoc/>
    public void ReadControllers() => _input.Read();

    /// <inheritdoc/>
    public override string ThreadName => "ColecoVision Z80";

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
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   A program is the cartridge, and the session starts it at its entry, <c>$8000</c> unless the launch says
    ///   otherwise, without running OS7 first.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => CartridgeStart;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => ColecoMemoryArea.Cartridge;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "ColecoVision";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", RamStart, ColecoBus.RamSize);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("OS7 ROM", 0x0000, ColecoRoms.Os7Size, "rom"),
        new("RAM", RamStart, ColecoBus.RamSize, "ram"),
        new("Cartridge", CartridgeStart, ColecoCartridge.MaximumSize, "rom")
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
    ///   Bytes from <c>$8000</c> become the cartridge, over what it held (refused over one that switches banks), and
    ///   bytes at <c>$6000</c>-<c>$7FFF</c> go into RAM, which repeats through them (or a Super Game Module's RAM, once
    ///   a program has enabled it); bytes anywhere else are refused.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        if (address >= CartridgeStart && end <= 0x10000)
        {
            LoadCartridge(address - CartridgeStart, bytes);
            return;
        }

        if (address < RamStart || end > CartridgeStart)
        {
            throw new ArgumentException(
                "A program goes in the cartridge, $8000-$FFFF, or RAM, $6000-$7FFF; "
                    + $"it is at ${address:X4}-${end - 1:X4}.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <summary>
    ///  Gets whether OS7 is the SDK's build rather than a dump.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (_, _) => [new(ColecoMemoryArea.Rom, 0, ColecoRoms.Os7Size)]);
        ColecoSdkModules.AddOs7(debug, directory, _machine.Bus.Os7, ColecoMemoryArea.Rom);
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        if (device is not ICartridgeSlot<ColecoCartridge> slot)
        {
            throw new ArgumentException($"The ColecoVision has no device {device.Id}.");
        }

        MediaActions.CartridgeGeneration(slot, args);
        switch (action)
        {
            case "insert":
                if (slot.Source == MediaActions.CartridgeOverlay && args.Bool("discard") != true)
                {
                    throw new InvalidOperationException("The loaded program is an in-memory overlay; discard it first.");
                }

                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                (string full, byte[] bytes, string format, string hash) =
                    MediaActions.CartridgeImage(path, args.String("sha256") ?? args.String("sourceHash"));

                ColecoCartridge cartridge = new(bytes);
                slot.Insert(cartridge, full, format, board: null, full, hash);
                CartridgeName = Path.GetFileName(full);
                break;
            case "eject":
                if (slot.Source == MediaActions.CartridgeOverlay && args.Bool("discard") != true)
                {
                    throw new InvalidOperationException("The loaded program is an in-memory overlay; discard it first.");
                }

                slot.Eject();
                CartridgeName = null;
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.ColecoVision,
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

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["joysticks"] = _input.State()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", ModelName, "Z80 at 3.58 MHz", "Coleco's ColecoVision (1982)."),
        RomRow(
            "OS7 (8K)" + (SdkRoms ? ", from the SDK's source" : ""),
            SdkRoms
                ? $"Built from the SDK's Os7.asm, the {(IsPal ? "PAL" : "NTSC")} chip's source."
                : "MAME's dump from romDirectory, RETROCORE_COLECO_ROMS or the cache's coleco-roms/extract folder."),
        new("memory", "Memory", "1 KB of RAM, 16 KB of video RAM", "The RAM repeats through $6000-$7FFF."),
        new(
            "cartridge",
            "Cartridge",
            CartridgeText(),
            "The cartridge, from $8000 up to 32K; a program loaded there goes over one that doesn't switch "
                + "banks. Over 32K, its size picks a MegaCart (16K banks, switched from three) or, at 1M or 2M, an X-in-1 "
                + "(32K games). A split-file launch is launch-only.",
            [CartridgeSlotIds.Cartridge]),
        new(
            "expansion",
            "Expansion",
            _machine.Bus.SuperGameModule is null ? "none" : "Super Game Module",
            "The launch's superGameModule: 32K of RAM over OS7 and the RAM where enabled, and an AY-3-8910."),
        new("video", "Video", VideoName, "Its interrupt is the Z80's NMI."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : _machine.Bus.SuperGameModule is null ? "SN76489A" : "SN76489A, AY-3-8910",
            "Three tones and a noise channel, at the Z80's clock divided by 16 (and the Super Game Module's three tones "
                + "and noise); the launch's sound option: speaker or off."),
        new(
            "joysticks",
            "Controllers",
            _input.Text(),
            "Typed 0-9, * and # press the first controller's keypad; a game controller's right stick turns its port's "
                + "spinner (rollerController: the first one's turns both, as the Roller Controller's ball).")
    ];

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens =>
        IsPal ? DebugScreens.WithColor : DebugScreens.WithTelevision;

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
        Tms9918.ColecoClockHertz / Tms9918.ClocksPerDot,
        Tms9918.DotsPerLine);

    private bool IsPal => _machine.Bus.Video.Model == Tms9918Model.Tms9929A;

    private string ModelName => IsPal ? "ColecoVision (PAL)" : "ColecoVision";

    private string VideoName => IsPal ? "TMS9929A" : "TMS9928A";

    // The cartridge's name, with its board and size where it switches banks.
    private string CartridgeText()
    {
        if (CartridgeName is not { } name) { return _machine.Bus.Cartridge is null ? "none" : "ROM cartridge"; }
        return _machine.Bus.Cartridge switch
        {
            { IsBanked: false } => name,
            { Kind: ColecoCartridgeKind.MegaCart } cartridge => $"{name} (MegaCart, {cartridge.Size / 1024}K)",
            { Kind: ColecoCartridgeKind.XIn1 } cartridge =>
                $"{name} (X-in-1, {cartridge.Size / ColecoCartridge.MaximumSize} games)",
            _ => name
        };
    }

    // Puts bytes in the cartridge at an offset, over what it held.
    private void LoadCartridge(int offset, ReadOnlySpan<byte> bytes)
    {
        ColecoCartridge? old = _machine.Bus.Cartridge;
        if (old is { IsBanked: true })
        {
            throw new ArgumentException(
                "A program can't go over a bank-switching cartridge; leave cartridge out to load it at $8000.");
        }

        int size = Math.Max(old?.Size ?? 0, offset + bytes.Length);
        byte[] image = new byte[size];
        for (int index = 0; index < size; index++) { image[index] = old?.Peek(index) ?? 0xFF; }
        bytes.CopyTo(image.AsSpan(offset));
        _machine.Bus.MountCartridgeOverlay(new(image));
        CartridgeName = "loaded program";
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
        ShowOnScreen();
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
