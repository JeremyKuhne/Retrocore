// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Commodore 128 as the debugger sees it: the 8502, the MMU's memory configurations over the two RAM banks and the
///  ROMs, the VIC-IIe's screen, the SID's sound, the two CIAs, the MMU's and the VDC's registers, the keyboard, and the
///  Z80's thread.
/// </summary>
/// <remarks>
///  <para>
///   Each address reads what the MMU and the PLA map there now for the 8502, and the Memory view names it so: RAM bank
///   0 or 1, BASIC 7.0, the monitor, the screen editor, the kernal, the character ROM, a function ROM or the I/O in
///   C128 mode, and the 64's map in C64 mode. The banks <c>ram0</c>, <c>ram1</c>, <c>basic</c>, <c>kernal</c>,
///   <c>char</c>, <c>function</c>, <c>expansion</c>, <c>basic64</c>, <c>kernal64</c> and <c>io</c> name each wherever
///   the MMU maps it, so a breakpoint at <c>kernal:$FF3D</c> stops only while the kernal is mapped there, and one at
///   <c>ram1:$2000</c> only while the 8502 reaches bank 1's RAM there. The bank <c>vdc</c> is the VDC's 16K of RAM,
///   which the 8502 reaches only through the VDC's registers.
///  </para>
///  <para>
///   The 128 starts with its Z80 running the BIOS's start-up, which hands the bus to the 8502; the Z80 takes it back
///   in CP/M mode. The Z80 is a thread of its own (<see cref="Z80"/>), with the bank <c>z80</c>, which the session
///   steps while it has the bus; the 8502 is held then, and a step of the 8502's runs one of the Z80's T-states, in
///   which the 8502 runs nothing.
///  </para>
///  <para>
///   The drives on the serial bus, 1571s, 1541s or 1581s, and the Datasette are the launch's; the hardware actions
///   add and remove drives.
///  </para>
/// </remarks>
internal sealed partial class C128DebugTarget
    : MachineDebugTarget<Mos6502Stepper<C128DebugTarget.Core>>, IControllerTarget
{
    /// <inheritdoc cref="C128Machine.RestoreKey"/>
    internal const int RestoreKey = C128Machine.RestoreKey;

    /// <inheritdoc cref="C128Machine.StopRestoreKey"/>
    internal const int StopRestoreKey = C128Machine.StopRestoreKey;

    /// <inheritdoc cref="C128Machine.CommodoreShiftKey"/>
    internal const int CommodoreShiftKey = C128Machine.CommodoreShiftKey;

    /// <inheritdoc cref="C128Machine.ExtraKeyBase"/>
    internal const int ExtraKeyBase = C128Machine.ExtraKeyBase;

    /// <inheritdoc cref="C128Machine.CapsLockKey"/>
    internal const int CapsLockKey = C128Machine.CapsLockKey;

    /// <inheritdoc cref="C128Machine.Key4080"/>
    internal const int Key4080 = C128Machine.Key4080;

    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly C128Machine _machine;
    private readonly JoystickPorts _joysticks;
    private readonly Dictionary<string, Func<JsonObject, JsonObject>> _requests;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;

    private IDisplay[]? _displays;

    // A key that types no character, held down until the 1 MHz cycle count reaches the release.
    private int _held;
    private ulong _releaseAt;

    /// <summary>
    ///  Creates the target for a launched 128.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal C128DebugTarget(C128Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(this, machine), machine.Bus.Peek);
        _pixels = new byte[machine.Vic.Width * machine.Vic.Height * 4];
        Z80 = new(this, machine);
        Banks = [.. CreateBanks(), Z80.Bank];
        Processors = [this, Z80];
        Chips = CreateChips();
        _joysticks = new(count: 2, first: 2, SetJoystick);
        _requests = new()
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/media"] = Media,
            ["retro/joystick"] = args => _joysticks.Request(args),
            [KoalaPad.RequestName] = args => KoalaPad.Request(Pad, args),
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            }
        };

        Requests = _requests;
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal C128Machine Machine => _machine;

    private void SetJoystick(int port, JoystickPosition stick)
    {
        if (port == 1)
        {
            _machine.Bus.Joystick1 = stick.Switches;
        }
        else
        {
            _machine.Bus.Joystick2 = stick.Switches;
        }
    }

    /// <summary>
    ///  Gets the KoalaPad in control port 1, or null when the launch connects none.
    /// </summary>
    internal KoalaPad? Pad { get; private set; }

    // The pad's buttons are a pair of paddles', the joystick's left and right.
    private void ConnectPad()
    {
        _joysticks.TakenPort = 1;
        Pad = new(pad =>
        {
            _machine.Bus.Paddles[0] = pad.X;
            _machine.Bus.Paddles[1] = pad.Y;
            _machine.Bus.Joystick1 = pad.Switches;
        });

        Pad.Connect();
    }

    private void ConnectMouse(CommodoreController controller)
    {
        _joysticks.TakenPort = 1;
        _machine.Bus.Mouse = Mouse1351.Connect(controller, _machine.Vic.CpuHertz, _requests);
    }

    /// <inheritdoc/>
    public void ReadControllers() => _joysticks.ReadControllers();

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _joysticks.Dispose(); }
        base.Dispose(disposing);
    }

    /// <summary>
    ///  Gets the Z80's view of the machine, its own thread.
    /// </summary>
    internal C128Z80DebugProcessor Z80 { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 8502, then the Z80.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80 while it has the bus, else the 8502.
    ///  </para>
    /// </remarks>
    public override IDebugProcessor ActiveProcessor => _machine.Mmu.Z80Enabled ? Z80 : this;

    /// <summary>
    ///  Gets or sets the revision of BASIC's chips that its source is assembled as: 4, 1986's, or 2, 1985's.
    /// </summary>
    internal int BasicRevision { get; set; } = 4;

    /// <summary>
    ///  Gets or sets the revision of the first of BASIC's chips, when it is another year's than the second, whose is
    ///  <see cref="BasicRevision"/>.
    /// </summary>
    internal int BasicLowRevision { get => field == 0 ? BasicRevision : field; set; }

    /// <summary>
    ///  Gets or sets the revision of the kernal's chip, likewise: 5, 1986's, or 3, 1985's.
    /// </summary>
    internal int KernalRevision { get; set; } = 5;

    /// <summary>
    ///  Gets or sets the cartridge's file name, for the Machine view when the cartridge carries no name.
    /// </summary>
    internal string? CartridgeName { get; set; }

    /// <summary>
    ///  Gets or sets the file name of the ROM in the internal function ROM socket.
    /// </summary>
    internal string? FunctionRomName { get; set; }

    /// <summary>
    ///  Gets or sets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <inheritdoc/>
    public override string ThreadName => "C128 8502";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Marked stalled after a step the 8502 ran none of, while the Z80 has the bus, so a watchpoint on the 8502's
    ///   last access does not match again on each of the Z80's steps.
    ///  </para>
    /// </remarks>
    public override ProcessorCycle LastCycle => Core.Of(_machine);

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.ProgramCounter = (ushort)value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the Z80 has the bus; and bad lines and sprite DMA can stretch one instruction past the debugger's cycle
    ///   budget.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Mmu.Z80Enabled || _machine.Processor.IsHeld;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$1300</c>, the start of the guide's "application program area" (<c>RAMBOT</c>, <c>$1300-$1BFF</c>, in its
    ///   appendix's memory map) for machine language under BASIC.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x1300;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => C128MemoryArea.Ram0;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "C128";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override IReadOnlyList<DebugMemoryBank> Banks { get; }

    /// <inheritdoc/>
    public override IReadOnlyList<DebugChip> Chips { get; }

    /// <inheritdoc/>
    public override Enum WriteArea(uint address) => _machine.Bus.WriteArea((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   C128 mode's RAM as the guide's appendix lays it out, and each part above <c>$4000</c> named by what the MMU
    ///   maps there now; in C64 mode, the 64's map.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions => _machine.Mmu.C64Mode
        ?
        [
            new("Zero page", 0x0000, 0x100, "ram"),
            new("Stack", 0x0100, 0x100, "ram"),
            new("The kernal's and BASIC's buffers and vectors", 0x0200, 0x200, "ram"),
            new("Screen RAM", 0x0400, 0x400, "ram", ScreenDetail),
            new("BASIC's program RAM", 0x0800, 0x7800, "ram"),
            Mapped(0x8000, 0x2000),
            Mapped(0xA000, 0x2000),
            new("RAM", 0xC000, 0x1000, "ram"),
            Mapped(0xD000, 0x1000),
            Mapped(0xE000, 0x2000)
        ]
        :
        [
            new("Zero page", 0x0000, 0x100, "ram"),
            new("Stack", 0x0100, 0x100, "ram"),
            new("The kernal's and BASIC's buffers, vectors and routines", 0x0200, 0x200, "ram"),
            new("Screen RAM (40 columns)", 0x0400, 0x400, "ram", ScreenDetail),
            new("The kernal's and BASIC's storage", 0x0800, 0x400, "ram"),
            new("RS-232 buffers", 0x0C00, 0x200, "ram"),
            new("Sprite definitions", 0x0E00, 0x200, "ram"),
            new("Function keys, DOS and BASIC's storage", 0x1000, 0x300, "ram"),
            new("Application program area", 0x1300, 0x900, "ram"),
            new("BASIC's program text, or the bitmap", 0x1C00, 0x2400, "ram"),
            Mapped(0x4000, 0x4000),
            Mapped(0x8000, 0x3000),
            Mapped(0xB000, 0x1000),
            Mapped(0xC000, 0x1000),
            Mapped(0xD000, 0x1000),
            Mapped(0xE000, 0x1F00),
            new("The MMU's configuration registers", 0xFF00, 0x5, "io"),
            Mapped(0xFF05, 0xFB)
        ];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack pointer points into page one.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode
            ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3)
            : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A BRK goes through the kernal's BRK vector, which in C128 mode enters the monitor.
    ///  </para>
    /// </remarks>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each ROM while it is mapped, and BASIC 7.0's routines in common RAM, CHRGET and the bank fetches (in C64
    ///   mode the 64's CHRGET in page zero), so Step Over and Step Out leave them; a function ROM or a cartridge is a
    ///   program being debugged, not ROM to step over.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) => InRomArea((ushort)address) || InBasicRam((ushort)address);

    // Whether a ROM is mapped at an address.
    private bool InRomArea(ushort address) => _machine.Bus.Area(address) is C128MemoryArea.Basic
        or C128MemoryArea.Kernal
        or C128MemoryArea.C64Basic
        or C128MemoryArea.C64Kernal;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <remarks>
    ///  <para>
    ///   Into RAM bank 0, where BASIC's program text and machine code under BASIC go, whatever is mapped over it; not
    ///   over the 8502's port at <c>$00</c> and <c>$01</c>.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 2 or > ushort.MaxValue || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in RAM from $0002 to $FFFF.");
        }

        bytes.CopyTo(_machine.Bus.Ram[address..]);
    }

    /// <inheritdoc cref="IInputService.Key"/>
    /// <remarks>
    ///  <para>
    ///   PETSCII, as <see cref="CommodoreKeyboard.Type(byte)"/> takes it, on the keys the 64 shares with the 128: a
    ///   letter of either case types its key unshifted; 3 is RUN/STOP, 19 HOME, 147 CLR and 133-140 f1-f8. Above
    ///   them, <see cref="RestoreKey"/>, <see cref="StopRestoreKey"/>, <see cref="CommodoreShiftKey"/> and the 128's
    ///   own keys from <see cref="ExtraKeyBase"/>, each <see cref="C128Key"/> its value above it, hold keys that type
    ///   nothing for a tenth of a second, and <see cref="CapsLockKey"/> and <see cref="Key4080"/> press the keys that
    ///   lock, which stay down until pressed again. <see cref="CommodoreCartridge.FreezeKey"/> presses a 64 freezer
    ///   cartridge's button, false without one.
    ///  </para>
    /// </remarks>
    public override bool Key(int code)
    {
        if (code is >= 0 and <= 0xFF) { return _machine.Bus.Keyboard.Main.Type((byte)code); }
        if (code == CommodoreCartridge.FreezeKey) { return _machine.Bus.FreezeCartridge(); }
        IKeyMatrix keys = _machine;
        if (code is CapsLockKey or Key4080) { return keys.Press(code); }
        if (code is < RestoreKey or > Key4080) { return false; }
        if (code is > CommodoreShiftKey and < ExtraKeyBase) { return false; }
        Release();
        _held = code;
        _releaseAt = _machine.Cycles + (ulong)(ClockHertz / 10);
        return keys.Press(code);
    }

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => Key4080;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The reset button: both processors, the MMU, the port, the CIAs, the SID and the drives reset, RAM is kept,
    ///   and the Z80 starts the machine again from its BIOS.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        Release();
        base.Reset();
        Z80.Restarted();
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState(),
        ["koalaPad"] = Pad is not null
    };

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.C128,
        ["mouse"] = _machine.Bus.Mouse is not null,
        ["standard"] = C64DebugTarget.VideoStandardId(_machine.Vic.Model),
        ["startDisplay"] = StartDisplayId,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc/>
    public override string DisplayName => "40 columns";

    /// <summary>
    ///  Gets the 128's displays: the VIC-IIe's 40-column picture, the main one, and the VDC's 80-column one.
    /// </summary>
    public override IReadOnlyList<IDisplay> Displays => _displays ??= [new TargetDisplay(this), new C128VdcDisplay(_machine.Vdc)];

    /// <inheritdoc/>
    public override IDisplay StartDisplay => Displays.First(display => display.Id == StartDisplayId);

    /// <summary>
    ///  Gets the id of the display to show first: <c>vdc</c> when the launch's <c>display</c> was <c>80</c>, which
    ///  started the machine with the 40/80 DISPLAY key down, else <c>main</c>.
    /// </summary>
    internal string StartDisplayId { get; set; } = "main";

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = 40,
        ["rows"] = _machine.ReadTextScreen().ToJsonArray(),
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    private bool IsPal => _machine.Vic.Model == VicIIModel.Mos6569;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   Only NTSC composite video is decoded.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Screens => IsPal ? DebugScreens.WithColor : DebugScreens.WithTelevision;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        Draw(scanned: true);
        return _pixels;
    }

    private void Draw(bool scanned)
    {
        _machine.Vic.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _machine.Vic.Width, _screen, ref _television, 8 * VicII.NtscCpuHertz, 8 * _machine.Vic.CyclesPerLine);
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Vic.Width, _machine.Vic.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new(
            "video",
            "Video",
            IsPal ? "PAL, the VIC-IIe 8566 and the VDC 8563" : "NTSC, the VIC-IIe 8564 and the VDC 8563",
            "The 40-column VIC-IIe and the 80-column VDC; the launch's video option, ntsc or pal, picks the VIC-IIe, and "
                + "its display option says which screen the screen editor starts on."),
        new(
            "cpu",
            "Processors",
            _machine.Mmu.Z80Enabled
                ? "The Z80, with the bus"
                : $"The 8502 at {(IsPal, _machine.Bus.FastClock) switch
                {
                    (false, false) => "1.02",
                    (false, true) => "2.04",
                    (true, false) => "0.99",
                    (true, true) => "1.97"
                }} MHz",
            "The 8502, a 6502 with a port at $00 and $01, at 1 MHz or, as CLKRATE asks, 2 MHz; and the Z80, which "
                + "starts the machine and runs CP/M, clocked at 4 MHz half of each cycle."),
        new(
            "rom",
            "ROM",
            _library?.Board is { } board
                ? CommodoreRomLibrary.Describe(board)
                : (KernalRevision == 3
                    ? "1985's: BASIC 318018-02 and 318019-02, kernal 318020-03"
                    : "1986's: BASIC 318018-04 and 318019-04, kernal 318020-05")
                    + (SdkRoms ? ", from the SDK's sources" : ""),
            _library is not null ? CommodoreRomLibrary.Origin : "MAME's dumps, from romDirectory, RETROCORE_C128_ROMS or the cache's c128-roms folder, or the SDK's "
                + "build of the same chips; the launch's roms option chooses, and its romYear option the year."),
        new(
            "memory",
            "Memory",
            MemoryText(),
            "128 KB of RAM in two banks, with the ROMs and the I/O over it as the MMU's configuration chooses."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "SID 6581",
            "The launch's sound option: speaker or off."),
        new(
            "cassette",
            "Cassette",
            "C2N Datasette",
            "The Datasette on the cassette port.",
            [_machine.Cassette.Id]),
        new(
            "cartridge",
            "Cartridge",
            CartridgeText(),
            "The launch's cartridge option: a 128's or a 64's, a VICE .crt or a raw ROM. A 64's starts C64 mode, and the "
                + "display's Freeze presses a freezer's button."),
        new(
            "functionRom",
            "Function ROM",
            _machine.Bus.HasFunctionRom ? FunctionRomName ?? "a 32 KB ROM" : "empty",
            "The socket inside the 128 for a second 32 KB ROM, which the launch's functionRom option fills."),
        .. KoalaPad.Row(Pad, "Control port 1"),
        .. Mouse1351.Row(_machine.Bus.Mouse),
        RamExpansionUnit.Row(_machine.Bus.RamExpansion),
        LaunchPrinter.Row(_machine.Printer),
        UserPortInterface.Row(_machine.Rs232),
        .. DiskRows()
    ];

    /// <summary>
    ///  Gets whether BASIC's 40-column screen shows its READY prompt on a line of its own, in either case.
    /// </summary>
    internal bool ShowsReady =>
        _machine.ReadTextScreen().Any(line => line.TrimEnd().Equals("READY.", StringComparison.OrdinalIgnoreCase));

    /// <summary>
    ///  Lets go of the key held down once it has been held long enough.
    /// </summary>
    internal void ReleaseWhenDue()
    {
        if (_held != 0 && _machine.Cycles >= _releaseAt) { Release(); }
    }

    // The cartridge in the expansion port, the 128's or a 64's.
    private string CartridgeText()
    {
        if (_machine.Bus.FunctionCartridge is { } own) { return CommodoreCartridge.Text(own, CartridgeName); }
        return _machine.Bus.Cartridge is { } cartridge
            ? CommodoreCartridge.Text(cartridge, CartridgeName) + ", in C64 mode"
            : "empty";
    }

    // The 40-column screen's row and column.
    private static string? ScreenDetail(int offset) =>
        offset < 1000 ? $"row {offset / 40}, column {offset % 40}" : null;

    // The mode and what the MMU maps over RAM now.
    private string MemoryText()
    {
        if (_machine.Mmu.C64Mode)
        {
            return $"C64 mode: bank {_machine.Mmu.ProcessorBank}'s 64 KB but for the common RAM, with the 64's map";
        }

        int configuration = _machine.Mmu.Configuration;
        return $"C128 mode, configuration ${configuration:X2}: bank {_machine.Mmu.ProcessorBank}, "
            + $"{Name(_machine.Bus.Area(0x4000))} at $4000, {Name(_machine.Bus.Area(0x8000))} at $8000, "
            + $"{Name(_machine.Bus.Area(0xC000))} at $C000, {Name(_machine.Bus.Area(0xD000))} at $D000";

        static string Name(C128MemoryArea area) => area switch
        {
            C128MemoryArea.Ram0 or C128MemoryArea.Ram1 => "RAM",
            C128MemoryArea.Basic => "BASIC",
            C128MemoryArea.Kernal => "the kernal's ROM",
            C128MemoryArea.CharacterRom => "the character ROM",
            C128MemoryArea.InternalFunctionRom => "the function ROM",
            C128MemoryArea.ExternalFunctionRom => "the expansion port's ROM",
            C128MemoryArea.None => "nothing",
            _ => "I/O"
        };
    }

    // A part of the map named by what the MMU maps at its start now.
    private DebugRegion Mapped(ushort start, int length) => _machine.Bus.Area(start) switch
    {
        C128MemoryArea.Ram0 => new("RAM bank 0", start, length, "ram"),
        C128MemoryArea.Ram1 => new("RAM bank 1", start, length, "ram"),
        C128MemoryArea.Basic => new(start >= 0xB000 ? "Monitor ROM" : "BASIC 7.0 ROM", start, length, "rom"),
        C128MemoryArea.Kernal => new(
            start switch { < 0xD000 => "Screen editor ROM", < 0xE000 => "Z80 BIOS ROM", _ => "Kernal ROM" },
            start,
            length,
            "rom"),
        C128MemoryArea.CharacterRom => new("Character ROM", start, length, "rom"),
        C128MemoryArea.InternalFunctionRom => new("Function ROM", start, length, "rom"),
        C128MemoryArea.ExternalFunctionRom => new("Expansion port's function ROM", start, length, "rom"),
        C128MemoryArea.C64Basic => new("C64 mode's BASIC ROM", start, length, "rom"),
        C128MemoryArea.C64Kernal => new("C64 mode's kernal ROM", start, length, "rom"),
        C128MemoryArea.Cartridge => new("Cartridge ROM", start, length, "rom"),
        C128MemoryArea.None => new("Nothing", start, length, "none"),
        _ => new(IoLabel, start, length, "io")
    };

    private const string IoLabel = "I/O: the VIC-IIe, SID, MMU, VDC, colour RAM and CIAs";

    // The banks: each RAM bank, and each ROM and the I/O wherever the MMU can map them.
    private List<DebugMemoryBank> CreateBanks()
    {
        C128Bus bus = _machine.Bus;
        return
        [
            Ram("ram0", "RAM bank 0", C128MemoryArea.Ram0, 0),
            Ram("ram1", "RAM bank 1", C128MemoryArea.Ram1, 0x10000),
            Rom("basic", "BASIC 7.0 and monitor ROM", C128MemoryArea.Basic, 0x4000, 0x8000),
            Rom("kernal", "Screen editor, Z80 BIOS and kernal ROM", C128MemoryArea.Kernal, 0xC000, 0x4000),
            Rom("char", "Character ROM", C128MemoryArea.CharacterRom, 0xD000, 0x1000),
            Rom("function", "Function ROM", C128MemoryArea.InternalFunctionRom, 0x8000, 0x8000),
            Rom("expansion", "Expansion port's function ROM", C128MemoryArea.ExternalFunctionRom, 0x8000, 0x8000),
            Rom("basic64", "C64 mode's BASIC ROM", C128MemoryArea.C64Basic, 0xA000, 0x2000),
            Rom("kernal64", "C64 mode's kernal ROM", C128MemoryArea.C64Kernal, 0xE000, 0x2000),
            new(
                "vdc",
                "The VDC's RAM",
                [C128MemoryArea.VdcRam],
                [(0x0000, 0x4000)],
                address => address < 0x4000 ? _machine.Vdc.Ram[address] : null,
                Poke: (address, value) =>
                {
                    if (address >= 0x4000) { return false; }
                    _machine.Vdc.Ram[address] = value;
                    return true;
                },
                ReadsHere: _ => false,
                WritesHere: _ => false),
            new(
                "io",
                IoLabel,
                [
                    C128MemoryArea.Vic,
                    C128MemoryArea.Sid,
                    C128MemoryArea.Mmu,
                    C128MemoryArea.Vdc,
                    C128MemoryArea.ColourRam,
                    C128MemoryArea.Cia,
                    C128MemoryArea.ExpansionIo
                ],
                [(0xD000, 0x1000)],
                bus.PeekIo,
                Poke: null),
            .. RamExpansionUnit.Banks(bus.RamExpansion, C128MemoryArea.ExpansionRam)
        ];

        // A RAM bank's byte at an address is the 8502's there only where the MMU translates the address to it, as
        // common RAM and page relocation move it.
        DebugMemoryBank Ram(string name, string label, C128MemoryArea area, int bank) => new(
            name,
            label,
            [area],
            [(0x0002, 0xFFFE)],
            address => address < 2 ? null : bus.Ram[bank | address],
            Poke: (address, value) =>
            {
                if (address < 2) { return false; }
                bus.Ram[bank | address] = value;
                return true;
            },
            ReadsHere: address => bus.Area(address) == area && bus.RamAddress(address) == (bank | address),
            WritesHere: address => bus.WriteArea(address) == area && bus.RamAddress(address) == (bank | address));

        DebugMemoryBank Rom(string name, string label, C128MemoryArea area, ushort start, int length) =>
            new(name, label, [area], [(start, length)], address => bus.PeekRom(area, address), Poke: null);
    }

    // Lets go of the key held down, if any.
    private void Release()
    {
        if (_held == 0) { return; }
        ((IKeyMatrix)_machine).Release(_held);
        _held = 0;
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Vic.Width,
        ["height"] = _machine.Vic.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        Draw(scanned);
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
