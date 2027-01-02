// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Commodore 64 as the debugger sees it: a 6510, BASIC and the kernal as the PLA maps them, the VIC-II's screen,
///  the SID's sound, the two CIAs, the keyboard and the joysticks.
/// </summary>
/// <remarks>
///  <para>
///   Each address reads what the PLA maps there now, and the Memory view names it so: BASIC or RAM at
///   <c>$A000-$BFFF</c>, I/O, the character ROM or RAM at <c>$D000-$DFFF</c>, the kernal or RAM at <c>$E000-$FFFF</c>.
///   The banks <c>ram</c>, <c>basic</c>, <c>kernal</c>, <c>char</c> and <c>io</c> name each whatever is mapped, so a
///   breakpoint at <c>basic:$A7AE</c> stops only while BASIC is mapped, and one at <c>ram:$A7AE</c> only while RAM is.
///  </para>
///  <para>
///   1541s and 1581s join the serial bus as devices 8-11, from the launch or the Machine view's Add Card. The
///   Datasette's keys and tape work through the device actions and the launch's cassette option, and the session's media speed runs it
///   Fast. The launch's cartridge goes in the expansion port, and a freezer's button is a key.
///  </para>
/// </remarks>
internal sealed partial class C64DebugTarget
    : MachineDebugTarget<Mos6502Stepper<C64DebugTarget.Core>>, IMediaSkipTarget
{
    /// <inheritdoc cref="C64Machine.RestoreKey"/>
    internal const int RestoreKey = C64Machine.RestoreKey;

    /// <inheritdoc cref="C64Machine.StopRestoreKey"/>
    internal const int StopRestoreKey = C64Machine.StopRestoreKey;

    /// <inheritdoc cref="C64Machine.CommodoreShiftKey"/>
    internal const int CommodoreShiftKey = C64Machine.CommodoreShiftKey;

    /// <summary>
    ///  The key code for a freezer cartridge's button, which <see cref="C64Machine.FreezeCartridge"/> presses.
    /// </summary>
    internal const int FreezeKey = 259;

    private const byte JsrOpcode = 0x20;
    private const byte BrkOpcode = 0x00;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly C64Machine _machine;
    private readonly byte[] _pixels;
    private readonly C64CharacterSet _characters;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;


    // A key that types no character, held down until the cycle count reaches the release.
    private int _held;
    private ulong _releaseAt;

    /// <summary>
    ///  Creates the target for a launched 64.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal C64DebugTarget(C64Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(this, machine), machine.Bus.Peek);
        _pixels = new byte[machine.Vic.Width * machine.Vic.Height * 4];
        _characters = new(machine);
        Banks = CreateBanks();
        Chips = CreateChips();
        _requests = new()
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            },
            ["retro/joystick"] = Joystick,
            [KoalaPad.RequestName] = args => KoalaPad.Request(Pad, args)
        };

        Requests = _requests;
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal C64Machine Machine => _machine;

    /// <summary>
    ///  Gets or sets the kernal's revision, 1-3, for the Machine view.
    /// </summary>
    internal int KernalRevision { get; set; } = 3;

    /// <summary>
    ///  Gets or sets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <summary>
    ///  Gets or sets the cartridge's file name, for the Machine view when the cartridge carries no name.
    /// </summary>
    internal string? CartridgeName { get; set; }

    /// <inheritdoc/>
    public override string ThreadName => _machine.Model == VicIIModel.Mos6569 ? "C64 (PAL) 6510" : "C64 6510";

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
    ///   Bad lines and sprite DMA can stretch one instruction past the debugger's cycle budget.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Processor.IsHeld;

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
    ///   Never from the 64 itself: the session's media speed runs the machine unthrottled while the Datasette plays at
    ///   its default Fast speed, as for the other machines' tapes; Skip has no tape transfer to skip on the 64 and runs at
    ///   Fast. A busy drive runs it unthrottled too, at the default Fast disk speed, as other machines' disks do.
    ///  </para>
    /// </remarks>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$C000</c>, the 4K of RAM that BASIC leaves alone and no ROM covers, where machine code on the 64
    ///   traditionally goes (<c>SYS 49152</c>).
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0xC000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => C64MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "C64";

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
    ///   Each part of the map is named by what the PLA maps there now, as the 6510's port and a cartridge choose.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("Zero page", 0x0000, 0x100, "ram"),
        new("Stack", 0x0100, 0x100, "ram"),
        new("The kernal's and BASIC's buffers and vectors", 0x0200, 0x200, "ram"),
        new("Screen RAM", 0x0400, 0x400, "ram", offset => $"row {offset / 40}, column {offset % 40}"),
        new("BASIC's program RAM", 0x0800, 0x7800, "ram"),
        Mapped(0x8000, 0x2000, "RAM"),
        Mapped(0xA000, 0x2000, "RAM"),
        new("RAM", 0xC000, 0x1000, "ram"),
        Mapped(0xD000, 0x1000, "RAM"),
        Mapped(0xE000, 0x2000, "RAM")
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
    ///   A BRK goes through the kernal's CBINV vector at <c>$0316</c>, which points at the warm start that RUN/STOP and
    ///   RESTORE take.
    ///  </para>
    /// </remarks>
    public override string? Trap(uint address) => Peek(address) == BrkOpcode ? $"BRK at ${address:X4}." : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC and the kernal while the PLA maps them, and BASIC's CHRGET, which BASIC copies into page zero and runs
    ///   there, so Step Into on SYS stops in the machine code SYS calls, not in the CHRGET that fetches its address. A
    ///   cartridge is the program being debugged, not ROM to step over.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) =>
        _machine.Bus.Area((ushort)address) is C64MemoryArea.Basic or C64MemoryArea.Kernal || InChrget((ushort)address);

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <remarks>
    ///  <para>
    ///   Into RAM, under whatever the PLA maps over it, as the kernal's LOAD puts a program; not over the 6510's port
    ///   at <c>$00</c> and <c>$01</c>.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address is < 2 or > ushort.MaxValue || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in RAM from $0002 to $FFFF.");
        }

        _machine.Bus.Load((ushort)address, bytes);
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The sources of chips that an SDK folder built come first. BASIC debugs against <c>C64/Basic.asm</c>, the SDK's or
    ///   the folder's own, when its build for the machine's kernal revision is the machine's
    ///   BASIC, as two modules over the one assembly: its chip at <c>$A000-$BFFF</c>, which applies while the PLA maps
    ///   BASIC there, and its part of the kernal's chip from <c>$E000</c>, which applies while the PLA maps the kernal.
    ///   So a breakpoint on a line of BASIC's source stops only while the chip that holds the line is mapped, not in a
    ///   copy of BASIC a program has made in the RAM under it.
    ///  </para>
    ///  <para>
    ///   The kernal debugs against <c>C64/Kernal.asm</c> likewise, from where BASIC's part of its chip ends to
    ///   <c>$FFFF</c>, when its build for the revision is the machine's kernal, dumps included, and applies while the
    ///   PLA maps the kernal.
    ///  </para>
    ///  <para>
    ///   The user's own source of either comes before the SDK's, and a part with neither debugs against the listing made
    ///   from its symbol file (<see cref="CommodoreSymbols.C64"/>).
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string sdk = SdkDirectory(directory);
        if (sdk != _basicSdk) { SetBasicSymbols(sdk); }
        AddFolderModules(debug);
        byte[] rom = RomImage();
        AssemblyResult? users = Users("Basic.asm", C64MemoryArea.Basic, folder => C64SdkModules.AssembleBasic(folder, KernalRevision));
        if ((users ?? _basicAssembly) is { } basic)
        {
            SourceMapModule whole = new(basic, area: null, collapseSingleStatementMacros: true);
            int chipEnd = C64SdkModules.BasicOrigin + C64SdkModules.ChipSize;
            debug.Add(new RangeModule(whole, basic, C64MemoryArea.Basic, C64SdkModules.BasicOrigin, chipEnd));
            int partEnd = C64SdkModules.BasicEnd(KernalRevision);
            debug.Add(new RangeModule(whole, basic, C64MemoryArea.Kernal, C64SdkModules.KernalChipOrigin, partEnd));
        }

        AssemblyResult? kernal = Users("Kernal.asm", C64MemoryArea.Kernal, folder => C64SdkModules.AssembleKernal(folder, KernalRevision))
            ?? AssembleKernal(sdk)
            ?? Listing(sdk, "Kernal");

        if (kernal is not null) { debug.Add(new SourceMapModule(kernal, C64MemoryArea.Kernal)); }

        AssemblyResult? Users(string file, C64MemoryArea area, Func<string, AssemblyResult> assemble) =>
            CommodoreSymbols.Users(debug, CommodoreSymbols.C64, sdk, Path.Join(sdk, file), assemble, area, rom, C64SdkModules.BasicOrigin);
    }

    // BASIC's chip at $A000 and the kernal's at $E000, with zeros between them.
    private byte[] RomImage()
    {
        byte[] image = new byte[0x10000 - C64SdkModules.BasicOrigin];
        for (int address = C64SdkModules.BasicOrigin; address < 0x10000; address++)
        {
            C64Bank bank = address < C64SdkModules.KernalChipOrigin ? C64Bank.Basic : C64Bank.Kernal;
            image[address - C64SdkModules.BasicOrigin] = _machine.Bus.PeekRom(bank, (ushort)address) ?? 0;
        }

        return image;
    }

    // The listing of a part of the machine's ROMs, from its symbol file, or null when it has none.
    private AssemblyResult? Listing(string sdk, string part) => RomListing.Find(
        CommodoreSymbols.C64,
        sdk,
        part,
        RomImage(),
        C64SdkModules.BasicOrigin,
        CommodoreSymbols.Mos6502);

    // The kernal's source, built for the machine's revision, when it builds the machine's kernal byte for byte; null
    // when there is no source, it has errors, or it builds another kernal.
    private AssemblyResult? AssembleKernal(string sdk)
    {
        if (!SdkFiles.Exists(Path.Join(sdk, "Kernal.asm"))) { return null; }
        AssemblyResult kernal;
        try
        {
            kernal = C64SdkModules.AssembleKernal(sdk, KernalRevision);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            return null;
        }

        AssemblySection section = kernal.Sections[0];
        ReadOnlySpan<byte> bytes = section.Bytes.Span;
        for (int offset = 0; offset < bytes.Length; offset++)
        {
            ushort address = (ushort)(section.Origin + offset);
            if (_machine.Bus.PeekRom(C64Bank.Kernal, address) != bytes[offset]) { return null; }
        }

        return kernal;
    }

    /// <summary>
    ///  Gets the directory of the 64's ROM sources: a directory that holds them, its <c>C64</c> folder, or its
    ///  <c>Commodore/C64</c> folder.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the copy beside the host.</param>
    /// <returns>The directory.</returns>
    internal static string SdkDirectory(string? directory)
    {
        if (directory is null) { return C64SdkModules.RomDirectory; }
        string c64 = Path.Join(directory, "C64");
        if (SdkFiles.DirectoryExists(c64)) { return c64; }
        string commodore = Path.Join(directory, "Commodore", "C64");
        return SdkFiles.DirectoryExists(commodore) ? commodore : directory;
    }

    /// <inheritdoc cref="IInputService.Key"/>
    /// <remarks>
    ///  <para>
    ///   PETSCII, as <see cref="CommodoreKeyboard.Type(byte)"/> takes it: a letter of either case types its key
    ///   unshifted; 3 is RUN/STOP, 19 HOME, 147 CLR and 133-140 f1-f8. Above them, <see cref="RestoreKey"/>,
    ///   <see cref="StopRestoreKey"/> and <see cref="CommodoreShiftKey"/> hold keys that type nothing for a tenth of a
    ///   second, and <see cref="FreezeKey"/> presses a freezer cartridge's button, false without one.
    ///  </para>
    /// </remarks>
    public override bool Key(int code)
    {
        if (code is >= 0 and <= 0xFF) { return _machine.Keyboard.Type((byte)code); }
        if (code == FreezeKey) { return _machine.FreezeCartridge(); }
        if (code is < RestoreKey or > CommodoreShiftKey) { return false; }
        Release();
        _held = code;
        _releaseAt = CycleCount + (ulong)(ClockHertz / 10);
        Hold(code, pressed: true);
        return true;
    }

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => FreezeKey;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 64 has no reset button; this pulls the expansion port's reset line, as a reset switch on a cartridge
    ///   does: the 6510, its port, the CIAs and the SID reset, RAM is kept, and the kernal starts again from its reset
    ///   vector.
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
        ["machine"] = DebugMachines.C64,
        ["mouse"] = _machine.Bus.Mouse is not null,
        ["standard"] = VideoStandardId(_machine.Model),
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = 40,
        ["rows"] = TextRows().ToJsonArray(),
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["joysticks"] = JoystickState(),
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
        _machine.Vic.Model == VicIIModel.Mos6569 ? DebugScreens.WithColor : DebugScreens.WithTelevision;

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
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        bool pal = _machine.Model == VicIIModel.Mos6569;
        return
        [
            new(
                "video",
                "Video",
                VideoText(_machine.Model),
                "The launch's video option: ntsc or pal; vicModel 6567r56a for the first NTSC chip."),
            new(
                "cpu",
                "Processor",
                pal ? "6510 at 0.99 MHz" : "6510 at 1.02 MHz",
                "The 6510, a 6502 with a port at $00 and $01, clocked from the VIC-II: NTSC's 14.318 MHz divided by "
                    + "14, PAL's 17.734 MHz by 18."),
            new(
                "rom",
                "ROM",
                _boardRoms is { } board
                    ? $"{board.Set.Name}: {string.Join(", ", board.Chips.Select(chip => chip.Name ?? "empty"))}"
                    : $"BASIC 2 901226-01 and kernal 901227-0{KernalRevision}" + (SdkRoms ? ", from the SDK's sources" : ""),
                _boardRoms is not null
                    ? "The set the machine has from the ROM library; the launch's roms option chooses it and each chip."
                    : "MAME's dumps, from romDirectory, RETROCORE_C64_ROMS or the cache's c64-roms folder, or the SDK's "
                        + "build of the same chips; the launch's roms option chooses, and its kernal option the revision."),
            new(
                "memory",
                "Memory",
                MemoryText(),
                "64 KB of RAM, with BASIC, the kernal, the character ROM and the I/O over it as the 6510's port "
                    + "chooses."),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : SidText(_machine.Sid.Model),
                "The launch's sid option: 6581 or 8580; its sound option: speaker or off."),
            new(
                "cia",
                "CIAs",
                _machine.Cia1.Revision == Cia6526Revision.Mos8521 ? "Two 8521s" : "Two 6526s",
                "The launch's cia option: 6526 or 8521."),
            new(
                "joysticks",
                "Joysticks",
                JoysticksText(),
                "Game controllers drive control port 2, or the port the launch's joystickPort names; the second "
                    + "controller the other port. The display's keys can drive them too. With the launch's controllerType "
                    + "koalaPad, a KoalaPad is in port 1: the pointer over the display's picture is its stylus, the "
                    + "left and right mouse buttons are its own, and one game controller drives port 2. With "
                    + "mouse1351 or mouse1351Joystick, a 1351 mouse is there instead."),
            new(
                "cassette",
                "Cassette",
                "C2N Datasette",
                "The Datasette on the cassette port; the launch's cassette option puts a tape in it with PLAY down.",
                [_machine.Cassette.Id]),
            new(
                "cartridge",
                "Cartridge",
                CartridgeText(),
                "The launch's cartridge option: a VICE .crt, or a raw 8K or 16K ROM (4K or 8K Ultimax with "
                    + "cartridgeUltimax); the display's Freeze presses a freezer's button."),
            RamExpansionUnit.Row(_machine.RamExpansion),
            LaunchPrinter.Row(_machine.Printer),
            UserPortInterface.Row(_machine.Rs232),
            .. DiskRows()
        ];
    }

    /// <summary>
    ///  Gets the launch configuration's <c>video</c> for a VIC-II.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    /// <returns><c>ntsc</c> or <c>pal</c>.</returns>
    internal static string VideoStandardId(VicIIModel model) => model == VicIIModel.Mos6569 ? "pal" : "ntsc";

    /// <summary>
    ///  Gets whether BASIC's screen shows its READY prompt on a line of its own.
    /// </summary>
    internal bool ShowsReady => _machine.ReadTextScreen().Any(line => line.TrimEnd() == "READY.");

    /// <summary>
    ///  Gets the Datasette, which a <c>basic</c> target's tape plays in.
    /// </summary>
    internal CommodoreDatasette BootDeck => _machine.Cassette;

    /// <summary>
    ///  Gets device 8's drive, which a <c>basic</c> target's disk boots from.
    /// </summary>
    /// <exception cref="InvalidOperationException">Device 8 is not a 1541.</exception>
    internal CommodoreFloppyDrive BootDiskDrive =>
        _machine.Disks.FirstOrDefault(unit => unit.Address == 8)?.Drive as CommodoreFloppyDrive
            ?? throw new InvalidOperationException("Device 8 has no 1541 for the program's disk to boot from.");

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

    private static string VideoText(VicIIModel model) => model switch
    {
        VicIIModel.Mos6567R56A => "NTSC, the 6567R56A",
        VicIIModel.Mos6569 => "PAL, the 6569",
        _ => "NTSC, the 6567R8"
    };

    private static string SidText(SidModel model) => model == SidModel.Mos8580 ? "SID 8580" : "SID 6581";

    // The cartridge in the expansion port: its name and hardware, and whether it freezes.
    private string CartridgeText()
    {
        if (_machine.Cartridge is not { } cartridge) { return "empty"; }
        string name = cartridge.Name.Length != 0 ? cartridge.Name : CartridgeName ?? "a cartridge";
        string type = cartridge.Type switch
        {
            C64CartridgeType.Normal => "",
            C64CartridgeType.ActionReplay => ", Action Replay",
            C64CartridgeType.FinalCartridge => ", the Final Cartridge",
            C64CartridgeType.FinalCartridgeIII => ", the Final Cartridge III",
            C64CartridgeType.EasyFlash => ", EasyFlash",
            C64CartridgeType.Ocean => ", Ocean's banks",
            C64CartridgeType.FunPlay => ", Fun Play's banks",
            C64CartridgeType.System3 => ", System 3's banks",
            C64CartridgeType.Dinamic => ", Dinamic's banks",
            C64CartridgeType.MagicDesk => ", Magic Desk's banks",
            _ => $", {cartridge.Type}"
        };

        return name + type + (cartridge.CanFreeze ? ", which Freeze stops" : "");
    }

    // What the PLA maps over RAM now.
    private string MemoryText()
    {
        List<string> mapped = [];
        if (_machine.Bus.Area(0x8000) == C64MemoryArea.Cartridge) { mapped.Add("a cartridge at $8000"); }
        if (_machine.Bus.Area(0xA000) == C64MemoryArea.Basic) { mapped.Add("BASIC"); }
        mapped.Add(_machine.Bus.Area(0xD000) switch
        {
            C64MemoryArea.CharacterRom => "the character ROM",
            C64MemoryArea.Ram => "",
            _ => "I/O"
        });

        if (_machine.Bus.Area(0xE000) == C64MemoryArea.Kernal) { mapped.Add("the kernal"); }
        mapped.RemoveAll(string.IsNullOrEmpty);
        return mapped.Count == 0 ? "64 KB, all RAM" : $"64 KB, with {Join(mapped)} mapped";

        static string Join(List<string> parts) => parts.Count == 1
            ? parts[0]
            : $"{string.Join(", ", parts[..^1])} and {parts[^1]}";
    }

    // A part of the map named by what the PLA maps there now.
    private DebugRegion Mapped(ushort start, int length, string ram)
    {
        C64MemoryArea area = _machine.Bus.Area(start);
        return area switch
        {
            C64MemoryArea.Basic => new("BASIC ROM", start, length, "rom"),
            C64MemoryArea.Kernal => new("Kernal ROM", start, length, "rom"),
            C64MemoryArea.CharacterRom => new("Character ROM", start, length, "rom"),
            C64MemoryArea.Cartridge => new("Cartridge ROM", start, length, "rom"),
            C64MemoryArea.Ram => new(ram, start, length, "ram"),
            C64MemoryArea.None => new("Nothing (Ultimax)", start, length, "none"),
            _ => new("I/O: the VIC-II, SID, colour RAM and CIAs", start, length, "io")
        };
    }

    // The banks: RAM under everything, and each ROM and the I/O wherever the PLA can map them.
    private List<DebugMemoryBank> CreateBanks()
    {
        C64Bus bus = _machine.Bus;
        return
        [
            new(
                "ram",
                "RAM",
                [C64MemoryArea.Ram],
                [(0x0002, 0xFFFE)],
                address => address < 2 ? null : bus.PeekRam(address),
                Poke: (address, value) =>
                {
                    if (address < 2) { return false; }
                    bus.Load(address, [value]);
                    return true;
                }),
            Rom("basic", "BASIC ROM", C64MemoryArea.Basic, C64Bank.Basic, 0xA000, 0x2000),
            Rom("kernal", "Kernal ROM", C64MemoryArea.Kernal, C64Bank.Kernal, 0xE000, 0x2000),
            Rom("char", "Character ROM", C64MemoryArea.CharacterRom, C64Bank.CharacterRom, 0xD000, 0x1000),
            new(
                "io",
                "I/O: the VIC-II, SID, colour RAM and CIAs",
                [
                    C64MemoryArea.Vic,
                    C64MemoryArea.Sid,
                    C64MemoryArea.ColourRam,
                    C64MemoryArea.Cia,
                    C64MemoryArea.ExpansionIo
                ],
                [(0xD000, 0x1000)],
                bus.PeekIo,
                Poke: null),
            .. RamExpansionUnit.Banks(_machine.RamExpansion, C64MemoryArea.ExpansionRam)
        ];

        DebugMemoryBank Rom(string name, string label, C64MemoryArea area, C64Bank bank, ushort start, int length) =>
            new(name, label, [area], [(start, length)], address => bus.PeekRom(bank, address), Poke: null);
    }

    // The screen as text, each code as the character set the VIC-II shows reads it, graphics as spaces.
    private string[] TextRows()
    {
        IVicIIMemory memory = _machine.Bus;
        int screen = _machine.Vic.ScreenAddress;
        string[] rows = new string[25];
        char[] line = new char[40];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < 40; column++)
            {
                char character = _characters.Character(memory.Fetch(screen + (row * 40) + column));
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
