// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The TRS-80 Model III, 4 or 4P as the debugger sees it: a Z80, the memory map the machine has selected, its 64x16
///  or 80x24 display, keyboard, cassette and disks.
/// </summary>
internal sealed partial class Trs80Model3DebugTarget
    : MachineDebugTarget<Z80Stepper<Trs80Model3DebugTarget.Core>>
{
    // Where Level II keeps the stack pointer as each statement begins.
    private const ushort SavedStack = 0x40E8;

    // Where Level II keeps the line running.
    private const ushort Level2CurrentLine = 0x40A2;

    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly Trs80Model3Machine _machine;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.White;
    private BasicRom? _basicRom;
    private Trs80Level1Basic? _level1;


    /// <summary>
    ///  Creates the target for a launched machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Trs80Model3DebugTarget(Trs80Model3Machine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true)
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Trs80Model3Machine Machine => _machine;

    /// <summary>
    ///  Gets the cassette recorder, which a level2 target's tape goes in; null on the Model 4P, which has none.
    /// </summary>
    internal Trs80CassetteDrive? BootDeck => _machine.Cassette;

    private string ModelName => _machine.Configuration.Variant switch
    {
        Trs80Model3Variant.Model4 => "Model 4",
        Trs80Model3Variant.Model4P => "Model 4P",
        _ => "Model III"
    };

    /// <inheritdoc/>
    public override string ThreadName => $"{ModelName} Z80";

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
    ///   Drive select's wait bit holds the Z80 until the disk controller asks for data or finishes, or for 1,024 µs.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => _machine.Bus.WaitRequested && !_machine.Processor.IsInstructionBoundary;

    /// <inheritdoc/>
    /// <remarks>
    ///  The machine runs as fast as it can while the cassette plays or records, unless the launch asks not to.
    /// </remarks>
    public override bool Accelerated => FastCassette && _machine.Cassette is { Activity: not DeviceActivity.Idle };

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x7000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Trs80Model3MemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => _machine.Configuration.IsModel4 ? "Model4" : "Model3";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Communication region", 0x4000, 256);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Model III's map; the Model 4's and 4P's switch, so they name only the memory scope.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions => _machine.Configuration.Variant == Trs80Model3Variant.Model3
        ? s_model3Regions
        : [new(MemoryScope.Name, MemoryScope.Start, MemoryScope.Length, "ram")];

    private static readonly DebugRegion[] s_model3Regions =
    [
        new("ROM", 0x0000, 0x3800, "rom"),
        new("Printer", 0x37E8, 0x2, "io"),
        new("Keyboard", 0x3800, 0x400, "io"),
        new("Video", 0x3C00, 0x400, "video", DebugRegion.Rows(64)),
        new("Communication region", 0x4000, 0x100, "ram")
    ];

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is not ("AF" or "AF'") ? base.PointsTo(register, value) : null;

    /// <inheritdoc cref="Trs80DebugTarget.RunTapeBootCycles(int)"/>
    internal void RunTapeBootCycles(int cycles) => Stepper.RunTapeBoot(cycles);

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

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _machine.Bus.Video;

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            if (address + index > 0xFFFF || _machine.Bus.Area((ushort)(address + index)) != Trs80Model3MemoryArea.Ram)
            {
                throw new ArgumentException($"Program must fit in RAM; ${address + index:X4} is not RAM.");
            }
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.Write((ushort)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The source is the build of <c>Model3.asm</c>, <c>Model4PBoot.asm</c> or, for Level I, <c>Level1.asm</c>
    ///   with <c>MODEL = 3</c>, whose bytes are the running ROM's, so a dump of another revision gets none. A source of
    ///   the user's is used for any. The Model III's and Model 4's BASIC is Level II's, at Level II's addresses, so the
    ///   BASIC debugger reads it as it reads the Model I's.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, static (_, socket) => socket switch
        {
            "characters" => [],
            "rom-a" => [new(Trs80Model3MemoryArea.Rom, 0, 0x2000)],
            "rom-b" => [new(Trs80Model3MemoryArea.Rom, 0x2000, 0x1000)],
            "rom-c" => [new(Trs80Model3MemoryArea.Rom, 0x3000, 0x800)],
            _ => [new(Trs80Model3MemoryArea.Rom, 0, Trs80Model3Roms.BootSize)]
        });

        string folder = Trs80SdkModules.SourceDirectory(directory);
        bool isLevel1 = _machine.Configuration.Rom == Trs80Rom.Level1;
        bool isBoot = !isLevel1 && _machine.Configuration.Variant == Trs80Model3Variant.Model4P;
        string source = isLevel1 ? "Level1.asm" : isBoot ? "Model4PBoot.asm" : "Model3.asm";
        (int Model, char RomC)[] versions = isLevel1 || isBoot
            ? [(3, 'C')]
            : _machine.Configuration.Variant == Trs80Model3Variant.Model4 ? [(4, 'C'), (3, 'C')] : [(3, 'C'), (3, 'B')];

        (AssemblyResult? lines, AssemblyResult? names) = SdkRomPart.FindWithNames(
            debug,
            Trs80SdkModules.Symbols,
            folder,
            source,
            versions,
            Assemble,
            Trs80Model3MemoryArea.Rom,
            SystemRomImage);

        if (lines is not null) { debug.Add(new SourceMapModule(lines, Trs80Model3MemoryArea.Rom)); }
        if (isBoot) { return; }
        names ??= FolderSource(isLevel1 ? "ST_RUN_4" : "NEWSTT");
        if (names is null) { return; }
        if (isLevel1)
        {
            _level1 = Trs80Level1Basic.From(
                names.Symbols,
                this,
                () => _machine.Processor.Registers,
                registers => _machine.Processor.Registers = registers,
                Stepper.Calls.Reset);

            return;
        }

        _basicRom = BasicRom.From(
            names.Symbols,
            "READY",
            run: "ST_RUN",
            resume: "ST_CONT",
            [("CONSTP", "CONSTP"), ("PRGEND", "PRGEND")]);

        AssemblyResult Assemble(string path, (int Model, char RomC) version)
        {
            if (isLevel1) { return Trs80SdkModules.AssembleLevel1(path, version.Model); }
            return isBoot
                ? Trs80SdkModules.AssembleModel4PBoot(path)
                : Trs80SdkModules.AssembleModel3(path, version.Model, version.RomC);
        }
    }

    /// <summary>
    ///  Gets the ROM the machine was launched with: the 14K system ROM, or the 4P's boot ROM.
    /// </summary>
    internal byte[] SystemRomImage { get; init; } = [];

    /// <summary>
    ///  Gets whether the ROMs were built from the SDK's sources rather than loaded from dumps.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    public override BasicDialect? Basic => _machine.Configuration switch
    {
        { Variant: Trs80Model3Variant.Model4P } => null,
        { Rom: Trs80Rom.Level1 } => BasicDialect.Level1,
        _ => BasicDialect.Level2
    };

    /// <inheritdoc/>
    public override BasicRom? BasicRom => _level1?.Rom ?? _basicRom;

    /// <inheritdoc/>
    public override int BasicTextPointer => _level1?.TextPointer ?? _machine.Processor.Registers.HL;

    /// <inheritdoc/>
    public override int BasicStack => _level1?.Stack ?? (Peek(SavedStack) | (Peek((ushort)(SavedStack + 1)) << 8));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Level II's current line is at <c>$40A2</c>, as on the Model I.
    ///  </para>
    /// </remarks>
    public override int BasicCurrentLine => Basic switch
    {
        null => 0,
        Level1Dialect => _level1?.LineNumber ?? Level1Dialect.CurrentLineNumber(BasicMemory),
        _ => Peek(Level2CurrentLine) | (Peek((ushort)(Level2CurrentLine + 1)) << 8)
    };

    /// <inheritdoc/>
    public override bool BasicInDirectMode => _level1 is { } level1
        ? level1.LineAddress == 0
        : Basic is not { } dialect || dialect.InDirectMode(BasicMemory);

    /// <inheritdoc/>
    public override (int Line, int Address)? BasicStatementStart(ushort pc)
    {
        if (_level1 is { } level1) { return level1.StatementStart(pc); }
        return _basicRom is { } rom && pc == rom.Gone ? (BasicCurrentLine, BasicTextPointer + 1) : null;
    }

    /// <inheritdoc/>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs => _level1?.Gosubs;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Level II's frames are read from the stack Level II saves, not from the stack pointer.
    ///  </para>
    /// </remarks>
    public override int BasicLiveStack => _level1?.Stack ?? 0;

    /// <inheritdoc/>
    public override int BasicForSize => _level1 is null ? 0 : Trs80Level1Basic.ForSize;

    /// <inheritdoc/>
    public override (int Code, string Message, bool Handled) BasicError() => _level1?.Error() ?? (0, "error", false);

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        if (_level1 is not { } level1)
        {
            throw new NotSupportedException("This machine has no BASIC.");
        }

        level1.SetStatement(line, textPointer);
    }

    /// <inheritdoc/>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        if (_level1 is { } level1)
        {
            level1.EnterPrompt();
            return;
        }

        _machine.Processor.Registers = Trs80Level2Basic.EnterPrompt(BasicMemory, _machine.Processor.Registers, rom);
        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    public override bool InRom(uint address) => _machine.Bus.Area((ushort)address) == Trs80Model3MemoryArea.Rom;

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Trs80Model3,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        Trs80Model3Video video = _machine.Bus.Video;
        int step = video.WideCharacters ? 2 : 1;
        int columns = video.Eighty ? 80 : 64;
        string[] rows = new string[video.Rows];
        for (int row = 0; row < rows.Length; row++)
        {
            char[] line = new char[columns / step];
            for (int column = 0; column < line.Length; column++)
            {
                byte code = video.Displayed(row, column * step);
                line[column] = code switch
                {
                    0x80 => ' ',
                    0xBF => '█',
                    >= 0x80 and < 0xC0 => '▒',
                    >= 0x20 and < 0x7F => (char)code,
                    _ => '.'
                };
            }

            rows[row] = new string(line);
        }

        return new JsonObject
        {
            ["columns"] = columns / step,
            ["rows"] = rows.ToJsonArray(),
            ["video"] = VideoObject(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Trs80Model3Configuration configuration = _machine.Configuration;
        bool model4P = configuration.Variant == Trs80Model3Variant.Model4P;
        List<HardwareRow> rows =
        [
            new(
                "model",
                $"TRS-80 {ModelName}",
                configuration.IsModel4 ? "Z80 at 2.03 or 4.06 MHz" : "Z80 at 2.03 MHz",
                "The launch's model: 3 (the default), 4 or 4p."),
            RomRow(
                (model4P ? "Boot ROM (4K)" : configuration.Rom == Trs80Rom.Level1 ? "Level I BASIC (4K)" : "Model III ROM (14K)")
                    + (SdkRoms ? ", from the SDK's sources" : ""),
                "MAME's dumps, from romDirectory, RETROCORE_TRS80_ROMS or the cache's trs80-roms folder, or the SDK's build of the same chips; the launch's roms option chooses, and its rom option picks Level I."),
            new(
                "memory",
                "Memory",
                $"{configuration.RamKilobytes} KB",
                configuration.IsModel4
                    ? "The launch's ramKilobytes option: 64 or 128 KB, the second 64K banked through port $84."
                    : "The launch's ramKilobytes option: 16, 32 or 48 KB.")
        ];

        if (_machine.Cassette is { } cassette)
        {
            rows.Add(new(
                "cassette",
                "Cassette",
                "Cassette recorder",
                configuration.Rom == Trs80Rom.Level1
                    ? "The cassette port, at 250 baud for Level I."
                    : "The cassette port, at 500 or 1500 baud.",
                [cassette.Id]));
        }

        rows.Add(LaunchPrinter.Row(_machine.Bus.PrinterPort));

        rows.Add(new(
            "disk",
            "Disk controller",
            _machine.Bus.HasDiskController ? "FD1793" : "none",
            "The launch's diskController option, on by default when disks are given.",
            _machine.Bus.HasDiskController ? [.. _machine.Drives.Select(drive => drive.Id)] : null));

        return rows;
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.WhiteMonochrome;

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
    public override (int Width, int Height) VideoSize => (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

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
        DebugScreens.Show(_pixels, _screen);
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
