// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD or Classic: its 68000 and memory, the screen, the
///  keyboard, the mouse, the floppy drives, the Plus's and later ones' SCSI hard disks, the serial ports and the clock
///  with its parameter RAM.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 68000's 24-bit addresses, as the board decodes them now: until the ROM turns the overlay
///   off, as it does soon after a reset, the ROM is at 0 and RAM at <c>$600000</c>.
///  </para>
/// </remarks>
internal sealed partial class MacDebugTarget
    : MachineDebugTarget<M68000Stepper<MacDebugTarget.Core>>, IRecordingTarget, IMediaSkipTarget
{
    private static readonly DebugRegisters s_registers = new(M68000Isa.Description);

    // What the source of the Macintosh Classic's ROM has otherwise than the chip, to the ROM's end: the ROM's sum, those
    // of the first half's even and odd bytes, and the two parts of the startup disk.
    private static readonly (int From, int To)[] s_classicDisk =
        [(0, 4), (0x30, 0x38), (0x2_2924, 0x3_1B2A), (0x4_0000, 0x8_0000)];

    private const string LowMemorySource = "LowMemory.asm";
    private const string LowMemory128KRomSource = "LowMemory128KRom.asm";
    private const string LowMemory256KRomSource = "LowMemory256KRom.asm";
    private const string PlusRomSource = "PlusRom.asm";
    private const string Rom64KSource = "Rom64K.asm";
    private const string SeRomSource = "SeRom.asm";
    private const string TransceiverSource = "AdbTransceiver.asm";
    private const int RomOrigin = 0x40_0000;

    // Where the ROMs put the system heap, after their globals and the trap tables.
    private const int HeapStart64KRom = 0xB00;
    private const int HeapStart128KRom = 0x1400;
    private const int HeapStart256KRom = 0x1600;

    private readonly MacintoshMachine _machine;
    private readonly byte[] _pixels;
    private string _screen = DebugScreens.White;
    private string? _parameterMemoryPath;
    private byte[]? _savedParameterMemory;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal MacDebugTarget(MacintoshMachine machine)
        : base(machine)
    {
        _machine = machine;
        int heap = machine.Model.IsSE ? HeapStart256KRom : HasLargeRom ? HeapStart128KRom : HeapStart64KRom;
        Regions =
        [
            new("Exception vectors", 0x0000, 0x100, "ram"),
            new("System globals", 0x0100, heap - 0x100, "ram")
        ];

        Stepper = new(new Core(machine), (address, _) => machine.Peek(address));
        _pixels = new byte[machine.Bus.Video.Width * machine.Bus.Video.Height * 4];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/media"] = Media,
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["mac/key"] = PressKey,
            ["mac/mouse"] = Mouse,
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
    internal MacintoshMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => "Macintosh 68000";

    /// <inheritdoc/>
    public override string Cpu => M68000Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M68000Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M68000Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter & M68000Frames.AddressMask;
        set
        {
            M68000Registers registers = _machine.Processor.Registers;
            registers.ProgramCounter = value & M68000Frames.AddressMask;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Between boundaries, the 68000 runs an interrupt's or a trace's sequence rather than an instruction. An
    ///   address error's is not one: it cuts short the instruction it faults in.
    ///  </para>
    /// </remarks>
    public override bool IsTakingInterrupt =>
        !_machine.Processor.IsInstructionBoundary
            && _machine.Processor.Sequence is M68000Sequence.Interrupt or M68000Sequence.Trace;

    /// <inheritdoc/>
    public override int InstructionSteps => LisaDebugTarget.StepsPerInstruction;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    /// <remarks>
    ///  <para>
    ///   Where the 64K ROM reads a disk's boot blocks to: above the system's heap and the ROM's own stack, which goes
    ///   down from <c>$FC00</c>, and below the 128K's screen. The stack of the later models' ROMs goes down from the
    ///   middle of memory.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x01_0000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => MacMemoryArea.Ram;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => _machine.Model.Name;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } =
        ["D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7", "A0", "A1", "A2", "A3", "A4", "A5", "A6"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Exception vectors", 0x0000, 0x100);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 64K ROM's system keeps its globals from <c>$100</c> to <c>$AFF</c>, among them the trap dispatch table
    ///   from <c>$400</c> to <c>$7FF</c> (<em>Inside Macintosh</em>'s "Programming Macintosh Applications in Assembly
    ///   Language", its figure of RAM's organization). The 128K ROM's keeps them to <c>$13FF</c>, with the Operating
    ///   System's table from <c>$400</c> and the Toolbox's from <c>$C00</c> (Volume IV, "Using Assembly Language"). The
    ///   Macintosh SE's ROM keeps them to <c>$15FF</c>, with the Toolbox's table from <c>$E00</c>, as its dispatcher
    ///   and the <c>SysZone</c> it sets have it.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions { get; }

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => M68000CallStack.CallAt(this, address);

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Toolbox's or Operating System's routine that the caller's trap word calls.
    ///  </para>
    /// </remarks>
    public override string? SystemCallMade(in DebugFrame caller) =>
        MacTraps.Name(WordAt(caller.ProgramCounter));

    /// <inheritdoc/>
    public override string? SystemCallWord(ushort word) => MacTraps.Name(word);

    /// <inheritdoc/>
    public override IReadOnlyList<SystemCallSet> SystemCallSets { get; } = [MacTraps.Set];

    /// <inheritdoc/>
    public override SystemCall? SystemCall(uint address)
    {
        ushort word = WordAt(address);
        return MacTraps.IsTrap(word) ? new(MacTraps.Set, word) : null;
    }

    /// <inheritdoc/>
    public override string? DescribeSystemCall(uint address)
    {
        M68000Registers registers = _machine.Processor.Registers;
        return SystemCall(address) is { } call
            ? MacTraps.Describe(call, registers.A0, registers.D0, registers.A7, Peek)
            : null;
    }

    private ushort WordAt(uint address) => (ushort)((Peek(address) << 8) | Peek(address + 1));

    /// <inheritdoc cref="IProgramLoader.Load"/>
    /// <remarks>
    ///  <para>
    ///   A program loads into RAM, whether or not the overlay has the ROM at its address now.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The program does not fit in RAM.</exception>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        Span<byte> ram = _machine.Bus.Ram;
        if (address < 0 || address + bytes.Length > ram.Length)
        {
            throw new ArgumentException(
                $"Program must fit in the {_machine.Model.Name}'s {ram.Length / 1024} KB of RAM; it ends at "
                    + $"${address + bytes.Length - 1:X6}.");
        }

        bytes.CopyTo(ram[address..]);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The SDK's equates of the system's low-memory globals, <c>LowMemory.asm</c> in the <c>Macintosh</c> folder (or
    ///   in <paramref name="directory"/> itself), name them once the ROM turns the overlay off, which puts RAM there.
    ///   <c>LowMemory128KRom.asm</c> has the ones that only the 128K ROM and later ones keep, and
    ///   <c>LowMemory256KRom.asm</c> the Macintosh SE's own.
    ///  </para>
    ///  <para>
    ///   The source of the Macintosh Plus's ROM, <c>PlusRom.asm</c> beside them, maps the running ROM when that has
    ///   the same bytes as one of the source's three revisions. The 512K enhanced can have the third too. In the same way
    ///   <c>Rom64K.asm</c> maps the Macintosh 128K's and 512K's, and <c>SeRom.asm</c> the Macintosh SE's and SE FDHD's,
    ///   and the Classic's but for the startup disk in it and the sums over that. Without its source, a ROM has its symbol
    ///   file's listing.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string root = directory ?? SdkModules.RomDirectory;
        AddLowMemory(debug, root, LowMemorySource);
        if (HasLargeRom) { AddLowMemory(debug, root, LowMemory128KRomSource); }
        if (_machine.Model.IsSE) { AddLowMemory(debug, root, LowMemory256KRomSource); }
        AddRom(debug, root);
    }

    // Whether the ROM is the 128K one or the Macintosh SE's, and not one of the two 64K ones.
    private bool HasLargeRom => _machine.Model.RomSize >= 0x2_0000;

    private void AddLowMemory(DebugInfo debug, string root, string name)
    {
        string source = SourcePath(root, name);
        if (!SdkFiles.Exists(source)) { return; }

        AssemblyResult result = AssembleLowMemory(source);
        if (!result.Success) { return; }
        debug.Add(new SourceMapModule(
            result,
            area: null,
            condition: (_, _) => !_machine.Bus.IsOverlaid,
            equates: M68000Isa.Description));
    }

    private void AddRom(DebugInfo debug, string root)
    {
        string source = RomSource(_machine.Model);
        byte[] rom = _machine.Bus.Rom.ToArray();
        RomPart part = new(
            Symbols,
            SourceFolder(root),
            source,
            Path.GetFileNameWithoutExtension(source),
            rom,
            RomOrigin,
            M68000Isa.Name)
        {
            IsBuildOf = result => IsBuildOf(rom, RomBytes(result).Span, _machine.Model)
        };

        // The launch may have built it already, from the same folder.
        part.Add(debug, MacMemoryArea.Rom, path => BuiltRom is { } built && !SdkFiles.IsUsers(path) ? built : source switch
        {
            SeRomSource => AssembleSeRom(path, _machine.Model),
            PlusRomSource => AssemblePlusRom(path, PlusRomRevision(rom)),
            _ => AssembleRom64K(path, Rom64KModel(rom))
        });
    }

    /// <summary>
    ///  Gets whether a ROM is a source's build. For Apple's ROM of the Macintosh Classic this leaves out its startup
    ///  disk, which the source doesn't have, and the sums over it.
    /// </summary>
    /// <param name="rom">The ROM.</param>
    /// <param name="built">The source's build of the ROM.</param>
    /// <param name="model">The model that has it.</param>
    /// <returns>Whether all of the code and data that the source has is the same.</returns>
    internal static bool IsBuildOf(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> built, MacModel model)
    {
        if (!model.IsClassic) { return rom.SequenceEqual(built); }
        if (rom.Length != built.Length) { return false; }

        int start = 0;
        foreach ((int from, int to) in s_classicDisk)
        {
            if (!rom[start..from].SequenceEqual(built[start..from])) { return false; }
            start = to;
        }

        return true;
    }

    /// <summary>
    ///  Gets the symbol files of the ROMs, by model, and for the Macintosh Plus by revision.
    /// </summary>
    internal static RomSymbolSet Symbols { get; } = new(
        "Symbols",
        ["MacPlus3", "MacPlus1", "MacPlus2", "Mac512K", "Mac128K", "MacSE", "MacSEFdhd", "MacClassic"],
        static directory =>
        [
            .. from source in (string[])[PlusRomSource, Rom64KSource, SeRomSource]
               select Path.Join(SourceFolder(directory ?? SdkModules.RomDirectory), source)
        ],
        new()
        {
            ["mac128k"] = "Mac128K",
            ["mac512k"] = "Mac128K",
            ["mac512ke"] = "MacPlus3",
            ["macplus"] = "MacPlus3",
            ["macse"] = "MacSE",
            ["macsefdhd"] = "MacSEFdhd",
            ["macclassic"] = "MacClassic"
        });

    /// <summary>
    ///  Gets the folder of the ROMs' sources.
    /// </summary>
    /// <param name="root">The SDK's ROM folder, or the folder itself.</param>
    /// <returns>The folder.</returns>
    internal static string SourceFolder(string root)
    {
        string[] sources = [LowMemorySource, PlusRomSource, Rom64KSource, SeRomSource];
        return sources.Any(source => SdkFiles.Exists(Path.Join(root, source))) ? root : Path.Join(root, "Macintosh");
    }

    /// <summary>
    ///  Gets the addresses, first and last, of what the source of the Macintosh Classic's ROM has otherwise than the chip.
    /// </summary>
    internal static (int From, int To)[] ClassicDiskAddresses =>
        [.. s_classicDisk.Select(range => (RomOrigin + range.From, RomOrigin + range.To - 1))];

    // The SDK's source of a model's ROM.
    private static string RomSource(MacModel model) =>
        model.IsSE ? SeRomSource : model.RomSize == MacModel.MacPlus.RomSize ? PlusRomSource : Rom64KSource;

    // One of the SDK's sources, in its ROM folder's Macintosh folder or in the folder given itself.
    private static string SourcePath(string root, string name)
    {
        string direct = Path.Join(root, name);
        return SdkFiles.Exists(direct) ? direct : Path.Join(root, "Macintosh", name);
    }

    /// <summary>
    ///  Gets the SDK's build of the ROM that the launch runs, or null when it runs a dump.
    /// </summary>
    internal AssemblyResult? BuiltRom { get; init; }

    /// <summary>
    ///  Assembles the SDK's source of the Macintosh Plus's ROM where the ROM runs, at <c>$400000</c>.
    /// </summary>
    /// <param name="path">The <c>PlusRom.asm</c> source.</param>
    /// <param name="revision">The ROM's revision, 1 to 3.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssemblePlusRom(string path, int revision = 3) =>
        AssembleRom(path, MacModel.MacPlus.RomSize, ("REVISION", revision));

    /// <summary>
    ///  Assembles the SDK's source of the Macintosh 128K's and 512K's ROM where the ROM runs, at <c>$400000</c>.
    /// </summary>
    /// <param name="path">The <c>Rom64K.asm</c> source.</param>
    /// <param name="model">Which Macintosh's ROM, 128 or 512.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleRom64K(string path, int model = 512) =>
        AssembleRom(path, MacModel.Mac512K.RomSize, ("MODEL", model));

    /// <summary>
    ///  Assembles the SDK's source of the Macintosh SE's, SE FDHD's and Classic's ROMs where the ROM runs, at
    ///  <c>$400000</c>. The Classic's has zeros in the place of its startup disk.
    /// </summary>
    /// <param name="path">The <c>SeRom.asm</c> source.</param>
    /// <param name="model">The model whose ROM to build.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleSeRom(string path, MacModel model) => AssembleRom(
        path,
        model.RomSize,
        ("FDHD_ROM", model.HasSuperDrives ? 1 : 0),
        ("CLASSIC_ROM", model.IsClassic ? 1 : 0));

    /// <summary>
    ///  Assembles the SDK's source of the firmware of the Macintosh SE's Apple Desktop Bus transceiver, whose words have
    ///  the low byte first, as the dump's do.
    /// </summary>
    /// <param name="path">The <c>AdbTransceiver.asm</c> source.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleTransceiver(string path) =>
        LisaDebugTarget.AssembleChip(path, origin: 0, AdbTransceiver.FirmwareSize);

    private static AssemblyResult AssembleRom(string path, int size, params ReadOnlySpan<(string Name, int Value)> symbols)
    {
        string full = Path.GetFullPath(path);
        Dictionary<string, long> predefined = [];
        foreach ((string name, int value) in symbols) { predefined[name] = value; }
        return SourceBuild.AssembleForMachine(
            new AssemblySource(SdkFiles.ReadAllText(full), full),
            new AssemblyOptions(M68000Isa.Name, RomOrigin, size)
            {
                SourceResolver = new SdkSourceResolver(usersFirst: SdkFiles.IsUsers(full)),
                PredefinedSymbols = predefined
            });
    }

    // The revision of a Macintosh Plus's ROM, by the checksum that it starts with; another ROM counts as the third.
    private static int PlusRomRevision(ReadOnlySpan<byte> rom) => BinaryPrimitives.ReadUInt32BigEndian(rom) switch
    {
        0x4D1E_EEE1 => 1,
        0x4D1E_EAE1 => 2,
        _ => 3
    };

    // Which Macintosh a 64K ROM is from, by its checksum: the launch can be of the other one.
    private static int Rom64KModel(ReadOnlySpan<byte> rom) =>
        BinaryPrimitives.ReadUInt32BigEndian(rom) == 0x28BA_61CE ? 128 : 512;

    /// <summary>
    ///  Gets a ROM as its source has it.
    /// </summary>
    /// <param name="result">The source's successful assembly.</param>
    /// <returns>The whole ROM.</returns>
    internal static ReadOnlyMemory<byte> RomBytes(AssemblyResult result) => result.Sections[0].Bytes;

    /// <summary>
    ///  Builds a model's ROM from the SDK's source.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The successful assembly, for <see cref="RomBytes"/>.</returns>
    /// <exception cref="MissingSourceException">The SDK has no source.</exception>
    /// <exception cref="ArgumentException">
    ///  The source has errors, or the folder that <paramref name="directory"/> names has none.
    /// </exception>
    internal static AssemblyResult BuildRom(MacModel model, string? directory = null) =>
        Build(directory, RomSource(model), source => RomSource(model) switch
        {
            SeRomSource => AssembleSeRom(source, model),
            PlusRomSource => AssemblePlusRom(source),
            _ => AssembleRom64K(source, model.Id == DebugMachines.Mac128K ? 128 : 512)
        });

    /// <summary>
    ///  Builds the firmware of the Macintosh SE's Apple Desktop Bus transceiver from the SDK's source.
    /// </summary>
    /// <param name="directory">The SDK's ROM source directory, or null for the installed one.</param>
    /// <returns>The successful assembly, for <see cref="RomBytes"/>.</returns>
    /// <exception cref="MissingSourceException">The SDK has no source.</exception>
    /// <exception cref="ArgumentException">
    ///  The source has errors, or the folder that <paramref name="directory"/> names has none.
    /// </exception>
    internal static AssemblyResult BuildTransceiver(string? directory = null) =>
        Build(directory, TransceiverSource, AssembleTransceiver);

    private static AssemblyResult Build(string? directory, string name, Func<string, AssemblyResult> assemble)
    {
        string root = directory ?? SdkModules.RomDirectory;
        string source = SourcePath(root, name);
        if (!SdkFiles.Exists(source))
        {
            throw SdkFiles.NoSource(source, $"The SDK's {name} is missing from {root}: set sdkRoms or roms.");
        }

        AssemblyResult result = assemble(source);
        return result.Success
            ? result
            : throw new ArgumentException($"{name} does not assemble: {result.Diagnostics[0].Message}");
    }

    /// <summary>
    ///  Assembles the SDK's equates of low memory, which give no code, so any space that holds each source's will do.
    /// </summary>
    /// <param name="path">One of the <c>LowMemory</c> sources.</param>
    /// <returns>The assembly, successful or not.</returns>
    internal static AssemblyResult AssembleLowMemory(string path) =>
        LisaDebugTarget.AssembleChip(path, origin: 0, HeapStart128KRom);

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = _machine.Model.Id,
        ["model"] = _machine.Model.Name,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    /// <remarks>
    ///  <para>
    ///   The Macintosh's screen is all graphics, so it has no rows of text.
    ///  </para>
    /// </remarks>
    public override JsonObject ScreenState() => new()
    {
        ["columns"] = 0,
        ["rows"] = new JsonArray(),
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["media"] = MediaState()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <inheritdoc/>
    public string RecordingName => "The parameter memory file";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Writes the clock chip's parameter RAM to the launch's <c>parameterMemory</c> file, as the battery
    ///   keeps them while the Macintosh is off: to a file beside it first, then over it, so a save that fails leaves
    ///   the file as it was.
    ///  </para>
    /// </remarks>
    public void SaveRecordings() => SaveParameterMemory(onlyChanged: false);

    /// <inheritdoc/>
    public void CheckpointRecordings() => SaveParameterMemory(onlyChanged: true);

    private void SaveParameterMemory(bool onlyChanged)
    {
        if (_parameterMemoryPath is not { } path) { return; }
        byte[] ram = _machine.Bus.RealTimeClock.Ram.ToArray();
        if (onlyChanged && _savedParameterMemory is not null && ram.AsSpan().SequenceEqual(_savedParameterMemory))
        {
            return;
        }

        string temporary = $"{path}.{Environment.ProcessId}.tmp";
        try
        {
            File.WriteAllBytes(temporary, ram);
            File.Move(temporary, path, overwrite: true);
            _savedParameterMemory = ram;
        }
        finally
        {
            if (File.Exists(temporary)) { File.Delete(temporary); }
        }
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        bool hasScsi = _machine.Model.HasScsi;
        string parameterBytes = _machine.Model.HasExtendedClock ? "256" : "20";
        MacModel model = _machine.Model;
        string kilobytes = model.HasSuperDrives ? "1.4 MB" : model.HasDoubleSidedDrives ? "800K" : "400K";
        string controller = model.HasSuperDrives ? "a SWIM" : "an IWM";
        (string set, string first, string second) = RomChips(_machine.Model);
        MacDrives drives = _machine.Bus.Drives;
        bool isSE = _machine.Model.IsSE;
        string year = model switch
        {
            { IsClassic: true } => "1990",
            { HasSuperDrives: true } => "1989",
            { IsSE: true } => "1987",
            _ => HasLargeRom ? "1986" : "1984"
        };

        string places = (drives.HasUpper, drives.HasExternal) switch
        {
            (true, true) => "Two internal and an external",
            (true, false) => "Two internal",
            (false, true) => "Internal and external",
            _ => "Internal"
        };

        List<HardwareRow> rows =
        [
            new(
                "model",
                "Model",
                _machine.Model.Name,
                $"Apple's Macintosh of {year}: a 68000 at 7.8336 MHz."),
            new(
                "rom",
                "ROM",
                isSE
                    ? $"{model.RomSize / 1024} KB, and the Apple Desktop Bus transceiver's 342S0440-B"
                    : $"{ChipName(first)} and {ChipName(second)}",
                BuiltRom is null
                    ? $"MAME's {set} set, from romDirectory, RETROCORE_MAC_ROMS or the cache's "
                        + "mac-roms/extract folder."
                    : $"The SDK's build, from {RomSource(_machine.Model)}."),
            new(
                "memory",
                "Memory",
                $"{_machine.Bus.Ram.Length / 1024} KB",
                "RAM, which the screen and the sound are read from too."
                    + (hasScsi ? " The launch's ramKilobytes option: 1024, 2048, 2560 or 4096." : "")),
            new(
                "chips",
                "Peripherals",
                hasScsi
                    ? $"A 6522 VIA, a Z8530 SCC, {controller}, an NCR 5380 and Apple's clock chip"
                    : "A 6522 VIA, a Z8530 SCC, an IWM and Apple's clock chip",
                isSE
                    ? "The VIA talks to the clock and to the PIC1654 that runs the keyboard's and the mouse's Apple "
                        + "Desktop Bus; the SCC runs the serial ports, "
                        + (model.HasSuperDrives ? "the SWIM" : "the IWM")
                        + " the floppy drives and the 5380 the SCSI port."
                    : "The VIA talks to the keyboard and the clock; the SCC runs the serial ports and takes the "
                        + "mouse's interrupts, and the IWM the floppy drives"
                        + (hasScsi ? ", and the 5380 the SCSI port." : ".")),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : "speaker",
                "The launch's sound option: the sound buffer's 370 samples a frame, at the volume on the "
                    + "VIA's PA0-PA2."),
            new(
                "disk",
                "Floppy drives",
                $"{places}, {kilobytes}",
                "Each takes a DiskCopy 4.2 image of a disk, or its data alone, with the disks option; the "
                    + "externalDrive option plugs in the external one, as a second disk does"
                    + (drives.Upper is not null
                        ? ", and upperDrive puts in the second internal one, as a third does."
                        : "."),
                [.. drives.Present.Select(drive => drive.Id)]),
            new(
                "serial",
                "Serial ports",
                "Modem and printer, on the Z8530's channels A and B",
                "Each port sends to a file named with Record, holding what it sends until there is one, and takes what "
                    + "the host sends at its rate. A printer on the printer port gets it in the file's place.",
                [_machine.Bus.ModemPort.Device.Id, _machine.Bus.PrinterPort.Device.Id]),
            LaunchPrinter.SerialRow(_machine.Bus.Printer, "the printer port"),
            LocalTalkRow(),
            new(
                "parameterMemory",
                "Parameter memory",
                _parameterMemoryPath ?? "none",
                $"The launch's parameterMemory option: the file that keeps the clock chip's {parameterBytes} bytes of "
                    + "parameter RAM, the Control Panel's settings, between sessions, as the battery does; saved as "
                    + "the session ends.")
        ];

        IReadOnlyList<MacHardDisk20Slot> hd20Disks = drives.HardDisks;
        if (hd20Disks.Count != 0)
        {
            int disks = hd20Disks.Count(disk => disk.Disk is not null);
            string startup = _machine.Model.RomSize == MacModel.Mac512K.RomSize
                ? "The machine starts from Apple's Hard Disk 20 Startup floppy disk, which has its driver, and goes on "
                    + "from it."
                : "The ROM starts from one when no floppy disk is in.";

            rows.Insert(rows.FindIndex(row => row.Id == "disk") + 1, new(
                "hd20Disk",
                "Hard Disk 20",
                disks == 0 ? "none" : $"{disks}",
                "The launch's hd20Disks option: images of the volumes' 512-byte blocks alone, on the external drive "
                    + $"port before any floppy drive there. {startup}",
                [.. hd20Disks.Select(disk => disk.Id)]));
        }

        if (hasScsi)
        {
            int disks = _machine.Bus.HardDisks.Count(disk => disk.Disk is not null);
            rows.Insert(rows.FindIndex(row => row.Id == "disk") + 1, new(
                "hardDisk",
                "SCSI hard disks",
                disks == 0 ? "none" : $"{disks}",
                "The launch's hardDisks option: images of the disks' 512-byte blocks alone, by their SCSI IDs from 0. "
                    + "The ROM starts from one when no floppy disk is in.",
                [.. _machine.Bus.HardDisks.Select(disk => disk.Id)]));
        }

        return rows;
    }

    // A ROM chip's part number, as it is printed, from its file's name.
    private static string ChipName(string file) => Path.GetFileNameWithoutExtension(file).ToUpperInvariant();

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
        Render(scanned: true);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Bus.Video.Width, _machine.Bus.Video.Height);

    private void Render(bool scanned)
    {
        _machine.Bus.Video.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
    }

    // mac/key: presses or releases a key by its Apple Desktop Bus code, on every model, or with releaseAll lets go of
    // every key. A key that the model's keyboard doesn't have does nothing.
    private JsonObject PressKey(JsonObject args)
    {
        MacKeyboard keyboard = _machine.Bus.Keyboard;
        if (args.Bool("releaseAll") ?? false)
        {
            foreach (MacKey down in Enum.GetValues<MacKey>()) { keyboard.Release(down); }
            return [];
        }

        int code = args.Int("code") ?? throw new ArgumentException("code is required.");
        bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
        MacKey key = MacKeyboard.FromAdbCode(code) ?? throw new ArgumentException($"No key has the code {code}.");
        if (pressed) { keyboard.Press(key); }
        else { keyboard.Release(key); }
        return [];
    }

    /// <inheritdoc/>
    public IDevice? RunMediaCycles(int cycles, MediaSpeedPolicy speed)
    {
        IDevice? skipped = null;
        for (int count = 0; count < cycles; count++)
        {
            speed.TrySkip(out IDevice? device);
            skipped = device ?? skipped;
            _machine.Step();
        }

        Stepper.Forget();
        return skipped;
    }

    // mac/mouse: moves the mouse by dx steps right and dy steps down, and sets its button when pressed is given.
    private JsonObject Mouse(JsonObject args)
    {
        _machine.Bus.Mouse.Move(args.Int("dx") ?? 0, args.Int("dy") ?? 0);
        if (args.Bool("pressed") is { } pressed) { _machine.Bus.Mouse.ButtonPressed = pressed; }
        return [];
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Bus.Video.Width,
        ["height"] = _machine.Bus.Video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        Render(scanned);
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
