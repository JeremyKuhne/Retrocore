// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Atari 400, 800, XL or XE as the debugger sees it: a 6502 at 1.79 MHz sharing its bus with ANTIC, the OS and floating
///  point ROMs, the cartridges, the screen ANTIC and GTIA draw, the keyboard and console keys, POKEY's sound, the 410
///  and the disk drives.
/// </summary>
/// <remarks>
///  <para>
///   The OS, the floating point package and each cartridge are memory areas of their own, so a source module for the
///   OS, the package or BASIC applies, and its breakpoints stop, only where its ROM is.
///  </para>
/// </remarks>
internal sealed partial class AtariDebugTarget
    : MachineDebugTarget<Mos6502Stepper<AtariDebugTarget.Core>>, IDmaHeldProcessor, IControllerTarget
{
    private const byte JsrOpcode = 0x20;

    /// <summary>
    ///  The key code for START, held for a moment.
    /// </summary>
    internal const int StartKey = AtariMachine.StartKey;

    /// <summary>
    ///  The key code for SELECT.
    /// </summary>
    internal const int SelectKey = AtariMachine.SelectKey;

    /// <summary>
    ///  The key code for OPTION.
    /// </summary>
    internal const int OptionKey = AtariMachine.OptionKey;

    /// <summary>
    ///  The key code for BREAK.
    /// </summary>
    internal const int BreakKey = AtariMachine.BreakKey;

    /// <summary>
    ///  The key code for SYSTEM RESET.
    /// </summary>
    internal const int SystemResetKey = AtariMachine.SystemResetKey;

    /// <summary>
    ///  The key code for the XL and XE's HELP.
    /// </summary>
    internal const int HelpKey = AtariMachine.HelpKey;

    /// <summary>
    ///  The key code for the 1200XL's F1; F2 to F4 follow it.
    /// </summary>
    internal const int F1Key = AtariMachine.F1Key;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly AtariMachine _machine;
    private readonly byte[] _pixels;
    private readonly AtariControllerInput _input;
    private string _screen = DebugScreens.Color;

    // The picture on a composite television, made when it is first shown on one.
    private AtariCompositeVideo? _composite;

    // The cycle a held console key, BREAK or SYSTEM RESET is let go at, and which.
    private ulong _releaseAt;
    private int _held;

    // What is held between RETURN presses for a boot tape, which is nothing, and the presses left.
    private const int BootPress = -1;
    private int _bootPresses;

    /// <summary>
    ///  Creates the target for a launched Atari.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal AtariDebugTarget(AtariMachine machine)
        : base(machine)
    {
        _machine = machine;
        _input = new(machine.Bus);
        AnticViews antic = new(machine.Bus);
        AtariPiaView pia = new(machine);
        Chips =
        [
            new("ANTIC", antic.Summary, antic.Registers),
            new("Display list", antic.DisplayListSummary, antic.DisplayList),
            new("PIA", pia.Summary, pia.Registers)
        ];

        Stepper = new(new Core(this, machine), machine.Bus.Peek);
        _pixels = new byte[machine.Width * machine.Height * 4];
        Screen = Screens[0];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/joystick"] = _input.Joystick,
            ["atari/pen"] = _input.Pen,
            [KoalaPad.RequestName] = args => KoalaPad.Request(_input.Pad, args),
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
    internal AtariMachine Machine => _machine;

    /// <summary>
    ///  Gets the controller ports, as game controllers, the display's keys and its pointer drive them.
    /// </summary>
    internal AtariControllerInput Controllers => _input;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette motor runs.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets the chip that draws the picture: GTIA, or the earlier CTIA.
    /// </summary>
    internal AtariGraphicsChip GraphicsChip { get; init; } = AtariGraphicsChip.Gtia;

    /// <summary>
    ///  Gets or sets whether the OS and the floating point package were built from the SDK's sources rather than
    ///  loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <summary>
    ///  Gets or sets whether Atari BASIC, in the left slot or built in, was built from the SDK's source rather than loaded from a
    ///  dump, which it is on the dumps when they do not hold it.
    /// </summary>
    internal bool SdkBasic { get; set; }

    /// <summary>
    ///  Gets whether an XL's or XE's built-in BASIC is left off, by holding OPTION as the power comes on.
    /// </summary>
    internal bool BasicOff { get; init; }

    /// <summary>
    ///  Gets whether the machine boots the tape in the recorder when it is powered on, as holding START does.
    /// </summary>
    internal bool BootsTape { get; init; }

    /// <inheritdoc/>
    public void ReadControllers() => _input.Read();

    /// <inheritdoc/>
    public override string ThreadName => $"{ShortName} 6502";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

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
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ANTIC holds the 6502's RDY line from a write to <c>WSYNC</c> to the next scan line's end, up to 114 cycles.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => (_machine.Processor.Signals & ProcessorSignals.ReadyStall) != 0;

    /// <inheritdoc/>
    public bool RunDmaCycle() => _machine.RunDmaCycle();

    /// <inheritdoc/>
    public override ulong MachineTicks => (ulong)_machine.Bus.Cycles;

    /// <inheritdoc/>
    public override bool HasOwnMachineClock => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while the cassette motor runs, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => FastCassette && _machine.Cassette.Motor;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$2000</c>: above DOS 2.0S's memory and BASIC's tables for a small program, and below every graphics mode's
    ///   screen on a 48K machine.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x2000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => AtariMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Atari";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The cartridge windows are named by what the bus maps there now: a cartridge, RAM, or nothing.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("Zero page", 0x0000, 0x100, "ram"),
        new("Stack", 0x0100, 0x100, "ram"),
        new("OS RAM, the cassette buffer, BASIC's buffers and page 6", 0x0200, 0x0500, "ram"),
        .. Ram(),
        Window(0x8000, 0x2000),
        Window(0xA000, 0x2000),
        .. _machine.Bus.Area(0xC000) == AtariMemoryArea.OperatingSystem
            ? (DebugRegion[])
            [
                new("OS ROM", 0xC000, 0x0C00, "rom"),
                new("International character set, in the OS ROM", 0xCC00, 0x0400, "rom")
            ]
            : [Window(0xC000, 0x1000)],
        new("GTIA, POKEY, the PIA and ANTIC", 0xD000, 0x0800, "io"),
        .. _machine.Bus.Area(0xE000) == AtariMemoryArea.OperatingSystem
            ? (DebugRegion[])
            [
                new("Floating point ROM", 0xD800, 0x0800, "rom"),
                new("Character set, in the OS ROM", 0xE000, 0x0400, "rom"),
                new("OS ROM", 0xE400, 0x1C00, "rom")
            ]
            : [Window(0xD800, 0x2800)]
    ];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Chips"/>
    public override IReadOnlyList<DebugChip> Chips { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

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
    public override void RunCycles(int cycles) => Run(cycles, ulong.MaxValue);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the final CPU step can cross the budget, including any DMA that precedes it.
    ///  </para>
    /// </remarks>
    public override void RunWithinMachineTicks(ulong ticks, int maximum) =>
        Run(Math.Max(1, maximum), Math.Max(1UL, ticks));

    private void Run(int maximum, ulong ticks)
    {
        ulong start = MachineTicks;
        for (int count = 0; count < maximum && MachineTicks - start < ticks; count++)
        {
            _machine.StepCycle();
            ReleaseWhenDue();
        }

        Stepper.Calls.Reset();
        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    public override bool InRom(uint address) => _machine.Bus.Area((ushort)address) is AtariMemoryArea.OperatingSystem
        or AtariMemoryArea.FloatingPoint
        or AtariMemoryArea.SelfTest
        or AtariMemoryArea.BuiltInBasic
        or AtariMemoryArea.LeftCartridge
        or AtariMemoryArea.RightCartridge;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in the 64 KB address space.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            ushort at = (ushort)(address + index);
            if (!CanPoke(at)) { throw new ArgumentException($"Program must fit in RAM; ${at:X4} is not RAM."); }
            _machine.Bus.Write(at, bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The OS debugs against <c>Os.asm</c> and the floating point package against <c>FloatingPoint.asm</c>, each when
    ///   the ROM is a build of its source; Atari BASIC in the left cartridge slot debugs against <c>AtariBasic.asm</c>,
    ///   built for its revision, and only while that slot is mapped. The XL's OS, with the floating point package and the
    ///   self-test in it, debugs against <c>OsXl.asm</c> wherever its ROM is mapped, and its built-in BASIC as the
    ///   cartridge does. DOS 2.0S debugs against <c>Dos2.asm</c> once a disk has booted it. Each drive's 6507 debugs
    ///   against <c>Atari810.asm</c> or <c>Atari1050.asm</c>. Where a ROM's source isn't there, its symbol file gives the
    ///   names. A ROM that Retrocore doesn't know debugs against a source of the user's own that builds it.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string sdk = AtariSdkModules.SdkDirectory(directory);
        byte[] image = [.. _machine.Bus.Roms.Image];
        if (_machine.Model.IsXl)
        {
            int? osVersion = AtariSdkModules.XlOsVersionOf(image)
                ?? UsersVersion(
                    "OsXl.asm",
                    image,
                    AtariSdkModules.XlOsOrigin,
                    AtariSdkModules.Os800XL,
                    AtariSdkModules.Os600XL,
                    AtariSdkModules.Os800XE,
                    AtariSdkModules.Os1200XL,
                    AtariSdkModules.Os1200XLFirst);

            if (osVersion is { } xl
                && Find("OsXl.asm", image, AtariSdkModules.XlOsOrigin, xl, AtariMemoryArea.OperatingSystem).Shown is { } xlOs)
            {
                debug.Add(new SourceMapModule(
                    xlOs,
                    area: null,
                    condition: (memory, address) => memory.ReadArea(address) is AtariMemoryArea.OperatingSystem
                        or AtariMemoryArea.FloatingPoint
                        or AtariMemoryArea.SelfTest));
            }

            // A cartridge covers the BASIC that is built in, and OPTION leaves it off.
            AddBasic([.. _machine.Bus.Roms.Basic], AtariMemoryArea.BuiltInBasic, !BasicOff && _machine.Bus.Left is null);
        }
        else
        {
            byte[] os = image[0x0800..], floatingPoint = image[..0x0800];
            int? osVersion = AtariSdkModules.OsVersionOf(os)
                ?? UsersVersion(
                    "Os.asm",
                    os,
                    AtariSdkModules.OsOrigin,
                    AtariSdkModules.OsRevisionB,
                    AtariSdkModules.OsRevisionA,
                    AtariSdkModules.OsPal);

            if (osVersion is { } version)
            {
                Add("Os.asm", os, AtariSdkModules.OsOrigin, version, AtariMemoryArea.OperatingSystem);
            }

            if (AtariSdkModules.IsFloatingPoint(floatingPoint)
                || UsersVersion("FloatingPoint.asm", floatingPoint, AtariSdkModules.FloatingPointOrigin, 0) is not null)
            {
                Add("FloatingPoint.asm", floatingPoint, AtariSdkModules.FloatingPointOrigin, version: null, AtariMemoryArea.FloatingPoint);
            }
        }

        if (_machine.Bus.Left is { } left) { AddBasic([.. left.Rom], AtariMemoryArea.LeftCartridge, isRun: true); }

        // BASIC on top of a SpartaDOS X cartridge, while that shows it. Its programs aren't debugged: SpartaDOS X's own
        // code runs at the same addresses.
        if (_machine.Bus.Left is { Plugged: { } plugged } holder
            && BasicVersion([.. plugged.Rom]) is { } onTop
            && Find(
                "AtariBasic.asm",
                [.. plugged.Rom],
                AtariSdkModules.BasicOrigin,
                onTop,
                AtariMemoryArea.LeftCartridge).Shown is { } pluggedBasic)
        {
            debug.Add(new SourceMapModule(
                pluggedBasic,
                area: null,
                condition: (memory, address) => holder.ShowsPlugged
                    && memory.ReadArea(address) is AtariMemoryArea.LeftCartridge));
        }

        // DOS runs from RAM, so its source applies only while memory holds the bytes it assembles to. Its menu comes and
        // goes, so it is a module of its own.
        if (SdkFiles.Exists(Path.Join(sdk, "Dos2.asm")))
        {
            Assembler.AssemblyResult dos = AtariSdkModules.AssembleDos(sdk);
            SourceMapModule whole = new(dos, AtariMemoryArea.Ram);
            debug.Add(new RangeModule(
                whole,
                dos,
                AtariMemoryArea.Ram,
                AtariSdkModules.DosOrigin,
                AtariSdkModules.DosMenuOrigin));

            debug.Add(new RangeModule(
                whole,
                dos,
                AtariMemoryArea.Ram,
                AtariSdkModules.DosMenuOrigin,
                AtariSdkModules.DosOrigin + AtariSdkModules.DosSize));
        }

        AddDriveFirmware(debug, sdk);

        int? BasicVersion(byte[] rom) => AtariSdkModules.BasicVersionOf(rom)
            ?? UsersVersion(
                "AtariBasic.asm",
                rom,
                AtariSdkModules.BasicOrigin,
                AtariSdkModules.BasicRevisionC,
                AtariSdkModules.BasicRevisionB,
                AtariSdkModules.BasicRevisionA);

        int? UsersVersion(string source, byte[] rom, int origin, params int[] versions) =>
            AtariSdkModules.UsersVersion(sdk, source, rom, origin, versions);

        void AddBasic(byte[] rom, AtariMemoryArea area, bool isRun)
        {
            if (BasicVersion(rom) is { } version
                && Add("AtariBasic.asm", rom, AtariSdkModules.BasicOrigin, version, area) is { } basic
                && isRun)
            {
                SetBasic(basic.Symbols);
            }
        }

        // Adds the lines and names of a ROM, and gets the assembly that is exactly that ROM's, if there is one.
        Assembler.AssemblyResult? Add(string source, byte[] rom, int origin, int? version, AtariMemoryArea area)
        {
            (Assembler.AssemblyResult? shown, Assembler.AssemblyResult? installed) = Find(source, rom, origin, version, area);
            if (shown is not null) { debug.Add(new SourceMapModule(shown, area)); }
            return installed;
        }

        (Assembler.AssemblyResult? Shown, Assembler.AssemblyResult? Installed) Find(
            string source,
            byte[] rom,
            int origin,
            int? version,
            AtariMemoryArea area) => FindSource(debug, sdk, source, rom, origin, version, area);
    }

    // Gets the assembly to show for a ROM, and the one that is exactly that ROM's: the same, unless it is of a source of the
    // user's own.
    private static (Assembler.AssemblyResult? Shown, Assembler.AssemblyResult? Installed) FindSource(
        DebugInfo debug,
        string sdk,
        string source,
        ReadOnlySpan<byte> rom,
        int origin,
        int? version,
        Enum area)
    {
        int size = rom.Length;
        const string Processor = "Mos6502";
        Assembler.AssemblyResult? shown = SdkRomPart.Find(
            debug,
            AtariSdkModules.Symbols,
            sdk,
            source,
            Assemble,
            area,
            rom,
            origin,
            Processor);

        return (shown, shown is null
            ? null
            : SdkFamily.Installed(shown, AtariSdkModules.Symbols, Path.Join(sdk, source), Assemble, rom, origin, Processor));

        Assembler.AssemblyResult Assemble(string path) => AtariSdkModules.Assemble(path, origin, size, version);
    }

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    /// <remarks>
    ///  <para>
    ///   The highest of the keys that type nothing: <see cref="SystemResetKey"/>, the XL and XE's <see cref="HelpKey"/>
    ///   after it, or the 1200XL's F4 after that.
    ///  </para>
    /// </remarks>
    public override int MaximumKey => _machine.Model switch
    {
        AtariModel.Atari1200XL => F1Key + 3,
        { IsXl: true } => HelpKey,
        _ => SystemResetKey
    };

    /// <inheritdoc cref="IInputService.Key"/>
    /// <remarks>
    ///  <para>
    ///   ATASCII through the keyboard's queue, a carriage return as RETURN; above it, the keys that type nothing, held
    ///   for a tenth of a second: <see cref="StartKey"/>, <see cref="SelectKey"/>, <see cref="OptionKey"/>,
    ///   <see cref="BreakKey"/>, <see cref="SystemResetKey"/>, the XL and XE's <see cref="HelpKey"/> and the 1200XL's F1 to
    ///   F4, from <see cref="F1Key"/>.
    ///  </para>
    /// </remarks>
    public override bool Key(int code)
    {
        if (code < 0x80) { return _machine.Keyboard.Type((byte)code); }
        if (code < StartKey || code > MaximumKey) { return false; }
        HoldFor(code, 0.1);
        return true;
    }

    private void HoldFor(int code, double seconds)
    {
        Release();
        _held = code;
        _releaseAt = MachineTicks + (ulong)(ClockHertz * seconds);
        Hold(code, held: true);
    }

    /// <inheritdoc/>
    protected override ResetKind ResetKind => ResetKind.PowerOn;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Powers the machine off and on: the 400's and 800's SYSTEM RESET is an interrupt the OS takes as a warm start,
    ///   which <see cref="SystemResetKey"/> presses.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        Release();
        base.Reset();
        HoldAtPowerOn();
    }

    // Holds OPTION as the power comes on, when BASIC is to be left off, as one would by hand: the XL's OS reads it
    // after waiting a tenth of a second for the hardware, long before anything could boot. A tape boots with START held
    // likewise; the OS then beeps for PLAY to be pressed and waits for RETURN, which is pressed until the tape moves.
    private void HoldAtPowerOn()
    {
        _bootPresses = 0;
        if (BootsTape && _machine.Cassette.Tape is not null)
        {
            HoldFor(StartKey, 2.5);
            if (BasicOff) { Hold(OptionKey, held: true); }
            _bootPresses = 10;
            return;
        }

        if (BasicOff) { HoldFor(OptionKey, 0.5); }
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Atari,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        string[] rows = _machine.ReadTextScreen();
        return new JsonObject
        {
            ["columns"] = rows.Length == 0 ? 40 : rows[0].Length,
            ["rows"] = rows.ToJsonArray(),
            ["video"] = VideoObject(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState(),
        ["lightPen"] = _input.Type == AtariControllerType.LightPen,
        ["koalaPad"] = _input.Pad is not null
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   Only NTSC composite video is decoded: PAL's subcarrier is not in step with the pixels.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Screens => _machine.Bus.Standard == AtariVideoStandard.Ntsc
        ? DebugScreens.CompositeFirst
        : DebugScreens.WithColor;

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
        _machine.Render(_pixels, scanned);
        if (_screen is DebugScreens.Composite or DebugScreens.Television)
        {
            _composite ??= new(_machine.Model, GraphicsChip);
            _composite.Show(_pixels, adaptive: _screen == DebugScreens.Composite);
            return;
        }

        DebugScreens.Show(_pixels, _screen);
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Width, _machine.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        bool pal = _machine.Bus.Standard == AtariVideoStandard.Pal;
        return
        [
            new("model", "Atari", ModelName, "The launch's model: atari800, atari400, atari1200xl, atari600xl, atari800xl, atari65xe or atari130xe."),
            new(
                "cpu",
                "Processor",
                $"{(_machine.Model.IsXl ? "6502C" : "6502")} at {(pal ? "1.77" : "1.79")} MHz",
                "ANTIC takes cycles for its display DMA."),
            new(
                "rom",
                "ROMs",
                RomText(),
                "MAME's dumps, from romDirectory, RETROCORE_ATARI_ROMS or the cache's atari8-roms folder, or the SDK's "
                    + "build of the same chips; the launch's roms option chooses."),
            new("memory", "Memory", $"{_machine.Bus.RamSize / 1024} KB", MemoryText()),
            new(
                "video",
                "Video",
                $"ANTIC and {(GraphicsChip == AtariGraphicsChip.Ctia ? "CTIA" : "GTIA")}, {(pal ? "PAL" : "NTSC")}",
                "The launch's video option, ntsc or pal, and chip, gtia or ctia."),
            new("sound", "Sound", "POKEY", "Four channels, through the TV."),
            new(
                "joysticks",
                "Controller ports",
                _input.Text(),
                "The launch's controllerType option: joystick, paddles, lightPen or koalaPad. Game controllers drive the "
                    + "ports, the first port 1 and so on, or port 2 with a light pen or KoalaPad: as a joystick, the left stick or d-pad and "
                    + "any of A, B, X and Y; as a pair of paddles, the left stick and A, X or the left shoulder button, "
                    + "and the right stick and B, Y or the right shoulder button. With lightPen, the display's pointer "
                    + "is the pen, in port 1. With koalaPad, it is the stylus of a KoalaPad in port 1, and the left and "
                    + "right mouse buttons are the pad's. The display's keys can be a joystick. The launch option "
                    + "controllers: false turns the game controllers off."),
            new("cassette", "Cassette", "410 Program Recorder", "The serial bus's cassette, at 600 baud.", [_machine.Cassette.Id]),
            new(
                "disk",
                "Disk drives",
                _machine.Drives.Count == 0 ? "none" : $"{_machine.Drives.Count} × {DriveText()}",
                "The launch's diskDrives option, 0 to 4, and diskDrive: atari810, atari1050 or sio.",
                _machine.Drives.Count != 0 ? [.. _machine.Drives.Select(drive => drive.Id)] : null),
            LaunchPrinter.Row(_machine.Bus.PrinterPort.Port, "an 850 Interface Module's parallel port, P: on the serial bus"),
            new(
                "serial",
                "Serial ports",
                _machine.Bus.SerialPorts is null ? "none" : "R1: to R4:, on an 850 Interface Module",
                "The launch's serialPorts option. The OS boots their handler from the module with no disk drive; with one, "
                    + "the disk loads it, as DOS 2.0S's AUTORUN.SYS does.",
                _machine.Bus.SerialPorts is { } serial ? [.. serial.Ports.Select(port => port.Device.Id)] : null)
        ];
    }

    private string MemoryText() => _machine.Model.IsXl
        ? "The launch's ramKilobytes option: 16 or 64 KB on the 600XL; the others have what they were sold with."
        : "The launch's ramKilobytes option: 8 to 48 KB.";

    private string ModelName => "Atari " + ShortName;

    private string ShortName => _machine.Model switch
    {
        AtariModel.Atari400 => "400",
        AtariModel.Atari1200XL => "1200XL",
        AtariModel.Atari600XL => "600XL",
        AtariModel.Atari800XL => "800XL",
        AtariModel.Atari65XE => "65XE",
        AtariModel.Atari130XE => "130XE",
        _ => "800"
    };

    // The ROMs' row: the OS, the floating point package and the cartridges.
    private string RomText()
    {
        ReadOnlySpan<byte> image = _machine.Bus.Roms.Image;
        List<string> names = _machine.Model.IsXl
            ? [AtariSdkModules.XlOsVersionOf(image) is { } xl ? $"XL OS rev. {xl}" : "XL OS"]
            :
            [
                AtariSdkModules.OsVersionOf(image[0x0800..]) switch
                {
                    AtariSdkModules.OsRevisionA => "OS rev. A",
                    AtariSdkModules.OsRevisionB => "OS rev. B",
                    AtariSdkModules.OsPal => "PAL OS",
                    _ => "OS"
                },
                "floating point"
            ];

        if (!_machine.Bus.Roms.Basic.IsEmpty)
        {
            string revision = AtariSdkModules.BasicVersionOf(_machine.Bus.Roms.Basic) is { } builtIn
                ? $" rev. {(char)('A' + builtIn - 1)}"
                : "";

            string built = SdkBasic && !SdkRoms ? " from the SDK's source" : "";
            names.Add($"built-in Atari BASIC{revision}{(BasicOff ? " (off)" : "")}{built}");
        }

        if (_machine.Bus.Left is { } left)
        {
            names.Add(LeftText(left, "left cartridge"));
            if (left.Plugged is { } plugged) { names.Add(LeftText(plugged, "cartridge on top of it")); }
        }

        if (_machine.Bus.Right is { } right) { names.Add($"right cartridge, {right.Size / 1024} KB"); }
        return string.Join(", ", names) + (SdkRoms ? ", from the SDK's sources" : "");
    }

    // A left cartridge, or one plugged into it. BASIC built beside the OS's dumps says so itself; built with the OS, the
    // row's end says it of both.
    private string LeftText(AtariCartridge cartridge, string name) =>
        AtariSdkModules.BasicVersionOf(cartridge.Rom) is { } basic
            ? $"Atari BASIC rev. {(char)('A' + basic - 1)}"
                + (SdkBasic && !SdkRoms && !_machine.Model.HasBuiltInBasic ? " from the SDK's source" : "")
            : $"{name}, {cartridge.Size / 1024} KB";

    // The drives' kind: an 810 or a 1050 with its firmware's revision, or the command-level drive.
    private string DriveText() => _machine.Drives[0] switch
    {
        Atari810 drive => $"810, firmware rev. {drive.Revision}",
        Atari1050 drive => $"1050, firmware rev. {drive.Revision}",
        _ => "SIO disk drive"
    };

    // Presses or lets go of a key that types nothing.
    private void Hold(int code, bool held)
    {
        IKeyMatrix keys = _machine;
        if (held) { keys.Press(code); } else { keys.Release(code); }
    }

    /// <summary>
    ///  Lets go of the console key, BREAK or SYSTEM RESET held down once it has been held long enough.
    /// </summary>
    internal void ReleaseWhenDue()
    {
        if (_held != 0 && MachineTicks >= _releaseAt) { ReleaseDue(); }
    }

    private void ReleaseDue()
    {
        Release();

        // RETURN once a second for a boot tape, until the recorder's motor runs.
        if (_bootPresses == 0) { return; }
        if (_machine.Cassette.Motor)
        {
            _bootPresses = 0;
            return;
        }

        _bootPresses--;
        _machine.Keyboard.Type((byte)'\r');
        _held = BootPress;
        _releaseAt = MachineTicks + (ulong)ClockHertz;
    }

    // Lets go of the key held, if any.
    private void Release()
    {
        if (_held is 0 or BootPress)
        {
            _held = 0;
            return;
        }

        Hold(_held, held: false);
        if (_held == StartKey && BootsTape && BasicOff) { Hold(OptionKey, held: false); }
        _held = 0;
    }

    // The RAM from $0700 to the top of memory, and nothing above it to $8000 on a machine with less than 32 KB. The XL's
    // self-test and the 130XE's banks are in it while they are mapped.
    private DebugRegion[] Ram()
    {
        AtariMemoryArea bank = _machine.Bus.Area(0x4000);
        AtariMemoryArea test = _machine.Bus.Area(0x5000);
        if (bank == AtariMemoryArea.ExtendedRam || test == AtariMemoryArea.SelfTest)
        {
            return
            [
                new("RAM", 0x0700, 0x4000 - 0x0700, "ram"),
                Window(0x4000, 0x1000),
                Window(0x5000, 0x0800),
                Window(0x5800, 0x2800)
            ];
        }

        int top = Math.Min(_machine.Bus.RamSize, 0x8000);
        return top >= 0x8000
            ? [new("RAM", 0x0700, 0x8000 - 0x0700, "ram")]
            : [new("RAM", 0x0700, top - 0x0700, "ram"), new("Nothing mapped here", (ushort)top, 0x8000 - top, "none")];
    }

    // A cartridge window, named by what the bus maps there now.
    private DebugRegion Window(ushort start, int length) => _machine.Bus.Area(start) switch
    {
        AtariMemoryArea.Ram => new("RAM", start, length, "ram"),
        AtariMemoryArea.LeftCartridge => new(_machine.Model.IsXl ? "Cartridge" : "Left cartridge", start, length, "rom"),
        AtariMemoryArea.BuiltInBasic => new("Atari BASIC, built in", start, length, "rom"),
        AtariMemoryArea.SelfTest => new("Self-test, in the OS ROM", start, length, "rom"),
        AtariMemoryArea.ExtendedRam => new("The second 64 KB, a bank of it", start, length, "ram"),
        AtariMemoryArea.RightCartridge => new("Right cartridge", start, length, "rom"),
        _ => new("Nothing mapped here", start, length, "none")
    };

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _machine.Width,
        ["height"] = _machine.Height,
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

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (disposing) { _input.Dispose(); }
    }
}
