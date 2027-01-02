// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Commodore VIC-20 as the debugger sees it: a 6502, BASIC and the kernal, the VIC's screen and sound, the
///  keyboard, the Datasette, a cartridge, and 1540 and 1541 drives on the serial bus.
/// </summary>
internal sealed partial class Vic20DebugTarget
    : MachineDebugTarget<Mos6502Stepper<Vic20DebugTarget.Core>>, IMediaSkipTarget, IControllerTarget
{
    /// <inheritdoc cref="Vic20Machine.RestoreKey"/>
    internal const int RestoreKey = Vic20Machine.RestoreKey;

    /// <inheritdoc cref="Vic20Machine.StopRestoreKey"/>
    internal const int StopRestoreKey = Vic20Machine.StopRestoreKey;

    /// <inheritdoc cref="Vic20Machine.CommodoreShiftKey"/>
    internal const int CommodoreShiftKey = Vic20Machine.CommodoreShiftKey;

    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly Vic20Machine _machine;
    private readonly JoystickPorts _joysticks;
    private readonly byte[] _pixels;
    private readonly Vic20CharacterSet _characters;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;

    // A key that types no character, held down until the cycle count reaches the release.
    private int _held;
    private ulong _releaseAt;

    /// <summary>
    ///  Creates the target for a launched VIC-20.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Vic20DebugTarget(Vic20Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(this, machine), machine.Bus.Peek);
        _pixels = new byte[machine.Vic.Width * machine.Vic.Height * 4];
        _characters = new(machine);
        _joysticks = new(count: 1, first: 1, (_, stick) => machine.Bus.Joystick = stick.Switches);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/joystick"] = args => _joysticks.Request(args),
            [KoalaPad.RequestName] = args => KoalaPad.Request(Pad, args),
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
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
    internal Vic20Machine Machine => _machine;

    /// <summary>
    ///  Gets the KoalaPad in the control port, or null when the launch connects none.
    /// </summary>
    internal KoalaPad? Pad { get; private set; }

    // The pad's buttons are a pair of paddles', the joystick's left and right.
    private void ConnectPad()
    {
        _joysticks.TakenPort = 1;
        Pad = new(pad =>
        {
            _machine.Vic.PaddleX = pad.X;
            _machine.Vic.PaddleY = pad.Y;
            _machine.Bus.Joystick = pad.Switches;
        });

        Pad.Connect();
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
    ///  Gets or sets whether running outpaces the clock while the Datasette's motor runs with a key down.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <summary>
    ///  Gets or sets the standard whose kernal the machine has, for its source: the machine's own, unless its ROMs say
    ///  another.
    /// </summary>
    internal VicVideoStandard KernalStandard { get; set; }

    /// <summary>
    ///  Gets or sets the cartridge's files, as the launch named them, for the Machine view.
    /// </summary>
    internal string? CartridgeName { get; set; }

    /// <inheritdoc/>
    public override string ThreadName =>
        _machine.Standard == VicVideoStandard.Ntsc ? "VIC-20 6502" : "VIC-20 (PAL) 6502";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override ICharacterSet? CharacterSet => _characters;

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
    ///   The machine runs as fast as it can while the Datasette plays or records, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => FastCassette && _machine.Cassette.Activity != DeviceActivity.Idle;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$1400</c> is the built-in RAM on every VIC-20, above where a small BASIC program ends and below the
    ///   unexpanded machine's screen at <c>$1E00</c>; with 8K or more in the expansion port, the screen moves down to
    ///   <c>$1000</c> and BASIC starts at <c>$1201</c>, still below it.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x1400;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    /// <remarks>
    ///  <para>
    ///   All RAM, the built-in 5K and the expansion's, as <see cref="ReadArea"/> reports it.
    ///  </para>
    /// </remarks>
    public override Enum ProgramArea => Vic20MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Vic20";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The expansion's RAM reads as RAM, as the built-in 5K does, so a program loaded anywhere in RAM is in its
    ///   <see cref="ProgramArea"/>: on an expanded VIC-20 machine code usually lives in block 1, from <c>$2000</c>.
    ///  </para>
    /// </remarks>
    public override Enum ReadArea(uint address) => _machine.Bus.Area((ushort)address) switch
    {
        Vic20MemoryArea.ExpansionRam => Vic20MemoryArea.Ram,
        Vic20MemoryArea area => area
    };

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
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A BRK goes through the kernal's CBINV vector at <c>$0316</c>, which points at the warm start that RUN/STOP and
    ///   RESTORE take.
    ///  </para>
    /// </remarks>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC's CHRGET, which BASIC copies into page zero and runs there, counts as BASIC's: Step Into on SYS stops in
    ///   the machine code SYS calls, not in the CHRGET that fetches its address. A cartridge is the program being
    ///   debugged, not ROM to step over.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is Vic20MemoryArea.Basic or Vic20MemoryArea.Kernal || InChrget((ushort)address);

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 0 or > ushort.MaxValue || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in the address space.");
        }

        _machine.Bus.Load((ushort)address, bytes);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   BASIC and the kernal debug against <c>Vic20/Basic.asm</c> and <c>Vic20/Kernal.asm</c> when the machine's ROMs
    ///   are their builds for its kernal's video standard: BASIC from <c>$C000</c> through its end in the kernal chip at
    ///   <c>$E47B</c>, the kernal from <c>$E47C</c>. The source that an SDK folder built a ROM from comes
    ///   first, and the user's own source of either before the SDK's. A part
    ///   with neither debugs against the listing made from its symbol file (<see cref="CommodoreSymbols.Vic20"/>).
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string sdk = SdkDirectory(directory);
        VicVideoStandard standard = KernalStandard;
        AddFolderModules(debug);
        byte[] rom = RomImage();
        AssemblyResult? sdks = FolderBasic()
            ?? Source("Basic.asm", folder => Vic20SdkModules.AssembleBasic(folder, standard), Vic20SdkModules.BasicOrigin)
            ?? Listing(sdk, "Basic");

        if (sdks is not null) { SetBasicSymbols(sdks.SymbolsWithHistoricalNames); }
        AssemblyResult? basic = Users("Basic.asm", Vic20MemoryArea.Basic, folder => Vic20SdkModules.AssembleBasic(folder, standard)) ?? sdks;

        // BASIC's last part is in the kernal's chip, so the module is not tied to BASIC's area; nothing but these
        // ROMs answers from $C000 to $E47B.
        if (basic is not null)
        {
            debug.Add(new SourceMapModule(basic, area: null, collapseSingleStatementMacros: true));
        }

        AssemblyResult? kernal = Users("Kernal.asm", Vic20MemoryArea.Kernal, folder => Vic20SdkModules.AssembleKernal(folder, standard))
            ?? Source("Kernal.asm", folder => Vic20SdkModules.AssembleKernal(folder, standard), Vic20SdkModules.KernalOrigin)
            ?? Listing(sdk, "Kernal");

        if (kernal is not null) { debug.Add(new SourceMapModule(kernal, Vic20MemoryArea.Kernal)); }

        // The SDK's source of a part, when it builds the machine's ROM.
        AssemblyResult? Source(string file, Func<string, AssemblyResult> assemble, int origin) =>
            SdkFiles.Exists(Path.Join(sdk, file)) && assemble(sdk) is { } result && Matches(result.Sections[0].Bytes.Span, origin)
                ? result
                : null;

        AssemblyResult? Users(string file, Vic20MemoryArea area, Func<string, AssemblyResult> assemble) =>
            CommodoreSymbols.Users(debug, CommodoreSymbols.Vic20, sdk, Path.Join(sdk, file), assemble, area, rom, Vic20SdkModules.BasicOrigin);
    }

    // BASIC's chip and the kernal's, $C000-$FFFF.
    private byte[] RomImage()
    {
        byte[] image = new byte[0x10000 - Vic20SdkModules.BasicOrigin];
        for (int i = 0; i < image.Length; i++)
        {
            image[i] = _machine.Bus.Peek((ushort)(Vic20SdkModules.BasicOrigin + i));
        }

        return image;
    }

    /// <summary>
    ///  Gets the listing of a part of the machine's ROMs, from its symbol file.
    /// </summary>
    /// <param name="sdk">The VIC-20's sources' directory.</param>
    /// <param name="part">The part, <c>Basic</c> or <c>Kernal</c>.</param>
    /// <returns>The listing, or null when the ROM has no symbol file.</returns>
    internal AssemblyResult? Listing(string sdk, string part) => RomListing.Find(
        CommodoreSymbols.Vic20,
        sdk,
        part,
        RomImage(),
        Vic20SdkModules.BasicOrigin,
        CommodoreSymbols.Mos6502);

    /// <inheritdoc cref="IInputService.Key"/>
    /// <remarks>
    ///  <para>
    ///   PETSCII, as <see cref="CommodoreKeyboard.Type(byte)"/> takes it: a letter of either case types its key
    ///   unshifted; 3 is RUN/STOP, 19 HOME, 147 CLR and 133-140 f1-f8. Above them, <see cref="RestoreKey"/>,
    ///   <see cref="StopRestoreKey"/> and <see cref="CommodoreShiftKey"/> hold keys that type nothing for a tenth of a
    ///   second.
    ///  </para>
    /// </remarks>
    public override bool Key(int code)
    {
        if (code is >= 0 and <= 0xFF) { return _machine.Keyboard.Type((byte)code); }
        if (code is < RestoreKey or > CommodoreShiftKey) { return false; }
        Release();
        _held = code;
        _releaseAt = CycleCount + (ulong)(ClockHertz / 10);
        Hold(code, pressed: true);
        return true;
    }

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => CommodoreShiftKey;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The VIC-20 has no reset button; this pulls the expansion port's reset line, as a reset switch on a cartridge
    ///   or expansion board does: the 6502, the VIAs and the drives on the serial bus reset, RAM is kept, and the
    ///   kernal starts again from its reset vector, starting a cartridge that signs itself.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        Release();
        base.Reset();
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Vic20,
        ["standard"] = VideoStandardId(_machine.Standard),
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        string[] rows = TextRows();
        return new JsonObject
        {
            ["columns"] = _machine.Vic.Columns,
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
        ["koalaPad"] = Pad is not null
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDisplay.Monitors"/>
    /// <remarks>
    ///  <para>
    ///   Only NTSC composite video is decoded.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Screens =>
        _machine.Standard == VicVideoStandard.Pal ? DebugScreens.WithColor : DebugScreens.WithTelevision;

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
        DebugScreens.Show(_pixels, _machine.Vic.Width, _screen, ref _television, 4 * Vic6560.NtscCpuHertz, 4 * _machine.Vic.CyclesPerLine);
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Vic.Width, _machine.Vic.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Vic20Machine machine = _machine;
        bool ntsc = machine.Standard == VicVideoStandard.Ntsc;
        return
        [
            new("video", "Video", ntsc ? "NTSC, the 6560" : "PAL, the 6561", "The launch's video option: ntsc or pal."),
            new(
                "cpu",
                "Processor",
                ntsc ? "6502 at 1.02 MHz" : "6502 at 1.11 MHz",
                "The board's processor, clocked from the VIC's crystal: NTSC's 14.318 MHz divided by 14, PAL's 4.434 MHz divided by 4."),
            new("rom", "ROM", RomText(), _library is not null ? CommodoreRomLibrary.Origin : "MAME's dumps, from romDirectory, RETROCORE_VIC20_ROMS or the cache's vic20-roms folder, or the SDK's build of the same chips; the launch's roms option chooses."),
            new("memory", "Memory", MemoryText(machine.Bus.Expansion), "The launch's ramExpansion option: none, 3k, 8k, 16k, 24k or 32k."),
            new("sound", "Sound", SoundMode == "off" ? "off" : "the VIC's four voices", "The launch's sound option: speaker plays the VIC's three tones and noise, as the TV does; off is silent."),
            new("cassette", "Cassette", "C2N Datasette", "The Datasette on the cassette port.", [machine.Cassette.Id]),
            new("cartridge", "Cartridge", CartridgeText(), "The launch's cartridge option: a MAME chip file, a .prg or a VICE .crt, or a list of chips."),
            .. KoalaPad.Row(Pad, "Control port"),
            LaunchPrinter.Row(_machine.Printer),
            UserPortInterface.Row(_machine.Rs232),
            .. DiskRows()
        ];
    }

    /// <summary>
    ///  Gets the launch configuration's <c>video</c> for a standard.
    /// </summary>
    /// <param name="standard">The standard.</param>
    /// <returns><c>ntsc</c> or <c>pal</c>.</returns>
    internal static string VideoStandardId(VicVideoStandard standard) => standard == VicVideoStandard.Ntsc ? "ntsc" : "pal";

    /// <summary>
    ///  Gets the directory of the VIC-20's ROM sources: a directory that holds them, its <c>Vic20</c> folder, or its
    ///  <c>Commodore/Vic20</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the copy beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SdkDirectory(string? directory)
    {
        if (directory is null) { return Vic20SdkModules.RomDirectory; }
        if (SdkFiles.Exists(Path.Join(directory, "Kernal.asm"))
            || SdkFiles.Exists(Path.Join(directory, "Symbols", "Kernal.Vic20Ntsc.asm")))
        {
            return directory;
        }

        string vic20 = Path.Join(directory, "Vic20");
        return SdkFiles.DirectoryExists(vic20) ? vic20 : Path.Join(directory, "Commodore", "Vic20");
    }

    // The memory a VIC-20 has with an expansion.
    private static string MemoryText(Vic20Expansion expansion)
    {
        int kilobytes = 5;
        List<string> blocks = [];
        if (expansion.HasFlag(Vic20Expansion.Ram3K))
        {
            kilobytes += 3;
            blocks.Add("3K at $0400");
        }

        foreach ((Vic20Expansion block, int number) in (ReadOnlySpan<(Vic20Expansion, int)>)
            [(Vic20Expansion.Block1, 1), (Vic20Expansion.Block2, 2), (Vic20Expansion.Block3, 3), (Vic20Expansion.Block5, 5)])
        {
            if (!expansion.HasFlag(block)) { continue; }
            kilobytes += 8;
            blocks.Add($"block {number}");
        }

        return blocks.Count == 0 ? "5 KB, unexpanded" : $"{kilobytes} KB: 5 KB and {string.Join(", ", blocks)}";
    }

    // Whether the machine's ROM at an address holds a build's bytes.
    private bool Matches(ReadOnlySpan<byte> image, int origin)
    {
        for (int i = 0; i < image.Length; i++)
        {
            if (_machine.Bus.Peek((ushort)(origin + i)) != image[i]) { return false; }
        }

        return true;
    }

    private string RomText()
    {
        if (_library?.Board is { } board) { return CommodoreRomLibrary.Describe(board); }
        string kernal = KernalStandard == VicVideoStandard.Ntsc ? "901486-06" : "901486-07";
        return $"BASIC 2 and kernal {kernal}" + (SdkRoms ? ", from the SDK's sources" : "");
    }

    private string CartridgeText() => _machine.Bus.Cartridge is { } cartridge
        ? $"{CartridgeName ?? "a cartridge"}{(cartridge.Autostarts ? ", which starts itself" : "")}"
        : "empty";

    // The screen as text, each code as the character set the VIC shows reads it, graphics as spaces.
    private string[] TextRows()
    {
        Vic6560 vic = _machine.Vic;
        IVicMemory memory = _machine.Bus;
        int columns = vic.Columns;
        string[] rows = new string[vic.Rows];
        char[] line = new char[columns];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < columns; column++)
            {
                byte code = memory.FetchVideo((vic.ScreenAddress + (row * columns) + column) & 0x3FFF);
                char character = _characters.Character(code);
                line[column] = character == '\0' ? ' ' : character;
            }

            rows[row] = new string(line);
        }

        return rows;
    }

    // Presses or releases a key that types nothing.
    private void Hold(int code, bool pressed)
    {
        IKeyMatrix keys = _machine;
        if (pressed) { keys.Press(code); } else { keys.Release(code); }
    }

    // Lets go of the key held down, if any.
    private void Release()
    {
        if (_held == 0) { return; }
        Hold(_held, pressed: false);
        _held = 0;
    }

    /// <summary>
    ///  Lets go of the key held down once it has been held long enough.
    /// </summary>
    internal void ReleaseWhenDue()
    {
        if (_held != 0 && CycleCount >= _releaseAt) { Release(); }
    }

    /// <inheritdoc/>
    public IDevice? RunMediaCycles(int cycles, MediaSpeedPolicy speed)
    {
        IDevice? skipped = null;
        for (int count = 0; count < cycles; count++)
        {
            if (speed.TrySkip(out IDevice? device)) { skipped = device; }
            _machine.StepCycle();
            ReleaseWhenDue();
        }

        Stepper.Calls.Reset();
        _returnedFromInterrupt = false;
        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
        return skipped;
    }

    private JsonObject VideoObject() => new JsonObject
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
