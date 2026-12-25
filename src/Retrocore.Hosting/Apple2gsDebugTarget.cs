// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Input;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an Apple IIgs: its 65C816 over the 24-bit memory map, the screen, the keyboard, the mouse, the disk port's
///  drives and the Retrocore Block Controller.
/// </summary>
/// <remarks>
///  <para>
///   An address is a bank and an offset, <c>$FF69</c> in bank <c>$FF</c> being <c>$FFFF69</c>, and reads as the 65C816
///   would read it now, under the soft switches in banks <c>$00</c>, <c>$01</c>, <c>$E0</c> and <c>$E1</c>.
///  </para>
/// </remarks>
internal sealed partial class Apple2gsDebugTarget
    : MachineDebugTarget<W65C816Stepper<Apple2gsDebugTarget.Core>>, IRecordingTarget, IDebugCallNotes, IControllerTarget
{
    private const int TextRowCount = 24;

    // MVN and MVP move up to 64 KB, seven clocks a byte, before the next instruction boundary.
    private const int BlockMoveClocks = 7 * 0x1_0000;
    private static readonly DebugRegisters s_registers = new(W65C816Isa.Description);

    private readonly Apple2gsMachine _machine;
    private readonly Apple2gsRomVersion _version;
    private readonly byte[] _pixels = new byte[Apple2gsVideo.Width * Apple2gsVideo.Height * 4];
    private string _screen = DebugScreens.Color;
    private BatteryRamFile? _batteryRam;

    // The dot of a movement that is half a step of the mouse, 1 to the right or -1 to the left.
    private int _mouseDot;
    private ControllerMonitor? _controllers;
    private KoalaPad? _pad;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="version">Its ROM.</param>
    internal Apple2gsDebugTarget(Apple2gsMachine machine, Apple2gsRomVersion version)
        : base(machine)
    {
        _machine = machine;
        _version = version;
        _appleSoft = new(this);
        Stepper = new(new Core(machine, _appleSoft), machine.Bus.Peek);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["apple2gs/key"] = PressKey,
            ["apple2gs/mouse"] = Mouse,
            [KoalaPad.RequestName] = args => KoalaPad.Request(_pad, args),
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
    internal Apple2gsMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => "65C816";

    /// <inheritdoc/>
    public override string Cpu => W65C816Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => W65C816Isa.Set;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.Processor.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => W65C816Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override bool IsStackInPageOne => _machine.Processor.Registers.Emulation;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The program bank and the 16-bit program counter in it.
    ///  </para>
    /// </remarks>
    public override uint ProgramCounter
    {
        get => Frame.ProgramCounter;
        set
        {
            W65C816Registers registers = _machine.Processor.Registers;
            _machine.Processor.Registers = registers with
            {
                ProgramBank = (byte)(value >> 16),
                ProgramCounter = (ushort)value
            };
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => Stepper.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The keyboard microcontroller holds the reset line, for as long as its firmware does, as it starts and while
    ///   Control-Reset is down.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.IsHeldInReset;

    /// <inheritdoc/>
    public override int InstructionSteps => BlockMoveClocks + base.InstructionSteps;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   Where ProDOS 8 starts a program, past the text pages.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x2000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Apple2gsMemoryArea.FastRam;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Apple IIgs";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0x0000, 0x100);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions => Apple2gsRegions.All;

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>JSR</c> and <c>JSL</c>; an indexed indirect <c>JSR</c>'s target is not worked out. A GS/OS call's number
    ///   and parameter block address count in its length, as it returns past them.
    ///  </para>
    /// </remarks>
    public override (uint Target, int Length)? CallAt(uint address)
    {
        uint bank = address & 0xFF_0000;
        return Peek(address) switch
        {
            0x20 => (bank | Word(1), 3),
            JslOpcode => (LongOperand(address), 4 + CallParameters(address).Sum()),
            0xFC => (0, 3),
            _ => null
        };

        byte Byte(int offset) => Peek(bank | (ushort)(address + offset));
        uint Word(int offset) => (uint)(Byte(offset) | (Byte(offset + 1) << 8));
    }

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <exception cref="ArgumentException">Some of the program's addresses are not RAM now.</exception>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        for (int i = 0; i < bytes.Length; i++)
        {
            long target = (long)address + i;
            if (target is < 0 or > 0xFF_FFFF || !CanPoke((uint)target))
            {
                throw new ArgumentException($"Program must fit in the Apple IIgs's RAM; ${target:X6} is not RAM.");
            }
        }

        for (int i = 0; i < bytes.Length; i++) { Poke((uint)(address + i), bytes[i]); }
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => ((IMachine)_machine).Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (Apple2gsDisk35Drive drive, "insert"):
                Insert(drive, ImagePath());
                break;
            case (Apple2gsDisk35Drive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected());
                break;
            case (Apple2gsFloppyDrive drive, "insert"):
                Insert(drive, ImagePath());
                break;
            case (Apple2gsFloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected());
                break;
            case (Apple2Disk35Drive drive, "insert"):
                Apple2Loader.Insert(drive, ImagePath());
                break;
            case (Apple2Disk35Drive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected());
                break;
            case (Apple2FloppyDrive drive, "insert"):
                Apple2Loader.Insert(drive, ImagePath());
                break;
            case (Apple2FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected());
                break;
            case (ProFileDrive drive, "insert"):
                ProFileMedia.Insert(drive, ImagePath());
                break;
            case (ProFileDrive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected());
                break;
            case (RetrocoreBlockController storage, "insert"):
                Apple2Loader.Insert(storage, ImagePath());
                break;
            case (RetrocoreBlockController storage, "writeProtect"):
                storage.SetWriteProtected(WriteProtected());
                break;
            case (IHardDiskSlot place, _) when HardDiskMedia.Act(place, action, args):
                break;
            case (IMediumSlot slot, "eject"):
                slot.Unmount();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }

        string ImagePath() => Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
        bool WriteProtected() => args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Apple2gs,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    /// <remarks>
    ///  <para>
    ///   The rows are the text page's, in 40 or 80 columns; the graphics screens have none.
    ///  </para>
    /// </remarks>
    public override JsonObject ScreenState()
    {
        MegaII megaII = _machine.Bus.MegaII;
        bool text = (megaII.NewVideo & 0x80) == 0 && (megaII.Switches & Apple2Switches.Text) != 0;
        int columns = (megaII.Switches & Apple2Switches.Column80) != 0 ? 80 : 40;
        return new()
        {
            ["columns"] = text ? columns : 0,
            ["rows"] = (text ? TextRows(columns) : []).ToJsonArray(),
            ["video"] = VideoObject(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState(),
        ["koalaPad"] = _pad is not null
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc/>
    public string RecordingName => "The battery RAM file";

    /// <inheritdoc/>
    public void SaveRecordings() => _batteryRam?.Save(BatteryRam, onlyChanged: false);

    /// <inheritdoc/>
    public void CheckpointRecordings() => _batteryRam?.Save(BatteryRam, onlyChanged: true);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        DiskPort port = _machine.Bus.MegaII.Disks;
        List<HardwareRow> rows =
        [
            new("model", ModelName, "65C816 at 2.8 MHz", "Apple's Apple IIgs, with the model option's ROM and logic board."),
            new(
                "rom",
                "ROMs",
                _version == Apple2gsRomVersion.Rom03 ? "256 KB" : "128 KB",
                _roms is { IsBuilt: true }
                    ? "The SDK's build of the ROM, the character generator and the keyboard microcontroller's firmware."
                    : "MAME's apple2gsr1, apple2gs or apple2gsr0 set, from romDirectory, RETROCORE_IIGS_ROMS or the cache's "
                        + "apple2gs-roms/extract folder, with the keyboard microcontroller's firmware."),
            new(
                "memory",
                "Memory",
                $"{RamKilobytes} KB",
                "The logic board's fast RAM, the Mega II's 128 KB in banks $E0 and $E1, and the memory expansion card's; "
                    + "the ramKilobytes option gives the sum."),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : "speaker",
                "The launch's sound option: the speaker and the Ensoniq 5503, with any Mockingboard."),
            new(
                "disk",
                "Disk port",
                "Two 3.5-inch drives and two 5.25-inch ones",
                "The IWM's drives, which answer as slots 5 and 6. The disk35Images and disks options put disks in them, "
                    + "and diskImage a disk in the first of its size.",
                [.. port.Devices.Select(drive => drive.Id)])
        ];

        rows.Add(new(
            "serial",
            "Serial ports",
            "Z8530 SCC: the printer and modem ports, slots 1 and 2",
            "Each port sends to a file named with Record, holding what it sends until there is one, but "
                + "the printer port to the launch's printer when there is one.",
            [_machine.Bus.MegaII.PrinterPort.Device.Id, _machine.Bus.MegaII.ModemPort.Device.Id]));

        rows.Add(LaunchPrinter.SerialRow(_machine.Bus.MegaII.Printer, "the printer port"));
        rows.Add(GamePortRow());
        for (int slot = 1; slot <= LastSlot; slot++) { rows.Add(SlotRow(slot)); }
        rows.Add(new(
            "batteryRam",
            "Battery RAM",
            _batteryRam?.Path ?? "none",
            "The launch's batteryRam option: the file that keeps the Control Panel's settings between sessions, as the "
                + "battery does; saved as the session ends."));

        return rows;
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
    public override (int Width, int Height) VideoSize => (Apple2gsVideo.Width, Apple2gsVideo.Height);

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _controllers?.Dispose();
        _controllers = null;
        _machine.Bus.MegaII.GamePort.Release();
    }

    private string ModelName => _version switch
    {
        Apple2gsRomVersion.Rom03 => "Apple IIgs, ROM 03",
        Apple2gsRomVersion.Rom01 => "Apple IIgs, ROM 01",
        _ => "Apple IIgs, ROM 00"
    };

    private int RamKilobytes => (_machine.Bus.FastRam.Length + _machine.Bus.MegaII.Ram.Length) / 1024;

    private Span<byte> BatteryRam => _machine.Bus.MegaII.Vgc.RealTimeClock.Ram;

    // Reads the controllers into the game port, unless the launch's controllers is false.
    private void StartControllers(JsonObject args)
    {
        if (args.Bool("controllers") ?? true) { ReadControllers(); }
    }

    /// <inheritdoc/>
    public void ReadControllers()
    {
        // The game port's two connectors share its lines, so nothing else drives it with the pad there.
        if (_pad is null) { _controllers ??= new(states => _machine.Bus.MegaII.GamePort.Apply(states)); }
    }

    private void ConnectPad() => _pad = Apple2DebugTarget.Pad(_machine.Bus.MegaII.GamePort);

    private HardwareRow GamePortRow() => Apple2DebugTarget.GamePortRow(_controllers, _pad);

    // The image is read before the disk in the drive comes out, so a file that cannot be read leaves it in.
    private static void Insert(Apple2gsDisk35Drive drive, string path)
    {
        byte[] bytes = KryoFluxImage.ReadFile(path, out byte[] own);
        if (AppleFlux.LoadDisk35(bytes, Path.GetExtension(path)) is { } flux)
        {
            MediaActions.Register(flux.Disk, path, codec: null, own);
            drive.Insert(flux.Disk, path, flux.Format);
            return;
        }

        if (RecordedDisk35.IsImage(bytes))
        {
            RecordedDisk35 recorded = RecordedDisk35.Load(bytes, writable: true);
            if (recorded.IsMfm)
            {
                throw new ArgumentException($"{drive.Info.Name} reads Apple's 400K and 800K disks; {path} is an MFM one.");
            }

            RecordedDisk35Codec tracks = new(recorded.IsMoof);
            MediaActions.Register(recorded, path, tracks, bytes);
            drive.Insert(recorded, path, tracks.Format);
            return;
        }

        Disk35Disk disk = Disk35Disk.Load(bytes);
        if (disk.IsMfm)
        {
            throw new ArgumentException($"{drive.Info.Name} reads Apple's 400K and 800K disks; {path} is an MFM one.");
        }

        BlockImageCodec? codec = BlockImageCodec.ForImage(bytes, Path.GetExtension(path));
        MediaActions.Register(disk, path, codec, bytes);
        drive.Insert(disk, path, codec?.Format ?? "PO");
    }

    private static void Insert(Apple2gsFloppyDrive drive, string path)
    {
        byte[] bytes = KryoFluxImage.ReadFile(path, out byte[] own);
        LoadedDisk loaded = DiskIIImage.Load(bytes, Path.GetExtension(path), writable: true);
        MediaActions.Register(loaded.Disk, path, loaded.Codec, own);
        drive.Insert(loaded.Disk, path, loaded.Format);
    }

    // The text page as characters: page 1's or 2's bytes, the odd columns' in bank $E0 and with 80 columns the even
    // ones' in bank $E1.
    private string[] TextRows(int columns)
    {
        MegaII megaII = _machine.Bus.MegaII;
        Apple2Switches switches = megaII.Switches;
        bool alternate = (switches & Apple2Switches.AlternateCharacters) != 0;
        bool page2 = (switches & (Apple2Switches.Page2 | Apple2Switches.Store80)) == Apple2Switches.Page2;
        string[] rows = new string[TextRowCount];
        Span<char> line = stackalloc char[columns];
        for (int row = 0; row < rows.Length; row++)
        {
            int start = (page2 ? 0x800 : 0x400) + ((row & 7) * 0x80) + ((row >> 3) * 40);
            for (int column = 0; column < columns; column++)
            {
                int address = columns == 40 ? start + column : start + (column >> 1) + ((column & 1) == 0 ? Apple2gsBus.BankSize : 0);
                line[column] = Character(megaII.Ram[address], alternate);
            }

            rows[row] = new(line);
        }

        return rows;
    }

    // A screen code's character: codes below $40 are inverse, $40-$7F flash, or with the alternate characters are
    // MouseText and inverse lowercase.
    private static char Character(byte code, bool alternate) => code switch
    {
        >= 0x40 and < 0x60 when alternate => '\uFFFD',
        >= 0x60 and < 0x80 when !alternate => (char)(code - 0x40),
        _ => (code & 0x7F) < 0x20 ? (char)((code & 0x7F) + 0x40) : (char)(code & 0x7F)
    };

    // apple2gs/key: presses or releases a key of the Apple Desktop Bus keyboard by its code, or with releaseAll lets go
    // of every key.
    private JsonObject PressKey(JsonObject args)
    {
        const byte LastKey = 0x7F;
        if (args.Bool("releaseAll") ?? false)
        {
            for (byte key = 0; key <= LastKey; key++) { _machine.Keyboard?.SetKey(key, down: false); }
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        if (code is < 0 or > LastKey) { throw new ArgumentException("code must be 0 to 127."); }
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        _machine.Keyboard?.SetKey((byte)code, pressed);
        return [];
    }

    // apple2gs/mouse: moves the mouse by dx of the frame's dots right and dy lines down, and sets its button when
    // pressed is given. A step of the mouse moves the Toolbox's pointer by one of the screen's own dots, which are two
    // of the frame's but in the 640-dot mode.
    private JsonObject Mouse(JsonObject args)
    {
        if (_machine.Mouse is not { } mouse) { return []; }
        int across = args.Int("dx") ?? 0;
        if (!_machine.Bus.Video.ShowsNarrowDots)
        {
            across += _mouseDot;
            _mouseDot = across % 2;
            across /= 2;
        }

        mouse.Move(across, args.Int("dy") ?? 0);
        if (args.Bool("pressed") is { } pressed) { mouse.Button = pressed; }
        return [];
    }

    // retro/media: acts on a drive by its id.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string? id = args.String("device");
        IDevice device = InstalledDevices.FirstOrDefault(device => device.Id == id)
            ?? throw new ArgumentException($"device must be one of {string.Join(", ", InstalledDevices.Select(device => device.Id))}.");

        // The host keeps a changed disk for Undo only after the machine has acted.
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState()
    {
        JsonArray disks = [];
        foreach (IDiskDrive drive in _machine.Bus.MegaII.Disks.Devices.OfType<IDiskDrive>())
        {
            disks.Add((JsonNode)new JsonObject
            {
                ["device"] = drive.Id,
                ["path"] = drive.Media?.Label,
                ["mounted"] = drive.Media is not null,
                ["track"] = drive.Head.Track,
                ["selected"] = drive.Head.Selected
            });
        }

        return new() { ["disks"] = disks };
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = Apple2gsVideo.Width,
        ["height"] = Apple2gsVideo.Height,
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
