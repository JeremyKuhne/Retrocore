// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Hosting.Roms;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Coleco Adam: its Z80, SmartWriter, EOS, the RAM, a cartridge, the Data Pack drives and the disk drives, the
///  screen, the sound, the keyboard and the two hand controllers.
/// </summary>
/// <remarks>
///  <para>
///   Without a cartridge the Adam boots a disk in a disk drive or a pack in its first Data Pack drive, or else starts
///   SmartWriter; with one it starts the cartridge as a ColecoVision does. Typed keys go to the keyboard through its
///   6801, as MAME types them; game controllers hold the hand controllers' joysticks and buttons, as
///   <c>retro/joystick</c> does. A program loads into RAM wherever the memory map has RAM.
///  </para>
/// </remarks>
internal sealed partial class AdamDebugTarget
    : MachineDebugTarget<Z80Stepper<AdamDebugTarget.Core>>, IControllerTarget
{
    private const ushort EosStart = 0x6000;
    private const ushort UpperStart = 0x8000;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly AdamMachine _machine;
    private readonly byte[] _pixels;
    private readonly ColecoControllerInput _input;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal AdamDebugTarget(AdamMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);

        // The 6801s' views follow their instructions from the start, for their call stacks.
        _network = CreateNetwork();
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
    internal AdamMachine Machine => _machine;

    /// <summary>
    ///  Gets the cartridge's file names for the Machine view, or null with none.
    /// </summary>
    internal string? CartridgeName { get; private set; }

    /// <inheritdoc/>
    public override void RunCycles(int cycles)
    {
        foreach (M6801DebugProcessor view in _network) { view.PauseTracking(); }
        try
        {
            base.RunCycles(cycles);
        }
        finally
        {
            foreach (M6801DebugProcessor view in _network) { view.ResumeTracking(); }
        }
    }

    /// <inheritdoc/>
    public void ReadControllers() => _input.Read();

    /// <inheritdoc/>
    public override string ThreadName => "Adam Z80";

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
    ///   The master 6801 takes the bus for its transfers through BUSRQ, and the Z80 gives it up at the end of a
    ///   machine cycle, part way through an instruction or after its last, until the transfer ends.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Processor.IsBusReleased;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   The upper 32K, which is RAM in SmartWriter's memory map.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => UpperStart;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => AdamMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Adam";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("RAM", UpperStart, UpperStart);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As SmartWriter's memory map has them; a program can map RAM, OS7 or a cartridge in instead.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("SmartWriter ROM", 0x0000, EosStart, "rom"),
        new("EOS ROM", EosStart, UpperStart - EosStart, "rom"),
        new("RAM", UpperStart, UpperStart, "ram")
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
    ///   Bytes go into RAM, so only where the memory map has RAM now: <c>$8000</c>-<c>$FFFF</c> as SmartWriter maps
    ///   it. Bytes anywhere else are refused.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        if (address < 0 || end > 0x10000)
        {
            throw new ArgumentException(
                $"A program goes in the Adam's 64K, $0000-$FFFF; its {bytes.Length} bytes at {address} don't fit.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            ushort at = (ushort)(address + index);
            if (_machine.Bus.AreaAt(at) != AdamMemoryArea.Ram)
            {
                throw new ArgumentException(
                    $"A program goes in RAM, and ${at:X4} is {_machine.Bus.AreaAt(at)} in the memory map now; "
                        + $"it is at ${address:X4}-${end - 1:X4}.");
            }
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <summary>
    ///  Gets whether the ROMs are the SDK's build rather than dumps.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        // OS7 is ahead of SmartWriter and EOS, whose sources can have the same bytes at its addresses and are for any area.
        AddFolderModules(debug, static (_, socket) => PartsOf(socket).Where(static part => part.Area is not null));
        ColecoSdkModules.AddOs7(debug, directory, _machine.Bus.Os7, AdamMemoryArea.Os7);
        AddFolderModules(debug, static (_, socket) => PartsOf(socket).Where(static part => part.Area is null));
        ColecoSdkModules.AddEos(debug, directory, _machine.Bus.Eos);
        ColecoSdkModules.AddSmartWriter(debug, directory, _machine.Bus.SmartWriter, _machine.Bus.Eos);
        AddSmartBasic(debug, directory);
        AddFirmware(debug, directory);
    }

    // Where the debugger sees a chip. SmartWriter and EOS run from RAM too, where SmartWriter copies them.
    private static IEnumerable<RomChipPart> PartsOf(string socket)
    {
        const int Chip = 0x2000;
        return socket switch
        {
            "os7" => [new(AdamMemoryArea.Os7, 0, Chip)],
            "smartwriter-1" => [new(Area: null, 0, Chip)],
            "smartwriter-2" => [new(Area: null, Chip, Chip)],
            "smartwriter-3" => [new(Area: null, 2 * Chip, Chip)],
            "eos" => [new(Area: null, ColecoSdkModules.EosOrigin, Chip), new(Area: null, AdamRoms.SmartWriterSize, Chip, Chip)],
            "master" => Firmware(Adam6801Area.Master),
            "keyboard" => Firmware(Adam6801Area.Keyboard),
            "printer" => Firmware(Adam6801Area.Printer),
            "data-pack" => Firmware(Adam6801Area.DataPack),
            _ => [Disk(Adam6801Area.Disk1), Disk(Adam6801Area.Disk2)]
        };

        static IEnumerable<RomChipPart> Firmware(Adam6801Area area) =>
            [new(area, ColecoSdkModules.FirmwareOrigin, AdamRoms.MicrocontrollerSize)];

        static RomChipPart Disk(Adam6801Area area) => new(area, ColecoSdkModules.DiskFirmwareOrigin, AdamRoms.DiskSize);
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    /// <remarks>
    ///  <para>
    ///   The Data Pack drives, the disk drives and the printer, where the Adam has them; the cartridge goes in at
    ///   launch.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (AdamDataPackDrive drive, "insert"):
                InsertDataPack(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (AdamDataPackDrive drive, "eject"):
                drive.Eject();
                break;
            case (AdamDataPackDrive drive, "writeProtect"):
                bool locked = args.Bool("writeProtected")
                    ?? throw new ArgumentException("writeProtected is required.");

                drive.SetWriteProtected(locked);
                break;
            case (FloppyDrive drive, "insert"):
                FloppyMedia.Insert(
                    drive,
                    args.String("path") ?? throw new ArgumentException("path is required."),
                    FloppyFamily.Adam);

                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                bool diskLocked = args.Bool("writeProtected")
                    ?? throw new ArgumentException("writeProtected is required.");

                drive.SetWriteProtected(diskLocked);
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <summary>
    ///  Puts a <c>.ddp</c> image in a drive, which saves back to its file. The image is read before the pack in the
    ///  drive comes out, so a file that cannot be read leaves it in.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's path.</param>
    internal static void InsertDataPack(AdamDataPackDrive drive, string path)
    {
        path = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(path);
        AdamDataPack pack = new(bytes);
        drive.Insert(pack, path, AdamDataPackCodec.Name);
        MediaActions.Register(pack, path, new AdamDataPackCodec(), bytes);
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Adam,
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

    // The ADAMnet devices this Adam has: the master and keyboard always, the printer, Data Pack and disk drives where
    // their ROMs are.
    private string NetworkDevices()
    {
        List<string> devices = ["Master 6801", "keyboard 6801"];
        if (_machine.Bus.Printer is not null)
        {
            devices.Add("printer 6801");
        }

        if (_machine.Bus.DataPack is not null)
        {
            devices.Add("Data Pack 6801");
        }

        if (_machine.Bus.Disk is not null)
        {
            devices.Add("two disk drive 6801s");
        }

        return string.Join(", ", devices);
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", ModelName, "Z80 at 3.58 MHz", "Coleco's Adam (1983)."),
        RomRow(
            "SmartWriter (24K), EOS (16K), OS7 (8K)" + (SdkRoms ? ", from the SDK's sources" : ""),
            SdkRoms
                ? "Built from the SDK's SmartWriter.asm, Eos.asm and Os7.asm, and the 6801s' firmware from Master.asm, "
                    + "Keyboard.asm, DataPack.asm, Disk.asm and Printer.asm: revision 57, byte-identical to MAME's dumps."
                : "MAME's dumps from romDirectory, RETROCORE_COLECO_ROMS or the cache's coleco-roms/extract folder: "
                    + "SmartWriter and EOS revision 57, and the ADAMnet master's and keyboard's 6801 "
                    + "firmware, with the printer's, the Digital Data Pack controller's and the disk drives' where "
                    + "they are there."),
        new(
            "memory",
            "Memory",
            _machine.Bus.HasMemoryExpander
                ? "64 KB of RAM, 64 KB in the memory expander, 16 KB of video RAM"
                : "64 KB of RAM, 16 KB of video RAM",
            "The memory map register picks what each 32K holds. The launch's memoryExpander (on by default) puts the "
                + "64K memory expander in the right expansion slot, for the expansion RAM settings."),
        new(
            "network",
            "ADAMnet",
            NetworkDevices(),
            "Each device's 6801 runs its own firmware, at 1 MHz. The printer, where there is one, sends what it types "
                + "as text to a file named with Record, and holds it until there is one.",
            _machine.Bus.Printer is { } printer ? [printer.Output.Id] : null),
        new(
            "cartridge",
            "Cartridge",
            CartridgeName ?? "none",
            "The launch's cartridge, started as the cartridge reset switch does; without one EOS boots a disk in "
                + "a disk drive or a pack in the first Data Pack drive, or else SmartWriter starts."),
        new("video", "Video", "TMS9928A", "Its interrupt is the Z80's NMI."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "SN76489A",
            "Three tones and a noise channel, at the Z80's clock divided by 16; the launch's sound option: speaker or "
                + "off."),
        new(
            "joysticks",
            "Controllers",
            _input.Text(),
            "The hand controllers, on game controllers (a right stick turns its port's spinner); the display's "
                + "keys type on the keyboard.")
    ];

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WithTelevision;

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

    private static string ModelName => "Adam";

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
