// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using Retrocore.Media.NorthStar;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A Processor Technology Sol-20 or Sol-10 under the debugger: the 8080A, personality ROM (<c>$C000</c>–<c>$C7FF</c>),
///  1 KB system RAM (<c>$C800</c>–<c>$CBFF</c>), 1 KB display RAM (<c>$CC00</c>–<c>$CFFF</c>), S-100 RAM on the Sol-20,
///  two CUTS cassette recorders, serial port, and parallel printer port.
/// </summary>
internal sealed partial class SolDebugTarget : MachineDebugTarget<I8080Stepper<SolDebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);

    private readonly SolMachine _machine;
    private readonly NorthStarController? _northStar;
    private readonly NorthStarDoubleDensityController? _northStarDoubleDensity;
    private readonly HeliosController? _helios;
    private readonly byte[] _pixels = new byte[SolTiming.ActiveWidth * SolTiming.ActiveHeight * 4];
    private readonly string _personality;
    private string _screen = DebugScreens.White;

    /// <summary>
    ///  Wraps a Sol machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="personality">The display name of the fitted personality module ROM.</param>
    internal SolDebugTarget(SolMachine machine, string personality = "SOLOS")
        : base(machine)
    {
        _machine = machine;
        _northStar = machine.Cards.OfType<NorthStarController>().FirstOrDefault();
        _northStarDoubleDensity = machine.Cards.OfType<NorthStarDoubleDensityController>().FirstOrDefault();
        _helios = machine.Cards.OfType<HeliosController>().FirstOrDefault();
        _personality = personality;
        Stepper = new(new Core(machine), this, is8085: false);
        Chips = CreateChips();
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = _ => VideoFrame(),
            ["retro/media"] = Media,
            ["sol/key"] = HandleKey
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal SolMachine Machine => _machine;

    /// <summary>
    ///  Gets the display name of the fitted personality module ROM.
    /// </summary>
    internal string PersonalityName => _personality;

    private string ModelName => _machine.Configuration.Model == SolModel.Sol10 ? "Sol-10" : "Sol-20";

    /// <inheritdoc cref="IDisplay.FramesPerSecond"/>
    public override double FramesPerSecond => SolTiming.CrystalRate.Hertz / SolTiming.DotsPerFrame;

    /// <inheritdoc/>
    public override string ThreadName => $"{ModelName} 8080A";

    /// <inheritdoc/>
    public override string Cpu => I8080Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8080Isa.InstructionSet;

    /// <inheritdoc/>
    public override bool HasPorts => true;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => AltairDebugTarget.FrameOf(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    /// <remarks>
    ///  Setting PC to a non-zero address expires the post-reset 4-<c>DBIN</c> <c>PHANTOM</c> swap so jumping straight
    ///  to a loaded program at <c>$0100</c> or <c>$CAB4</c> executes RAM instead of the personality ROM.
    /// </remarks>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set
        {
            if (value != 0) { EndPhantom(); }
            _machine.Processor.Registers = _machine.Processor.Registers with { PC = (ushort)value };
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    public override bool IsHeld => _machine.Processor.IsHolding || _machine.Processor.IsHeld;

    /// <summary>
    ///  Gets whether the fitted personality module ROM was built from the SDK's source rather than loaded from a dump.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <summary>
    ///  Gets whether the fitted North Star MDS-A or MDS-A-D boot PROM was built from the SDK's source rather than
    ///  loaded from a dump; <see langword="false"/> without a controller.
    /// </summary>
    internal bool SdkCardProm { get; init; }

    /// <summary>
    ///  Gets the disk drive currently performing I/O (North Star MDS-A or Helios II), or <see langword="null"/> when
    ///  idle.
    /// </summary>
    /// <remarks>
    ///  North Star's software waits about a second for the motors before selecting a drive; those waits count against
    ///  drive 1 when it holds a disk.
    /// </remarks>
    internal IDiskDrive? ActiveDisk
    {
        get
        {
            if (_northStarDoubleDensity is { IsBusy: true, MotorOn: true } dd)
            {
                NorthStarDrive drive = dd.Selected ?? dd.Drives[0];
                return drive.Disk is null ? null : drive;
            }

            if (_northStar is { IsBusy: true, MotorOn: true } sd)
            {
                NorthStarDrive drive = sd.Selected ?? sd.Drives[0];
                return drive.Disk is null ? null : drive;
            }

            if (_helios is { IsBusy: true } helios && helios.SelectedDrive is { Disk: not null } heliosDrive)
            {
                return heliosDrive;
            }

            return null;
        }
    }

    private bool HasNorthStar => _northStar is not null || _northStarDoubleDensity is not null;

    private IReadOnlyList<NorthStarDrive> DiskDrives => _northStarDoubleDensity?.Drives ?? _northStar?.Drives ?? [];

    /// <inheritdoc/>
    public override bool Accelerated =>
        (FastCassette && (_machine.Cassette.Tape1Motor || _machine.Cassette.Tape2Motor))
            || (FastDisk && ActiveDisk is not null);

    /// <summary>
    ///  Gets or sets whether the machine runs as fast as it can while a cassette recorder motor is energized.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the machine runs as fast as it can while a disk drive is active.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => _machine.Configuration.Model == SolModel.Sol20
        ? (int)SolKey.KeypadPlus
        : (int)SolKey.Clear;

    /// <inheritdoc cref="IInputService.Key"/>
    public override bool Key(int code)
    {
        if (code < (int)SolKey.Escape)
        {
            return base.Key(code);
        }

        if (!Enum.IsDefined((SolKey)code))
        {
            return false;
        }

        SolKey key = (SolKey)code;
        if (!_machine.Keyboard.HasKey(key))
        {
            return false;
        }

        if (key == SolKey.Break)
        {
            _machine.Keyboard.Press(key);
            _machine.Serial.SendBreakPulse();
            _machine.Keyboard.Release(key);
            return true;
        }

        bool pressed = _machine.Keyboard.Press(key);
        _machine.Keyboard.Release(key);
        return pressed;
    }

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  With S-100 RAM fitted, programs load at <c>$0100</c>. On a Sol-10 (or a 0 KB Sol-20), SOLOS reserves
    ///  <c>$C800</c>–<c>$CAB3</c> for its variables and file buffers, so user programs load at <c>UserArea</c>
    ///  (<c>$CAB4</c>, <c>SolosEquates.asm</c>).
    /// </remarks>
    public override int DefaultLoadAddress =>
        _machine.Configuration.EffectiveRamKilobytes > 0 ? 0x0100 : SolBus.SystemRamBase + 0x02B4;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea =>
        _machine.Configuration.EffectiveRamKilobytes > 0 ? SolMemoryArea.Ram : SolMemoryArea.SystemRam;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Sol";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope =>
        ("SOLOS system RAM", SolBus.SystemRamBase, 256);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions
    {
        get
        {
            List<DebugRegion> regions = [];
            int ramKilobytes = _machine.Configuration.EffectiveRamKilobytes;
            if (ramKilobytes > 0)
            {
                regions.Add(new("S-100 RAM", 0x0000, ramKilobytes * 1024, "ram"));
            }

            int romSize = _machine.Roms.IsOneKilobytePersonality
                ? SolRoms.HalfPersonalitySize
                : SolBus.PersonalitySize;

            regions.Add(new("Personality ROM", SolBus.PersonalityBase, romSize, "rom"));
            regions.Add(new("System RAM", SolBus.SystemRamBase, SolBus.SystemRamSize, "ram"));
            regions.Add(new(
                "Display RAM",
                SolBus.DisplayRamBase,
                SolBus.DisplayRamSize,
                "video",
                DebugRegion.Rows(SolTiming.ActiveColumns)));

            if (_northStarDoubleDensity is not null)
            {
                regions.Add(new(
                    "North Star PROM",
                    NorthStarDoubleDensityController.BootAddress,
                    NorthStarDoubleDensityController.PromSize,
                    "rom"));

                regions.Add(new("North Star I/O", NorthStarDoubleDensityController.WritePage, 0x300, "io"));
            }
            else if (_northStar is not null)
            {
                regions.Add(new("North Star empty PROM", NorthStarController.Address, 0x0100, "rom"));
                regions.Add(new(
                    "North Star PROM",
                    NorthStarController.BootAddress,
                    NorthStarController.PromSize,
                    "rom"));

                regions.Add(new("North Star I/O", NorthStarController.Address + 0x200, 0x200, "io"));
            }

            return regions;
        }
    }

    /// <inheritdoc cref="IDeviceService.Chips"/>
    public override IReadOnlyList<DebugChip> Chips { get; }

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WhiteMonochrome;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc/>
    public override ICharacterSet? CharacterSet => _machine.Display;

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Display.Width, _machine.Display.Height);

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Display.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name != "PSW" ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => I8080CallStack.CallAt(this, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        int ramBytes = _machine.Configuration.EffectiveRamKilobytes * 1024;
        bool inS100Ram = ramBytes > 0 && address >= 0 && end <= ramBytes;
        bool inSystemRam = address >= SolBus.SystemRamBase && end <= SolBus.SystemRamBase + SolBus.SystemRamSize;
        if (!inS100Ram && !inSystemRam)
        {
            string range = ramBytes > 0
                ? $"S-100 RAM ($0000-${ramBytes - 1:X4}) or system RAM ($C800-$CBFF)"
                : "system RAM ($C800-$CBFF)";

            throw new ArgumentException(
                $"Program must fit in {range}; {bytes.Length} bytes at ${address:X4} do not fit.");
        }

        EndPhantom();
        for (int index = 0; index < bytes.Length; index++)
        {
            Poke((uint)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (hardware, socket) => socket switch
        {
            "personality" => [new(SolMemoryArea.PersonalityRom, SolBus.PersonalityBase, SolBus.PersonalitySize)],
            _ when hardware == "north-star-mds-a-d" =>
                [new(SolMemoryArea.CardRom, NorthStarDoubleDensityController.BootAddress, NorthStarDoubleDensityController.PromSize)],
            _ => [new(SolMemoryArea.CardRom, NorthStarController.BootAddress, NorthStarController.PromSize)]
        });

        SolSdkModules.Add(debug, directory, _machine.Roms.Personality.Span);
        if (_northStarDoubleDensity is not null)
        {
            SolSdkModules.AddNorthStar(debug, directory, _northStarDoubleDensity);
        }
        else if (_northStar is not null)
        {
            SolSdkModules.AddNorthStar(debug, directory, _northStar);
        }
    }

    /// <inheritdoc/>
    public override void Reset()
    {
        base.Reset();
        Stepper.Forget();
    }

    /// <summary>
    ///  Runs the machine from power-on for the given emulated seconds, ending on an instruction boundary so SOLOS
    ///  initializes its stack, display RAM, and pseudo-ports before a program loads.
    /// </summary>
    /// <param name="seconds">The emulated seconds to run.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * ClockHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Advances the machine up to <paramref name="maxCycles"/> T-states while Recorder 1's motor remains on,
    ///  stopping on the instruction boundary where the motor turns off so callers can step exact boundaries to an
    ///  entry address.
    /// </summary>
    /// <param name="maxCycles">Maximum T-states to run.</param>
    /// <returns>The T-states executed.</returns>
    internal int RunTapeBootCycles(int maxCycles)
    {
        ulong start = CycleCount;
        ulong end = start + (ulong)Math.Max(0, maxCycles);
        while (CycleCount < end && _machine.Cassette.Tape1Motor)
        {
            _machine.StepCycle();
        }

        while (!_machine.Processor.IsInstructionBoundary)
        {
            _machine.StepCycle();
        }

        if (!_machine.Cassette.Tape1Motor)
        {
            Stepper.Forget();
        }

        return (int)(CycleCount - start);
    }

    /// <summary>
    ///  Presses or releases a physical key on the Sol's capacitive keyboard, routing any <c>UPPER CASE</c> +
    ///  <c>REPEAT</c> hardware restart through <see cref="Reset"/>.
    /// </summary>
    /// <param name="key">The physical key.</param>
    /// <param name="down">Whether the key is pressed.</param>
    /// <returns>Whether the action triggered a hardware restart.</returns>
    internal bool PressKey(SolKey key, bool down)
    {
        bool wasBothHeld = _machine.Keyboard.IsHeld(SolKey.UpperCase)
            && _machine.Keyboard.IsHeld(SolKey.Repeat);

        if (down)
        {
            _machine.Keyboard.Press(key);
        }
        else
        {
            _machine.Keyboard.Release(key);
        }

        bool restarted = down
            && !wasBothHeld
            && key is SolKey.UpperCase or SolKey.Repeat
            && _machine.Keyboard.IsHeld(SolKey.UpperCase)
            && _machine.Keyboard.IsHeld(SolKey.Repeat);

        if (restarted)
        {
            Reset();
        }

        return restarted;
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Sol,
        ["model"] = ModelName,
        ["personality"] = _personality,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = SolTiming.ActiveColumns,
        ["rows"] = ScreenLines().ToJsonArray(),
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    private HardwareRow PersonalityRow(int romBytes)
    {
        const string Id = "personality";
        const string Label = "Personality module";
        string text = $"{_personality} ({romBytes / 1024} KB) at $C000{(SdkRoms ? ", from the SDK's source" : "")}";
        const string Dump = "The launch's personality or rom option, and roms (auto, sdk or dumps): SOLOS can be built from the SDK's "
            + "Solos.asm source without a dump.";

        // The disk controller's PROM can come from the ROM library beside a dump of the module.
        bool isFromLibrary = RomSelections.Any(roms => roms.Chips.Any(chip => chip.Socket.Id == Id));
        return isFromLibrary ? RomRow(Id, Label, text, Dump) : new(Id, Label, text, Dump);
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        SolConfiguration configuration = _machine.Configuration;
        int ramKilobytes = configuration.EffectiveRamKilobytes;
        int romBytes = _machine.Roms.IsOneKilobytePersonality
            ? SolRoms.HalfPersonalitySize
            : SolBus.PersonalitySize;

        string characterSet = configuration.CharacterSet == SolCharacterSet.Mcm6575 ? "MCM6575" : "MCM6574";
        string serialFormat = $"{configuration.SerialDataBits}"
            + (configuration.SerialParity switch
            {
                SolSerialParity.Even => "E",
                SolSerialParity.Odd => "O",
                _ => "N"
            })
            + $"{configuration.SerialStopBits}";

        return
        [
            new(
                "model",
                ModelName,
                "8080A at 2.045 MHz",
                configuration.Model == SolModel.Sol10
                    ? "Processor Technology's standalone Sol-10 Terminal Computer with no S-100 expansion slots."
                    : "Processor Technology's Sol-20 Terminal Computer with five S-100 expansion slots."),
            PersonalityRow(romBytes),
            new(
                "memory",
                "Memory",
                ramKilobytes > 0
                    ? $"{ramKilobytes} KB S-100 RAM at $0000, 1 KB system RAM at $C800"
                    : "1 KB system RAM at $C800 (no S-100 RAM)",
                "The launch's ramKilobytes option: 0 to 48 on the Sol-20, 0 on the Sol-10."),
            new(
                "display",
                "Display",
                $"64x16 ({characterSet}), {configuration.Cursor.ToString().ToLowerInvariant()} cursor",
                "1 KB display RAM at $CC00, port $FE scroll and timing status. Launch options: characterSet, cursor, "
                    + "blankControlCharacters, reverseVideo and screen."),
            new(
                "keyboard",
                "Keyboard",
                configuration.UpperCase ? "Capacitive, UPPER CASE latched" : "Capacitive",
                "Port $FC data with ready bit 0 (active-low) on port $FA. Launch option: upperCase."),
            new(
                "serial",
                "Serial port",
                $"{configuration.SerialBaudRate} baud {serialFormat}"
                    + (configuration.SerialHalfDuplex ? ", half-duplex" : ""),
                "IM6402 UART at ports $F8 and $F9. Launch options: serialBaudRate (or baudRate), serialDataBits, "
                    + "serialParity, serialStopBits and serialHalfDuplex.",
                [_machine.Serial.Device.Id]),
            new(
                "parallel",
                "Parallel port",
                _machine.Parallel.Cable.Printer?.Device.Info.Name ?? "Ready",
                "8-bit parallel interface at ports $FA and $FD. Launch option: printer.",
                [_machine.Parallel.Device.Id]),
            new(
                "cassette",
                "CUTS cassette",
                CassetteSummary(),
                "1200/300-baud FSK interface at ports $FA and $FB with Recorders 1 and 2 (.wav, .svt and .ent tapes). "
                    + "Launch options: cassette1 (or cassette), cassette2 and fastCassette.",
                [_machine.Cassette1.Id, _machine.Cassette2.Id]),
            .. DiskRow(configuration),
            new(
                "switches",
                "Sense switches",
                $"S2 = ${configuration.SenseSwitches:X2}",
                "Read by IN $FF; an open switch reads 1 and a closed switch reads 0. "
                    + "Launch option: senseSwitches (or switches).")
        ];
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (SolCassetteDrive drive, "insert"):
                InsertTape(drive, args.String("path"));
                break;
            case (SolCassetteDrive drive, "record"):
                (LevelTape blank, string written) = TapeMedia.RecordLevels(drive, args);
                drive.Eject();
                drive.Record(blank, written);
                break;
            case (SolCassetteDrive drive, "eject"):
                drive.Eject();
                break;
            case (NorthStarDrive drive, "insert"):
                InsertDisk(drive, args.String("path"));
                break;
            case (NorthStarDrive drive, "eject"):
                drive.Eject();
                break;
            case (NorthStarDrive drive, "writeProtect"):
                bool writeProtected = args.Bool("writeProtected")
                    ?? throw new ArgumentException("writeProtected is required.");

                drive.SetWriteProtected(writeProtected);
                break;
            case (HeliosDrive drive, "insert"):
                InsertHeliosDisk(drive, args.String("path"));
                break;
            case (HeliosDrive drive, "eject"):
                drive.Eject();
                break;
            case (HeliosDrive drive, "writeProtect"):
                bool heliosProtected = args.Bool("writeProtected")
                    ?? throw new ArgumentException("writeProtected is required.");

                drive.SetWriteProtected(heliosProtected);
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private static void InsertDisk(NorthStarDrive drive, string? path)
    {
        string full = Path.GetFullPath(path ?? throw new ArgumentException("path is required."));
        byte[] bytes = File.ReadAllBytes(full);
        (NorthStarDisk disk, NorthStarDiskCodec codec) = drive.AllowsDoubleDensity
            ? NorthStarDiskCodec.LoadAny(bytes)
            : NorthStarDiskCodec.Load(bytes);

        drive.Eject();
        drive.Insert(disk, full, codec.Format);
        MediaActions.Register(disk, full, codec, bytes);
    }

    private static void InsertHeliosDisk(HeliosDrive drive, string? path)
    {
        string full = Path.GetFullPath(path ?? throw new ArgumentException("path is required."));
        (byte[] bytes, _) = PackedImage.ReadFile(full);
        (HeliosDisk disk, HeliosDiskCodec codec) = HeliosDiskCodec.Load(bytes);
        bool isPacked = PackedImage.IsPacked(full);
        if (isPacked)
        {
            disk.IsWriteProtected = true;
        }

        drive.Eject();
        drive.Insert(disk, full, codec.Format);
        MediaActions.Register(disk, full, isPacked ? null : codec, bytes);
    }

    private static void LoadDisk(NorthStarDrive drive, string path)
    {
        if (!File.Exists(path))
        {
            throw new ArgumentException($"The disk {path} doesn't exist.");
        }

        try
        {
            InsertDisk(drive, path);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The disk {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    private static void LoadHeliosDisk(HeliosDrive drive, string path)
    {
        if (!File.Exists(path))
        {
            throw new ArgumentException($"The disk {path} doesn't exist.");
        }

        try
        {
            InsertHeliosDisk(drive, path);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The disk {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    private HardwareRow[] DiskRow(SolConfiguration configuration)
    {
        if (configuration.Model != SolModel.Sol20)
        {
            return [];
        }

        if (_northStarDoubleDensity is not null)
        {
            return
            [
                new(
                    "disk",
                    "North Star MDS-A-D",
                    "Floppy controller at $E800-$EBFF, 4 5.25-inch drives",
                    "Its boot PROM at $E800 starts drive 1 (EXEC E800)"
                        + (SdkCardProm ? ", from the SDK's source." : "."),
                    [.. _northStarDoubleDensity.Drives.Select(drive => drive.Id)])
            ];
        }

        if (_helios is not null)
        {
            return
            [
                new(
                    "disk",
                    "Disk controller",
                    "Helios II at ports $F0-$F7",
                    "The launch's diskController option (helios) and disks (.raw or .zip images). "
                        + "Boot PTDOS from BOOTLOAD with its disk bootstrap.",
                    [.. _helios.Drives.Select(drive => drive.Id)])
            ];
        }

        if (_northStar is not null)
        {
            return
            [
                new(
                    "disk",
                    "Disk controller",
                    "North Star MDS-A at $E800",
                    "The launch's diskController option (northStar) and disks (.nsi images). Boot drive 1 from "
                        + "SOLOS with EXEC E900"
                        + (SdkCardProm ? " (PROM built from the SDK's source)." : "."),
                    [.. _northStar.Drives.Select(drive => drive.Id)])
            ];
        }

        return
        [
            new(
                "disk",
                "Disk controller",
                "none",
                "The launch's diskController option (northStar with EXEC E900, northStarDoubleDensity with "
                    + "EXEC E800, or helios with BOOTLOAD) and disks (.nsi or .raw images).")
        ];
    }

    private static void InsertTape(SolCassetteDrive drive, string? path)
    {
        string full = Path.GetFullPath(path ?? throw new ArgumentException("path is required."));
        byte[] bytes = File.ReadAllBytes(full);
        string extension = Path.GetExtension(full);

        if (extension.Equals(".ent", StringComparison.OrdinalIgnoreCase))
        {
            LevelTape tape = SolTextTape.FromEnt(bytes, Path.GetFileNameWithoutExtension(full));
            tape.IsWriteProtected = true;
            MediaActions.Register(tape, full, codec: null, bytes);
            drive.Eject();
            drive.Play(tape, full, "ENT");
            return;
        }

        if (extension.Equals(".svt", StringComparison.OrdinalIgnoreCase))
        {
            LevelTape tape = SolTextTape.FromSvt(bytes);
            tape.IsWriteProtected = true;
            MediaActions.Register(tape, full, codec: null, bytes);
            drive.Eject();
            drive.Play(tape, full, "SVT");
            return;
        }

        if (!WaveFile.IsWave(bytes))
        {
            throw new ArgumentException($"The tape {full} must be a .wav, .svt or .ent tape.");
        }

        LevelTape waveTape = LevelTape.FromWave(bytes);
        waveTape.IsWriteProtected = true;
        MediaActions.Register(waveTape, full, new LevelTapeCodec(), bytes);
        drive.Eject();
        drive.Play(waveTape, full, LevelTapeCodec.Name);
    }

    private static void LoadTape(SolCassetteDrive drive, string path)
    {
        if (!File.Exists(path))
        {
            throw new ArgumentException($"The tape {path} doesn't exist.");
        }

        try
        {
            InsertTape(drive, path);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The tape {path} cannot be loaded: {exception.Message}", exception);
        }
    }

    private void EndPhantom()
    {
        // While PHANTOM is active, $C000 falls through to unmapped S-100 space (no side effects).
        while (_machine.Bus.IsPhantomActive)
        {
            _ = _machine.Bus.Read(SolBus.PersonalityBase);
        }
    }

    private string[] ScreenLines() =>
        [.. Enumerable.Range(0, SolTiming.ActiveRows).Select(_machine.Display.Line)];

    private string CassetteSummary()
    {
        string mode = _machine.Cassette.SlowSpeed ? "300 baud" : "1200 baud";
        string t1 = _machine.Cassette1.Tape is null ? "empty" : Path.GetFileName(_machine.Cassette1.Media?.Label ?? "");
        string t2 = _machine.Cassette2.Tape is null ? "empty" : Path.GetFileName(_machine.Cassette2.Media?.Label ?? "");
        return $"{mode}; Tape 1: {t1}, Tape 2: {t2}";
    }

    private DebugChip[] CreateChips() =>
    [
        new(
            "Display",
            () => $"Top ${_machine.Display.TopRow:X}, first ${_machine.Display.FirstDisplayedRow:X}, "
                + $"$FE=${_machine.Display.Status:X2}",
            () =>
            [
                new("$FE Status", $"${_machine.Display.Status:X2} "
                    + $"(OK SCR={(_machine.Display.ScrollTimerRunning ? 1 : 0)}, "
                    + $"SCAN ADV={(_machine.Display.IsScanAdvance ? 1 : 0)})"),
                new("TopRow", $"${_machine.Display.TopRow:X} ({_machine.Display.TopRow})"),
                new("FirstDisplayedRow", $"${_machine.Display.FirstDisplayedRow:X} "
                    + $"({_machine.Display.FirstDisplayedRow})"),
                new("Options", $"reverse={_machine.Display.ReverseVideo}, "
                    + $"blankCtrl={_machine.Display.BlankControlCharacters}, cursor={_machine.Display.Cursor}")
            ]),
        new(
            "Keyboard",
            () => $"$FC=${_machine.Keyboard.Data:X2}, ready={(_machine.Keyboard.KeyReady ? 1 : 0)}",
            () =>
            [
                new("$FC Data", $"${_machine.Keyboard.Data:X2}"),
                new("KeyReady", _machine.Keyboard.KeyReady ? "1 (KDR low)" : "0 (KDR high)"),
                new("ShiftLock", _machine.Keyboard.ShiftLock ? "on" : "off"),
                new("UpperCase", _machine.Keyboard.UpperCase ? "on" : "off"),
                new("Local", _machine.Keyboard.Local ? "on" : "off"),
                new("BreakHeld", _machine.Keyboard.BreakHeld ? "on" : "off")
            ]),
        new(
            "Serial",
            () => $"$F8=${_machine.Serial.Status:X2}, {_machine.Serial.BaudRate} baud",
            () =>
            [
                new("$F8 Status", $"${_machine.Serial.Status:X2} "
                    + $"(CD={(_machine.Serial.CarrierDetect ? 1 : 0)}, "
                    + $"DSR={(_machine.Serial.DataSetReady ? 1 : 0)}, "
                    + $"CTS={(_machine.Serial.ClearToSend ? 1 : 0)})"),
                new("$F8 Control", $"${_machine.Serial.Control:X2} "
                    + $"(RTS={(_machine.Serial.RequestToSend ? 1 : 0)})"),
                new("$F9 Data", $"in=${_machine.Serial.PeekData():X2}, out=${_machine.Bus.SerialLastData:X2}"),
                new("HalfDuplex", _machine.Serial.HalfDuplex ? "on" : "off")
            ]),
        new(
            "Parallel",
            () => $"$FD out=${_machine.Parallel.Output:X2}, in=${_machine.Parallel.PeekData():X2}",
            () =>
            [
                new("$FD Output", $"${_machine.Parallel.Output:X2}"),
                new("$FD Input", $"${_machine.Parallel.PeekData():X2}"),
                new("Connected", _machine.Parallel.Connected ? "yes" : "no"),
                new("Handshake", $"PDR={(_machine.Parallel.InputReady ? 0 : 1)}, "
                    + $"PXDR={(_machine.Parallel.OutputReady ? 0 : 1)}, "
                    + $"PIE={(_machine.Parallel.InputEnable ? 1 : 0)}, "
                    + $"PUS={(_machine.Parallel.UnitSelect ? 1 : 0)}")
            ]),
        new(
            "Cassette",
            () => $"{(_machine.Cassette.SlowSpeed ? 300 : 1200)} baud, "
                + $"T1={(_machine.Cassette.Tape1Motor ? "on" : "off")}, "
                + $"T2={(_machine.Cassette.Tape2Motor ? "on" : "off")}",
            () =>
            [
                new("$FA Control", $"${_machine.Bus.TapeControl:X2}"),
                new("$FB Data", $"in=${_machine.Cassette.PeekData():X2}, out=${_machine.Bus.TapeLastData:X2}"),
                new("Status", $"TDR={(_machine.Cassette.DataReady ? 1 : 0)}, "
                    + $"TTBE={(_machine.Cassette.TransmitBufferEmpty ? 1 : 0)}, "
                    + $"TFE={(_machine.Cassette.FramingError ? 1 : 0)}, "
                    + $"TOE={(_machine.Cassette.OverrunError ? 1 : 0)}"),
                new("Tape 1", _machine.Cassette1.Tape is null
                    ? "empty"
                    : $"{_machine.Cassette1.Mode}, {_machine.Cassette1.Position}/{_machine.Cassette1.Length}"),
                new("Tape 2", _machine.Cassette2.Tape is null
                    ? "empty"
                    : $"{_machine.Cassette2.Mode}, {_machine.Cassette2.Position}/{_machine.Cassette2.Length}")
            ]),
        new(
            "System",
            () => $"$FA=${_machine.Bus.PeekPort(SolBus.SystemStatusPort):X2}, "
                + $"$FF=${_machine.Configuration.SenseSwitches:X2}, "
                + $"PHANTOM={(_machine.Bus.IsPhantomActive ? _machine.Bus.PhantomReadsRemaining : 0)}",
            () =>
            [
                new("$FA System status", $"${_machine.Bus.PeekPort(SolBus.SystemStatusPort):X2}"),
                new("$FF Sense switches", $"${_machine.Configuration.SenseSwitches:X2}"),
                new("PHANTOM", _machine.Bus.IsPhantomActive
                    ? $"active ({_machine.Bus.PhantomReadsRemaining} reads remaining)"
                    : "inactive")
            ]),
        .. HeliosChips()
    ];

    private DebugChip[] HeliosChips() => _helios is null
        ? []
        :
        [
            new(
                "Helios II",
                () => $"$F0=${_helios.PeekPort(HeliosController.StatusPort):X2}, "
                    + $"unit={_helios.SelectedDrive?.Unit ?? -1}, "
                    + $"trk={_helios.SelectedDrive?.Track ?? 0}, sec={_helios.CurrentSector}",
                () =>
                [
                    new("$F0 Status", $"${_helios.PeekPort(HeliosController.StatusPort):X2}"),
                    new("$F3/$F4 Length", $"${_helios.TransferLength:X3} ({_helios.TransferLength})"),
                    new("$F5/$F6 DMA Addr", $"${_helios.DmaAddress:X4}"),
                    new("$F7 Drive Cmd", $"${_helios.DriveCommand:X2}"),
                    new("Head Loaded", _helios.IsHeadLoaded ? "yes" : "no"),
                    new("Sector", $"{_helios.CurrentSector}")
                ])
        ];

    // sol/key: presses or releases a SolKey on the keyboard matrix, or returns keyboard state when key is omitted.
    private JsonObject HandleKey(JsonObject args)
    {
        bool restarted = false;
        if (args.Int("key") is { } code)
        {
            if (!Enum.IsDefined((SolKey)code))
            {
                throw new ArgumentException($"No Sol key has the code {code}.");
            }

            SolKey key = (SolKey)code;
            if (!_machine.Keyboard.HasKey(key))
            {
                throw new ArgumentException($"{ModelName} has no {key} key.");
            }

            bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
            restarted = PressKey(key, pressed);
        }

        JsonObject state = new()
        {
            ["model"] = ModelName,
            ["upperCase"] = _machine.Keyboard.UpperCase,
            ["shiftLock"] = _machine.Keyboard.ShiftLock,
            ["local"] = _machine.Keyboard.Local
        };

        if (restarted) { state["restarted"] = true; }
        return state;
    }

    // retro/media: cassette1 (default, or cassette alias), cassette2, northStar1-northStar4 or helios0-heliosN (or
    // disk with 1-based drive, matching DriveState), printer, or serial.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string id = args.String("device") ?? "cassette1";
        if (id == "cassette") { id = "cassette1"; }
        if (id == "disk")
        {
            int number = args.Int("drive") ?? 1;
            id = _helios is not null ? $"helios{number - 1}" : $"northStar{number}";
        }

        IDevice device = _machine.Devices.FirstOrDefault(candidate => candidate.Id == id)
            ?? throw new ArgumentException(_northStarDoubleDensity is not null
                ? "device must be cassette1, cassette2, northStar1, northStar2, northStar3, northStar4, printer or serial."
                : _helios is not null
                    ? $"device must be cassette1, cassette2, {string.Join(", ", _helios.Drives.Select(drive => drive.Id))}, printer or serial."
                    : _northStar is not null
                        ? "device must be cassette1, cassette2, northStar1, northStar2, northStar3, printer or serial."
                        : "device must be cassette1, cassette2, printer or serial.");

        JsonObject? answer = MediaActions.Device(
            device,
            action,
            args,
            (what, with) => DeviceAction(device, what, with),
            _machine.Devices);

        if (answer is null)
        {
            DeviceAction(device, action, args);
        }
        else if (device is OutputDevice || answer.String("outcome") != "discarded")
        {
            return answer;
        }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState()
    {
        JsonObject state = new()
        {
            ["cassette1"] = CassetteState(_machine.Cassette1, _machine.Cassette.Tape1Motor),
            ["cassette2"] = CassetteState(_machine.Cassette2, _machine.Cassette.Tape2Motor)
        };

        if (HasNorthStar)
        {
            state["disks"] = DiskDrives.Select(drive => (JsonNode)DriveState(drive)).ToJsonArray();
        }
        else if (_helios is not null)
        {
            state["disks"] = _helios.Drives.Select(drive => (JsonNode)DriveState(drive)).ToJsonArray();
        }

        return state;
    }

    private static JsonObject DriveState(NorthStarDrive drive) => new()
    {
        ["drive"] = drive.Number,
        ["path"] = drive.Media?.Label,
        ["mounted"] = drive.Media is not null,
        ["writeProtected"] = drive.Media?.WriteProtected ?? false,
        ["dirty"] = drive.Media?.Changed ?? false,
        ["cylinder"] = drive.Head.Track,
        ["selected"] = drive.Head.Selected
    };

    private static JsonObject DriveState(HeliosDrive drive) => new()
    {
        ["drive"] = drive.Unit + 1,
        ["path"] = drive.Media?.Label,
        ["mounted"] = drive.Media is not null,
        ["writeProtected"] = drive.Media?.WriteProtected ?? false,
        ["dirty"] = drive.Media?.Changed ?? false,
        ["cylinder"] = drive.Head.Track,
        ["selected"] = drive.Head.Selected
    };

    private static JsonObject CassetteState(SolCassetteDrive drive, bool motor) => new()
    {
        ["path"] = drive.Media?.Label,
        ["mounted"] = drive.Tape is not null,
        ["mode"] = drive.Mode.ToString().ToLowerInvariant(),
        ["motor"] = motor,
        ["position"] = drive.Position,
        ["length"] = drive.Length
    };

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Display.Width,
        ["height"] = _machine.Display.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame()
    {
        RenderVideo();
        return new JsonObject
        {
            ["width"] = _machine.Display.Width,
            ["height"] = _machine.Display.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }
}
