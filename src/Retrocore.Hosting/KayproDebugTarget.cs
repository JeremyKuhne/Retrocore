// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines.Kaypro;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Kaypro II or Kaypro 4: its Z80, with the SDK's monitor ROM source, the screen, the drives and the RAM under the ROM.
/// </summary>
internal sealed partial class KayproDebugTarget
    : MachineDebugTarget<Z80Stepper<KayproDebugTarget.Core>>
{
    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly KayproMachine _machine;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.Green;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal KayproDebugTarget(KayproMachine machine)
        : base(machine)
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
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
    internal KayproMachine Machine => _machine;

    /// <summary>
    ///  Gets drive A, which a cpm target's disk goes in.
    /// </summary>
    internal Machines.Chips.FloppyDrive BootDrive => _machine.Drives[0];

    private bool IsKaypro4 => _machine.Model == KayproModel.Kaypro4;

    // The machine's name, as the badge on it.
    private string Name => NameOf(_machine.Model);

    private static string NameOf(KayproModel model) => model == KayproModel.Kaypro4 ? "Kaypro 4" : "Kaypro II";

    /// <inheritdoc/>
    public override string ThreadName => $"{Name} Z80";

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
    public override bool Accelerated => FastDisk && _machine.Bus.Disks.IsBusy;

    /// <summary>
    ///  Gets or sets whether the machine runs unthrottled while the disk controller is busy.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x0100;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => KayproMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Kaypro2";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("CP/M page zero", 0x0000, 256);

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions { get; } =
    [
        new("CP/M page zero", 0x0000, 0x100, "ram"),
        new("Transient program area", 0x0100, 0xE300, "ram"),
        new("Monitor ROM's disk buffers and tables", 0xFC00, 0x400, "ram"),
        new("Video RAM, while the ROM is banked in", 0x3000, 0x1000, "video", offset => Line(offset))
    ];

    /// <inheritdoc/>
    public override IReadOnlyList<DebugMemoryBank> Banks => field ??= CreateBanks();

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is not ("AF" or "AF'") ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A CP/M program's call of the BDOS, read from RAM, as the BIOS may have the ROM banked in by now.
    ///  </para>
    /// </remarks>
    public override string? SystemCallMade(in DebugFrame caller) =>
        CpmBdos.Call((ushort)caller.ProgramCounter, (byte)(s_registers.Value(caller, "C") ?? 0), _machine.Bus.PeekRam);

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
    /// <remarks>
    ///  <para>
    ///   A program loads into RAM whether or not the ROM is banked over it, as a CP/M program loads at <c>$0100</c>.
    ///   One that reaches under the ROM banks it out, as CP/M has it, so the program runs from RAM even when the
    ///   machine has not booted.
    ///  </para>
    /// </remarks>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException($"Program must fit in the 64K of RAM; it ends at ${address + bytes.Length - 1:X4}.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            _machine.Bus.PokeRam((ushort)(address + index), bytes[index]);
        }

        if (bytes.Length > 0 && address < KayproBus.BankEnd) { _machine.Bus.BankRomOut(); }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string sources = KayproSdkModules.SourceDirectory(directory);
        AddMbasic(debug, sources);

        // For any area, as the SDK's is: the transfer routines run at the top of RAM.
        AddFolderModules(
            debug,
            (_, socket) => socket == "monitor" ? [new(Area: null, 0, KayproRoms.MonitorSizeOf(_machine.Model))] : []);

        AddMonitor(debug, sources);

        // After the ROM, so that a routine's name is the ROM's: CP/M's BIOS has the same names for the constants it calls
        // the ROM by.
        AddCpm(debug, sources);
    }

    private void AddMonitor(DebugInfo debug, string sources)
    {
        AssemblyResult? result = SdkRomPart.Find(
            debug,
            KayproSdkModules.Symbols,
            sources,
            KayproSdkModules.MonitorSource,
            [_machine.Model],
            KayproSdkModules.AssembleMonitor,
            KayproMemoryArea.Rom,
            MonitorImage);

        if (result is null) { return; }

        // Not bound to the ROM's area: the transfer routines run where the ROM copies them, at the top of RAM, and each
        // statement applies wherever memory holds its bytes.
        debug.Add(new SourceMapModule(result, area: null));
    }

    // Adds CP/M's sources. Each statement applies while memory holds its bytes, so a disk with another CP/M shows none.
    private static void AddCpm(DebugInfo debug, string sources)
    {
        string folder = Path.Join(sources, KayproSdkModules.CpmFolder);
        if (!SdkFiles.DirectoryExists(folder)) { return; }
        foreach (KayproCpmPart part in Enum.GetValues<KayproCpmPart>())
        {
            // Nothing in the boot record runs.
            if (part == KayproCpmPart.BootRecord) { continue; }
            debug.Add(new SourceMapModule(KayproSdkModules.AssembleCpm(part, folder), area: null));
        }
    }

    /// <summary>
    ///  Gets the monitor ROM the machine runs.
    /// </summary>
    internal byte[] MonitorImage { get; init; } = [];

    /// <summary>
    ///  Gets whether the monitor ROM was built from the SDK's sources rather than loaded from a dump.
    /// </summary>
    internal bool SdkRoms { get; init; }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Kaypro2,
        ["model"] = Name,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        KayproVideo video = _machine.Bus.Video;
        string[] rows = new string[KayproVideo.Rows];
        for (int row = 0; row < rows.Length; row++)
        {
            char[] line = new char[KayproVideo.Columns];
            for (int column = 0; column < line.Length; column++)
            {
                char character = video.Character(video.Displayed(row, column));
                line[column] = character == '\0' ? '.' : character;
            }

            rows[row] = new string(line);
        }

        return new JsonObject
        {
            ["columns"] = KayproVideo.Columns,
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
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new(
            "model",
            Name,
            "Z80 at 2.5 MHz",
            IsKaypro4
                ? "Kaypro's first Kaypro 4 (1983), with 81-232 ROM."
                : "Non-Linear Systems' Kaypro II (1982), with 81-149C ROM."),
        RomRow(
            (IsKaypro4 ? "Monitor ROM 81-232 (4K)" : "Monitor ROM 81-149C (2K)") + (SdkRoms ? ", from the SDK's sources" : ""),
            "The launch's roms option: MAME's dumps from romDirectory, RETROCORE_KAYPRO_ROMS or the cache's kaypro folder, else built from the SDK's sources."),
        new("memory", "Memory", "64 KB, with 4 KB of video RAM", "The ROM and video RAM bank over $0000-$3FFF while the system port's bit 7 is set."),
        new(
            "chips",
            "Peripherals",
            "Z80 SIO and two Z80 PIOs",
            "The keyboard is on the SIO's channel B. The serial port (channel A) sends to a file named with Record, and holds what it gets until there is one; it takes what is typed in its terminal or sent from a file.",
            [_machine.Bus.Serial.Id]),
        LaunchPrinter.Row(_machine.Bus.PrinterPort),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "keyboard speaker",
            "The launch's sound option: the keyboard's bell and key clicks."),
        new(
            "disk",
            "Disk controller",
            "FD1793",
            $"Two 5¼-inch {(IsKaypro4 ? "double" : "single")}-sided double-density drives, A and B.",
            [.. _machine.Drives.Select(drive => drive.Id)])
    ];

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.Monochrome;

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

    // A video RAM offset's place on the screen.
    private static string Line(int offset) => (offset % KayproVideo.LineBytes) < KayproVideo.Columns && offset / KayproVideo.LineBytes < KayproVideo.Rows
        ? $"line {offset / KayproVideo.LineBytes}, column {offset % KayproVideo.LineBytes}"
        : "not shown";

    // Whether an address is in video RAM's window, which the video bank's accessors would otherwise wrap into.
    private static bool IsVideo(ushort address) => address is >= KayproBus.VideoStart and < KayproBus.BankEnd;

    private List<DebugMemoryBank> CreateBanks()
    {
        KayproBus bus = _machine.Bus;
        return
        [
            new(
                "ram",
                "RAM under the ROM",
                [KayproMemoryArea.Ram],
                [(0x0000, KayproBus.BankEnd)],
                address => address < KayproBus.BankEnd ? bus.PeekRam(address) : null,
                (address, value) =>
                {
                    if (address >= KayproBus.BankEnd) { return false; }
                    bus.PokeRam(address, value);
                    return true;
                },
                ReadsHere: address => bus.Area(address) == KayproMemoryArea.Ram),
            new(
                "rom",
                "Monitor ROM",
                [KayproMemoryArea.Rom],
                [(0x0000, KayproRoms.MonitorSizeOf(_machine.Model))],
                address => MonitorImage.Length > address ? MonitorImage[address] : null,
                Poke: null),
            new(
                "video",
                "Video RAM",
                [KayproMemoryArea.Video],
                [(KayproBus.VideoStart, KayproVideo.Size)],
                address => IsVideo(address) ? bus.Video.Read(address - KayproBus.VideoStart) : null,
                (address, value) =>
                {
                    if (!IsVideo(address)) { return false; }
                    bus.Video.Write(address - KayproBus.VideoStart, value);
                    return true;
                })
        ];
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
