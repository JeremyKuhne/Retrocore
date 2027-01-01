// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Isa;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The TRS-80 Color Computer 1, 2 or 3, or a Dragon, as the debugger sees it: a 6809 or 6309, the SAM's or
///  GIME's memory map, the text screen, keyboard, cassette, sound and disks.
/// </summary>
internal sealed partial class CocoDebugTarget
    : MachineDebugTarget<M6809Stepper<CocoDebugTarget.Core>>, IControllerTarget
{
    private static readonly DebugRegisters s_registers = new(M6809Isa.Description);
    private static readonly DebugRegisters s_registers6309 = new(HD6309Isa.Description);

    private readonly CocoMachine _machine;
    private readonly JoystickPorts _joysticks;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.Color;
    private bool _autostart = true;

    /// <summary>
    ///  Creates the target for a launched Color Computer.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal CocoDebugTarget(CocoMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        Machines.IVideoSource video = machine.Bus.VideoOutput;
        _pixels = new byte[video.Width * video.Height * 4];
        _joysticks = new(count: 2, first: 1, SetJoystick);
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
    internal CocoMachine Machine => _machine;

    // Port 1 is the right joystick, which most programs for one player read, and port 2 the left.
    private void SetJoystick(int port, JoystickPosition stick)
    {
        CocoJoysticks joysticks = _machine.Bus.Joysticks;
        bool left = port == 2;
        joysticks.Set(left, stick.X >> 2, stick.Y >> 2);
        joysticks.SetButton(left, second: false, stick.Fire);
        joysticks.SetButton(left, second: true, stick.Second);
    }

    /// <summary>
    ///  Gets the KoalaPad, sold as the TRS-80 Touch Pad, in the right joystick port, or null when the launch connects none.
    /// </summary>
    internal KoalaPad? Pad { get; private set; }

    // Radio Shack's manual puts the pad in "the appropriate joystick port", taken here to be the right one, JOYSTK(0)'s,
    // and doesn't say how its two buttons reach the machine. A joystick of its time, 1984, had one button line, so both
    // are taken to press that button.
    private void ConnectPad()
    {
        _joysticks.TakenPort = 1;
        Pad = new(pad =>
        {
            CocoJoysticks joysticks = _machine.Bus.Joysticks;
            joysticks.Set(left: false, pad.X >> 2, pad.Y >> 2);
            joysticks.SetButton(left: false, second: false, pad.Left || pad.Right);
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
    ///  Gets the cassette recorder, which a colorbasic target's tape goes in.
    /// </summary>
    internal CocoCassetteDrive BootDeck => _machine.Cassette;

    /// <summary>
    ///  Gets drive 0, which a diskbasic target's disk goes in, or null when the machine has no disk controller.
    /// </summary>
    internal Machines.Chips.FloppyDrive? BootDrive => _machine.Bus.DiskController?.Drives[0];

    /// <inheritdoc/>
    public override string ThreadName => _machine.Model switch
    {
        CocoModel.Coco1 => $"CoCo 1 {CpuNumber}",
        CocoModel.Coco2 => $"CoCo 2 {CpuNumber}",
        CocoModel.Coco3 => $"CoCo 3 {CpuNumber}",
        _ => $"{ModelName} {CpuNumber}"
    };

    private bool IsHD6309 => _machine.Processor.Variant == M6809Variant.HD6309;

    private string CpuNumber => IsHD6309 ? "6309" : "6809";

    /// <inheritdoc/>
    public override string Cpu => IsHD6309 ? HD6309Isa.Name : M6809Isa.Name;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 6309's longest is a block transfer of <c>$FFFF</c> bytes, six cycles and three for each byte.
    ///  </para>
    /// </remarks>
    public override int InstructionSteps => IsHD6309 ? 6 + (3 * 0xFFFF) : base.InstructionSteps;

    /// <inheritdoc/>
    public override DebugRegisters Registers => IsHD6309 ? s_registers6309 : s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The reset resets the CPU, abandoning the instruction it was in.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        base.Reset();
        Stepper.Forget();
    }

    /// <inheritdoc/>
    public override DebugFrame Frame => FrameOf(_machine.Processor.Registers, IsHD6309);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.S;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.PC;
        set
        {
            M6809Registers registers = _machine.Processor.Registers;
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
    public override bool Accelerated => FastCassette && _machine.Cassette.Activity != DeviceActivity.Idle;

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; set; }

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   <c>$3000</c> is free RAM on every model, above Color BASIC's program and graphics pages.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x3000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => CocoMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Coco";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "X", "Y", "U"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Direct page", 0x0000, 256);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each ROM region is named by what the map reads there now: a ROM, the cartridge's, RAM, as a 64K
    ///   machine's all-RAM map and the CoCo 3's MMU can put there, or nothing; the vectors at $FFE0 read the ROM
    ///   whatever the map. The regions split where the CoCo 3 maps its 8K pages apart, or at the Micro-SEP 1600's
    ///   own ROM.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        .. (_machine.Configuration.Board.HighRom ? s_highRomRegions : s_regions).Select(region => region.Kind != "rom" || region.Start >= 0xFF00 ? region : ReadArea((uint)region.Start) switch
        {
            CocoMemoryArea.Ram => region with { Name = "RAM, which the map puts over the ROM", Kind = "ram" },
            CocoMemoryArea.ExtendedBasic => region with { Name = Coco3 ? "Internal ROM, lower half" : ExtendedName },
            CocoMemoryArea.ColorBasic => region with { Name = Coco3 ? "Internal ROM, upper half" : ColorName },
            CocoMemoryArea.DragonBasic => region with
            {
                Name = region.Start < 0xA000 ? "BASIC ROM, lower half" : "BASIC ROM, upper half"
            },
            CocoMemoryArea.Cartridge => region with { Name = "Cartridge ROM" },
            CocoMemoryArea.HighRom => region with { Name = "Spanish BASIC ROM" },
            _ => region with { Name = "No ROM mapped here", Kind = "none" }
        })
    ];

    private const string ExtendedName = "Extended Color BASIC ROM", ColorName = "Color BASIC ROM";

    private bool Dragon => _machine.Configuration.Board.IsDragon;

    // Whether the machine is a CoCo 3, or the clone of one.
    private bool Coco3 => _machine.Configuration.Board.HasGime;

    private static readonly DebugRegion[] s_regions =
    [
        new("Direct page", 0x0000, 0x100, "ram"),
        new("Text screen, where BASIC shows it", 0x0400, 0x200, "video", DebugRegion.Rows(32)),
        new("Extended Color BASIC ROM", 0x8000, 0x2000, "rom"),
        new("Color BASIC ROM", 0xA000, 0x2000, "rom"),
        new("Cartridge ROM", 0xC000, 0x2000, "rom"),
        new("Cartridge ROM", 0xE000, 0x1E00, "rom"),
        new("Cartridge ROM", 0xFE00, 0x100, "rom"),
        new("I/O", 0xFF00, 0xE0, "io"),
        new("Vectors, from the ROM", 0xFFE0, 0x20, "rom")
    ];

    // The Micro-SEP 1600's, whose own ROM has the end of the cartridge's space.
    private static readonly DebugRegion[] s_highRomRegions =
    [
        .. s_regions.TakeWhile(region => region.Start < 0xE000),
        new("Cartridge ROM", 0xE000, 0x1000, "rom"),
        new("Spanish BASIC ROM", 0xF000, 0xF00, "rom"),
        .. s_regions.SkipWhile(region => region.Start < 0xFF00)
    ];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => IsHD6309 ? HD6309Isa.InstructionSet : M6809Isa.InstructionSet;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<Machines.Devices.IDevice> InstalledDevices => _machine.Devices;

    /// <summary>
    ///  Copies a 6809's or 6309's registers into a frame, in the instruction set's register order.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <param name="hd6309">Whether they are a 6309's.</param>
    /// <returns>The frame.</returns>
    internal static DebugFrame FrameOf(M6809Registers registers, bool hd6309)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = registers.PC,
            StackPointer = registers.S
        };

        if (hd6309)
        {
            ReadOnlySpan<uint> added =
            [
                registers.A, registers.B, registers.D, registers.E, registers.F, registers.W, registers.Q, registers.X,
                registers.Y, registers.U, registers.S, registers.V, registers.DP, registers.CC, registers.MD, registers.PC
            ];

            for (int index = 0; index < added.Length; index++) { frame[index] = added[index]; }
            return frame;
        }

        ReadOnlySpan<ushort> values =
        [
            registers.A, registers.B, registers.D, registers.X, registers.Y, registers.U, registers.S, registers.DP,
            registers.CC, registers.PC
        ];

        for (int index = 0; index < values.Length; index++) { frame[index] = values[index]; }
        return frame;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   D and the 6309's W hold two accumulators each and Q both, and V a value, not an address.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is not ("D" or "W" or "Q" or "V") ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        M6809CallStack.CallAt(this, (ushort)address, _machine.Processor.Registers.DP, IsHD6309);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _machine.Bus.VideoOutput as Machines.ICharacterSet;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("Program must fit in the 64 KB address space.");
        }

        for (int i = 0; i < bytes.Length; i++)
        {
            ushort at = (ushort)(address + i);
            if (_machine.Bus.Area(at) != CocoMemoryArea.Ram)
            {
                throw new ArgumentException($"Program must fit in RAM; ${at:X4} is not RAM.");
            }

            _machine.Bus.Write(at, bytes[i]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   A CoCo 1 or 2's Color BASIC debugs against <c>ColorBasic.asm</c>, its Extended Color BASIC against
    ///   <c>ExtendedBasic.asm</c>, and the disk controller's Disk Extended Color BASIC against <c>DiskBasic.asm</c>,
    ///   each built for its version, and the RS-232 Pak's terminal ROM, when it is in the slot, against
    ///   <c>Rs232Pak.asm</c>. A CoCo 3's ROM debugs against the CoCo 3's build of <c>ExtendedBasic.asm</c> and
    ///   <c>ColorBasic.asm</c> and against <c>Coco3.asm</c>. The CoCo 3 copies its ROM, and Disk BASIC's, into RAM
    ///   and runs it there, patched, so its modules apply wherever the memory map puts those bytes, and the patched
    ///   places show the patches' source, in <c>Coco3.asm</c>. Where a source isn't there, the ROM's symbol file gives the
    ///   names. <see cref="AddDragonModules"/> has the Dragons'.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string sdk = CocoSdkModules.SdkDirectory(directory);
        if (Dragon)
        {
            AddDragonModules(debug, sdk);
            return;
        }

        CocoModel model = _machine.Model;
        bool coco3 = Coco3;
        if (coco3)
        {
            byte[] rom = [.. _machine.Bus.Coco3Rom];
            bool isKnown = CloneSet is not null || CocoSdkModules.IsCoco3Rom(rom);
            AssemblyResult? coco3Part = Part(CocoSdkModules.Coco3Source, CocoSdkModules.Coco3Origin, 2 * CocoSdkModules.RomSize);
            AssemblyResult? extended = Part(CocoSdkModules.ExtendedBasicSource, CocoSdkModules.ExtendedBasicOrigin, CocoSdkModules.RomSize);
            AssemblyResult? color = Part(CocoSdkModules.ColorBasicSource, CocoSdkModules.ColorBasicOrigin, CocoSdkModules.RomSize);

            // BASIC's hooks where the CoCo 3's build puts them, which its start-up copies into RAM at the same places.
            if (color is not null) { _basicRom = ColorBasicRom(color.Symbols); }
            if (extended is not null) { SetCassetteStarts(extended.Symbols); }

            // A missing ON ERR or ON BRK line raises ?UL ERROR past ERROR's hook, the patch to ERROR20.
            if (_basicRom is { } basic && coco3Part is not null && coco3Part.Symbols.TryGetValue(CocoSdkModules.UnhookedErrorName, out long raise))
            {
                _unhookedError = (ushort)raise;
                _basicRom = basic with
                {
                    Stops = new Dictionary<ushort, string>(basic.Stops) { [_unhookedError] = BasicRom.UnhookedError }
                };
            }

            AssemblyResult? Part(string source, int origin, int size) => AddRom(
                debug,
                sdk,
                source,
                [model],
                (path, maker) => CocoSdkModules.AssembleCoco3Part(path, origin, maker),
                rom.AsSpan(origin - CocoSdkModules.ExtendedBasicOrigin, size),
                origin,
                area: null,
                isKnown);
        }
        else
        {
            AssemblyResult? color = AddRom(
                debug,
                sdk,
                CocoSdkModules.ColorBasicSource,
                ColorVersion is { } known ? [known] : (int[])[12, 13, 11, 10],
                (path, version) => CocoSdkModules.AssembleColorBasic(path, version, model),
                _machine.Bus.ColorBasicRom,
                CocoSdkModules.ColorBasicOrigin,
                CocoMemoryArea.ColorBasic,
                ColorVersion is not null);

            if (color is not null) { _basicRom = ColorBasicRom(color.Symbols); }
            if (_machine.Bus.HasExtendedBasic)
            {
                AssemblyResult? extended = AddRom(
                    debug,
                    sdk,
                    CocoSdkModules.ExtendedBasicSource,
                    ExtendedVersion is { } knownExtended ? [knownExtended] : (int[])[11, 10],
                    (path, version) => CocoSdkModules.AssembleExtendedBasic(path, version, model),
                    _machine.Bus.ExtendedBasicRom,
                    CocoSdkModules.ExtendedBasicOrigin,
                    CocoMemoryArea.ExtendedBasic,
                    ExtendedVersion is not null);

                if (extended is not null) { SetCassetteStarts(extended.Symbols); }
            }
        }

        if (!_machine.Bus.HighRom.IsEmpty)
        {
            AddRom(
                debug,
                sdk,
                CocoSdkModules.SpanishBasicSource,
                [0],
                static (path, _) => CocoSdkModules.AssembleSpanishBasic(path),
                _machine.Bus.HighRom,
                CocoSdkModules.SpanishBasicOrigin,
                CocoMemoryArea.HighRom,
                isKnown: true);
        }

        // The disk controller's and the RS-232 Pak's ROMs, whichever CTS selects, then or later in a Multi-Pak: a
        // statement applies only while memory holds its bytes. A CoCo 3 runs a copy of Disk BASIC in RAM.
        CocoMemoryArea? cartridge = coco3 ? null : CocoMemoryArea.Cartridge;
        if (_machine.Bus.DiskController is { } controller)
        {
            int? disk = CocoSdkModules.DiskVersionOf(controller.Rom.Bytes);
            bool isMakers = disk is null && (model is CocoModel.Cp400 or CocoModel.Cd6809);
            CocoModel maker = isMakers ? model : CocoModel.Coco2;
            AddRom(
                debug,
                sdk,
                CocoSdkModules.DiskBasicSource,
                disk is { } version ? [version] : maker switch
                {
                    CocoModel.Cd6809 => [10],
                    CocoModel.Cp400 => [11],
                    _ => (int[])[11, 10]
                },
                (path, version) => CocoSdkModules.AssembleDiskBasic(path, version, maker),
                controller.Rom.Bytes,
                CocoSdkModules.DiskBasicOrigin,
                cartridge,
                disk is not null || isMakers);
        }

        if (_machine.Bus.Rs232Pak?.Rom is { } pak)
        {
            AddRom(
                debug,
                sdk,
                CocoSdkModules.Rs232PakSource,
                [0],
                static (path, _) => CocoSdkModules.AssembleRs232Pak(path),
                pak.Bytes,
                CocoSdkModules.Rs232PakOrigin,
                cartridge,
                isKnown: false);
        }
    }

    // Adds the lines and names of a ROM, and gets the assembly that tells where its routines are, if there is one. A ROM that
    // is known to be a version, by its sign-on, can have changes: the SDK's source then maps the statements that agree.
    private static AssemblyResult? AddRom<T>(
        DebugInfo debug,
        string sdk,
        string source,
        T[] versions,
        Func<string, T, AssemblyResult> assemble,
        ReadOnlySpan<byte> rom,
        int origin,
        CocoMemoryArea? area,
        bool isKnown)
    {
        (AssemblyResult? lines, AssemblyResult? names) = SdkRomPart.FindWithNames(
            debug,
            CocoSdkModules.Symbols,
            sdk,
            source,
            versions,
            assemble,
            area ?? CocoMemoryArea.ColorBasic,
            rom,
            origin,
            M6809Isa.Name);

        string path = Path.Join(sdk, source);
        if (names is null && lines is not null && InputFirmware.Bytes(lines, origin, rom.Length).SequenceEqual(rom))
        {
            names = lines;
        }

        if (names is null && isKnown && SdkFiles.Exists(path)) { names = assemble(path, versions[0]); }
        lines ??= names;
        if (lines is not null) { debug.Add(new SourceMapModule(lines, area)); }
        return names;
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = Dragon ? DebugMachines.Dragon : DebugMachines.Coco,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        string[] rows = _machine.Bus.TextRows();
        return new JsonObject
        {
            ["columns"] = rows.Length == 0 ? 32 : rows[0].Length,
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
    public override IReadOnlyList<string> Screens =>
        _machine.Bus.HasArtifactColors ? DebugScreens.WithComposite : DebugScreens.WithColor;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set
        {
            _screen = DebugScreens.Require(value, Screens);
            _machine.Bus.Monitor = _screen switch
            {
                DebugScreens.Composite => CocoMonitor.Composite,
                DebugScreens.Television => CocoMonitor.Television,
                _ => CocoMonitor.Color
            };
        }
    }

    // What has the cartridge slot's ROM space: the ROM CTS selects.
    private string CartridgeText(CocoDiskPak? disk) => _machine.Bus.CartridgeRom switch
    {
        null => "none",
        { } rom when ReferenceEquals(rom, disk?.Rom) => "disk controller",
        { } rom when ReferenceEquals(rom, _machine.Bus.Rs232Pak?.Rom) => "RS-232 Pak's terminal ROM, 4 KB",
        { } pack => $"ROM pack, {pack.Size / 1024.0:0.#} KB"
    };

    // The serial I/O port's cable and rate, and the RS-232 Pak when there is one.
    private string SerialText()
    {
        CocoSerialPort port = _machine.Bus.SerialPort;
        string cable = port.Cable == CocoSerialCable.Printer ? "printer" : "line";
        string text = $"Serial I/O to a {cable} at {port.BaudRate} baud";
        return _machine.Bus.Rs232Pak switch
        {
            null => text,
            { Rom: null } => text + ", RS-232 Pak",
            { Rom: { } rom } when !ReferenceEquals(rom, _machine.Bus.CartridgeRom) =>
                text + ", RS-232 Pak (its ROM not in the slot)",
            _ => text + ", RS-232 Pak with its ROM"
        };
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        if (Dragon) { return DragonHardware(); }
        CocoConfiguration configuration = _machine.Configuration;
        CocoBoard board = configuration.Board;
        bool coco3 = board.HasGime;
        string gime = configuration.GimeRevision == CocoGimeRevision.Gime1987 ? "1987 GIME" : "1986 GIME";
        string vdg = configuration.LowercaseVdg ? "MC6847T1 VDG, with lowercase" : board.PalM ? "MC6847 VDG, PAL-M" : "MC6847 VDG";
        string video = coco3
            ? configuration.RgbMonitor ? $"{gime}, RGB monitor" : $"{gime}, composite monitor"
            : vdg;

        CocoDiskPak? disk = _machine.Bus.DiskController;
        CocoMultiPak? multiPak = _machine.Bus.MultiPak;
        string[] serial = _machine.Bus.Rs232Pak is { } rs232 && multiPak is null
            ? [_machine.Bus.SerialPort.Device.Id, rs232.Device.Id]
            : [_machine.Bus.SerialPort.Device.Id];

        List<HardwareRow> rows =
        [
            new(
                "model",
                "Color Computer",
                ModelName,
                "The launch's model: coco1, coco2 or coco3, or a clone, cp400, mx1600, color64, cd6809, microsep1600 or microsep3."),
            new(
                "cpu",
                "Processor",
                $"{CpuNumber}E at 0.895 MHz",
                "The launch's cpu option: 6809 or 6309. The rate is doubled by the SAM's or GIME's fast rate."),
            new(
                "rom",
                "ROM",
                RomText(),
                board.CloneSet is { } set
                    ? $"The launch's roms option: MAME's {set} set from romDirectory, RETROCORE_COCO_CLONE_ROMS or the cache's coco-clone-roms/extract"
                        + ", else built from the SDK's sources."
                    : "The launch's roms option: MAME's dumps from romDirectory, RETROCORE_COCO_ROMS or the cache's coco-roms/extract, else built from the SDK's sources."),
            new(
                "memory",
                "Memory",
                $"{configuration.RamBytes / 1024} KB",
                "The launch's ramKilobytes option: 4, 16, 32 or 64 KB on a CoCo 1 or 2, 128 or 512 KB on a CoCo 3. A clone has 64 KB, or 16 on a CP 400 or CD-6809, or 128 or 512 KB on a Micro-SEP Model 3."),
            new("video", "Video", video, "The launch's lowercase option on a CoCo 2, or gime and monitor on a CoCo 3."),
            new(
                "cassette",
                "Cassette",
                "Cassette recorder",
                "The cassette port, at 1500 baud.",
                [_machine.Cassette.Id]),
            .. KoalaPad.Row(Pad, "Right joystick", "TRS-80 Touch Pad"),
            new(
                "cartridge",
                "Cartridge",
                CartridgeText(disk),
                "The ROM CTS selects: the launch's cartridge (a ROM pack image), diskController or rs232Pak alone, or in a Multi-Pak (multiPak, or two or more of those) the one in the slot its switch or $FF7F selects.",
                multiPak is null ? [CartridgeSlotIds.Cartridge] : null),
            new(
                "disk",
                "Disk controller",
                disk is not null ? DiskText(disk) : "none",
                (multiPak, disk) switch
                {
                    (not null, not null) => $"In the Multi-Pak's slot {multiPak.SlotOf(disk)}, whose row lists its drives.",
                    (not null, null) => "None of the Multi-Pak's slots holds one.",
                    _ => "The launch's diskController option, on by default when disks are given."
                },
                disk is not null && multiPak is null ? [.. disk.Drives.Select(drive => drive.Id)] : null),
            new(
                "serial",
                "Serial",
                SerialText(),
                "The serial I/O port (the launch's serialCable and serialBaud) and the RS-232 Pak (rs232Pak, or in a Multi-Pak's slot, whose row lists it) send to a file named with Record, and hold what they get until there is one. The launch's printer takes the first's characters in its place.",
                serial),
            LaunchPrinter.SerialRow(_machine.Bus.SerialPort.Printer, "the serial I/O port")
        ];

        if (multiPak is not null) { rows.AddRange(MultiPakRows(multiPak)); }
        return rows;
    }

    // The Multi-Pak: its switch and selection, then each slot with the devices of its pak.
    private IEnumerable<HardwareRow> MultiPakRows(CocoMultiPak multiPak)
    {
        string selected = multiPak.ScsSlot == multiPak.CtsSlot
            ? $"slot {multiPak.CtsSlot} selected"
            : $"SCS to slot {multiPak.ScsSlot}, CTS and CART to slot {multiPak.CtsSlot}";

        yield return new(
            "multiPak",
            "Multi-Pak Interface",
            $"Switch on slot {multiPak.Switch}, {selected}{(multiPak.Latched ? " by software" : "")}",
            "The launch's multiPak option, or two or more of cartridge, diskController and rs232Pak. Its switch selects at "
                + "power-on and RESET; software selects with $FF7F (POKE 65407: 0, 17, 34 and 51 for slots 1 to 4).");

        for (int slot = 1; slot <= CocoMultiPak.SlotCount; slot++)
        {
            CocoPak? pak = multiPak.Slots[slot - 1];
            (string value, string[]? devices) = pak switch
            {
                null => ("empty", null),
                CocoDiskPak controller => (
                    $"Disk controller, {DiskText(controller)}",
                    [.. controller.Drives.Select(drive => drive.Id)]),
                CocoRs232Pak rs232 => (rs232.Rom is null ? "RS-232 Pak" : "RS-232 Pak with its ROM", [rs232.Device.Id]),
                CocoCartridge pack => (
                    $"ROM pack, {pack.Size / 1024.0:0.#} KB{(pack.Autostart ? ", starts itself" : "")}",
                    (string[]?)null),
                _ => ("pak", null)
            };

            string cartridge = slot switch
            {
                1 => CartridgeSlotIds.MultiPakSlot1,
                2 => CartridgeSlotIds.MultiPakSlot2,
                3 => CartridgeSlotIds.MultiPakSlot3,
                _ => CartridgeSlotIds.MultiPakSlot4
            };

            yield return new(
                cartridge,
                $"Multi-Pak slot {slot}",
                value,
                slot == 1 ? "Slot 1, at the front." : slot == 4 ? "Slot 4, at the back, where the owner's manual suggests the disk controller." : $"Slot {slot}.",
                [.. devices ?? [], cartridge]);
        }
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Bus.VideoOutput.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize =>
        (_machine.Bus.VideoOutput.Width, _machine.Bus.VideoOutput.Height);

    private string RomText()
    {
        if (CloneSet is not null)
        {
            CocoBoard board = _machine.Configuration.Board;
            string origin = board.HasGime
                ? "Super Extended Color BASIC 2.0"
                : $"Color BASIC 1.{board.ColorBasicVersion - 10} and Extended Color BASIC 1.{board.ExtendedBasicVersion - 10}";

            return $"{ModelName} BASIC, made from {origin}" + (SdkRoms ? ", built from the SDK's sources" : "");
        }

        if (_machine.Model == CocoModel.Coco3)
        {
            return "Color, Extended and Super Extended Color BASIC 2.0" + (SdkRoms ? ", from the SDK's sources" : "");
        }

        string color = CocoSdkModules.VersionOf(_machine.Bus.ColorBasicRom) is { } version
            ? $"Color BASIC 1.{version - 10}"
            : "Color BASIC";

        string extended = CocoSdkModules.ExtendedVersionOf(_machine.Bus.ExtendedBasicRom) is { } extendedVersion
            ? $", Extended Color BASIC 1.{extendedVersion - 10}"
            : _machine.Bus.HasExtendedBasic ? ", Extended Color BASIC" : "";

        return color + extended + (SdkRoms ? ", from the SDK's sources" : "");
    }

    // The versions of Color and Extended BASIC in the machine: what a clone's were made from, or what the ROMs say.
    private int? ColorVersion => _machine.Configuration.Board.ColorBasicVersion is > 0 and var version
        ? version
        : CocoSdkModules.VersionOf(_machine.Bus.ColorBasicRom);

    private int? ExtendedVersion => _machine.Configuration.Board.ExtendedBasicVersion is > 0 and var version
        ? version
        : CocoSdkModules.ExtendedVersionOf(_machine.Bus.ExtendedBasicRom);

    // The disk controller's row: its chip and its ROM's version.
    private string DiskText(CocoDiskPak disk) =>
        CocoSdkModules.DiskVersionOf(disk.Rom.Bytes) is { } version
            ? $"WD1793, Disk Extended Color BASIC 1.{version - 10}"
            : _machine.Model switch
            {
                CocoModel.Cp400 => "WD1793, the CP 450's Disk BASIC",
                CocoModel.Cd6809 => "WD1793, Codimex's Disk BASIC",
                _ => "WD1793, Disk Extended Color BASIC"
            };

    private string ModelName => _machine.Model switch
    {
        CocoModel.Coco1 => "Color Computer 1",
        CocoModel.Coco2 => "Color Computer 2",
        CocoModel.Coco3 => "Color Computer 3",
        _ => _machine.Configuration.Board.Name
    };

    private JsonObject VideoObject() => new JsonObject
    {
        ["width"] = _machine.Bus.VideoOutput.Width,
        ["height"] = _machine.Bus.VideoOutput.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Bus.VideoOutput.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        return new JsonObject
        {
            ["width"] = _machine.Bus.VideoOutput.Width,
            ["height"] = _machine.Bus.VideoOutput.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }
}
