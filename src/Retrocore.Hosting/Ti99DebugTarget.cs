// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Tms9900;
using Retrocore.Hosting.Roms;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs a TI-99/4A: its TMS 9900, the console ROM and scratchpad, a cartridge, the screen, the sound and the
///  keyboard.
/// </summary>
/// <remarks>
///  <para>
///   A step is the processor's: an instruction, the RESET, LOAD or interrupt sequence, one pass of the idle state, or a
///   clock of the hold state (<see cref="ProcessorStepper"/>). The registers are the processor's own, PC, WP, ST and
///   its flag byte STF; the workspace registers R0-R15 are memory, at WP. A program loads into the scratchpad, the
///   console's own RAM, or with the 32K memory expansion into its 24 KB at <c>&gt;A000</c> instead: source debugging
///   maps a program to one memory area. A cartridge's RAM and the expansion's 8 KB at <c>&gt;2000</c> are memory the
///   memory view can change, not places to load a program. A launch runs the RESET sequence, so a program loaded then
///   runs with the console ROM's workspace, <c>&gt;83E0</c> in TI's ROM.
///  </para>
/// </remarks>
internal sealed partial class Ti99DebugTarget : MachineDebugTarget<Ti99DebugTarget.ProcessorStepper>, IRecordingTarget
{
    // The scratchpad as the console's ROM and programs address it: >8300-83FF, which repeats through >8000-83FF.
    private const ushort ScratchpadStart = 0x8300;

    // The memory expansion's 8 KB and 24 KB blocks.
    private const ushort LowExpansionStart = 0x2000;
    private const int LowExpansionSize = 0x2000;
    private const ushort HighExpansionStart = 0xA000;
    private const int HighExpansionSize = 0x6000;

    private static readonly DebugRegisters s_registers = new(Tms9900Isa.Description);

    private readonly Ti99Machine _machine;
    private readonly Ti99Model _model;

    // The launch's cartridgeRam file, and the cartridge's RAM as it was last written to it or loaded from it.
    private string? _cartridgeRamPath;
    private byte[]? _savedCartridgeRam;
    private readonly byte[] _pixels;
    private readonly Ti99ScreenText _text;
    private string _screen = DebugScreens.Color;

    // The picture on a television, made when it is first shown on one.
    private CompositeTelevision? _television;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">The console, whose ROMs the machine has.</param>
    internal Ti99DebugTarget(Ti99Machine machine, Ti99Model model = Ti99Model.Ti994A)
        : base(machine)
    {
        _machine = machine;
        _model = model;
        Stepper = new(machine);
        _pixels = new byte[machine.Video.Width * machine.Video.Height * 4];
        _text = new(machine.Console.Bus.Groms[0].Contents, model);
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? true),
            ["retro/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = SoundMode };
            },
            ["retro/joystick"] = Joystick
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Ti99Machine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => $"{ConsoleName} TMS 9900";

    /// <inheritdoc/>
    public override string Cpu => Tms9900Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Tms9900Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Nothing: a step is a whole instruction or sequence, whose memory cycles <see cref="StepCycles"/> gives.
    ///  </para>
    /// </remarks>
    public override ProcessorCycle LastCycle => default;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   They are the processor's own: the workspace registers', which are in memory, and the read of its destination
    ///   that <c>MOV</c> makes before it writes, are among them. A byte instruction's are its bytes'.
    ///  </para>
    /// </remarks>
    public override ReadOnlySpan<ProcessorCycle> StepCycles => CollectionsMarshal.AsSpan(Stepper.Cycles);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The TMS 9900 has no stack; the frame's stack pointer is the workspace pointer, which <c>BLWP</c> and the
    ///   interrupts switch as other processors push a stack.
    ///  </para>
    /// </remarks>
    public override DebugFrame Frame => Tms9900CallStack.Of(_machine.Console.Processor.Registers);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Setting it moves the processor to the address as running there: it leaves the idle state, and a LOAD not yet
    ///   taken is dropped (<see cref="Tms9900Processor{TBus}.Registers"/>). It can't be set while a RESET's sequence
    ///   is yet to run, which would load WP and PC over it.
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">A RESET's sequence is yet to run.</exception>
    public override uint ProgramCounter
    {
        get => _machine.Console.Processor.Registers.ProgramCounter;
        set
        {
            if (_machine.Console.Processor.IsResetPending)
            {
                throw new InvalidOperationException("PC can be set once the RESET sequence has run: step once first.");
            }

            Tms9900Registers registers = _machine.Console.Processor.Registers;
            registers.ProgramCounter = (ushort)value;
            _machine.Console.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A reset forgets the calls at once, rather than when the RESET sequence runs at the next step.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        base.Reset();
        Stepper.Calls.Reset();
        Gpl?.Forget();
    }

    /// <inheritdoc/>
    public override bool IsHeld => _machine.Console.Processor.IsHeld;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => Stepper.IsTakingInterrupt;

    /// <inheritdoc/>
    public override bool Accelerated => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>&gt;A000</c> with the memory expansion, else the scratchpad's <c>&gt;8300</c>.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => _machine.HasMemoryExpansion ? HighExpansionStart : ScratchpadStart;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The memory expansion's 24 KB block with the expansion, else the scratchpad.
    ///  </para>
    /// </remarks>
    public override Enum ProgramArea =>
        _machine.HasMemoryExpansion ? Ti99MemoryArea.HighExpansion : Ti99MemoryArea.Scratchpad;

    /// <inheritdoc/>
    public override string ContractModel => "TI-99/4A";

    private bool IsPal => _machine.Console.Bus.Video.Model == Tms9918Model.Tms9929A;

    private string DumpSets => _model switch
    {
        Ti99Model.Ti994QI => "ti99_4a and ti99_4qi dumps",
        Ti99Model.Ti994 => "ti99_4 dumps",
        _ => "ti99_4a dumps"
    };

    private string ModelName => ConsoleName + (IsPal ? " (PAL)" : "");

    private string ConsoleName => _model switch
    {
        Ti99Model.Ti994QI => "TI-99/4QI",
        Ti99Model.Ti994 => "TI-99/4",
        _ => ContractModel
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None: the workspace registers are memory, which a frame does not hold.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> UsedRegisters { get; } = [];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope =>
        ("Scratchpad", ScratchpadStart, Ti99Bus.RamSize);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With a cartridge's ROM, its bytes from <c>&gt;6000</c> too: on a board with banks, the longest one's, and
    ///   on an MBX cartridge's the part below its RAM and the banks from <c>&gt;7000</c>. With a cartridge's RAM, the
    ///   bytes of it the space holds at once. With the memory expansion, its blocks at <c>&gt;2000</c> and
    ///   <c>&gt;A000</c>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugRegion> Regions
    {
        get
        {
            List<DebugRegion> regions = [new("Console ROM", 0x0000, Ti99Bus.RomSize, "rom")];
            if (CartridgeRomLength(_machine.Cartridge) is > 0 and int length)
            {
                if (_machine.Cartridge is { Board: Ti99CartridgeBoard.Mbx } mbx)
                {
                    regions.Add(new("Cartridge ROM", 0x6000, Math.Min(length, mbx.RamStart - 0x6000), "rom"));
                    regions.Add(new("Cartridge ROM (banked)", Ti99Cartridge.MbxBankStart, length, "rom"));
                }
                else
                {
                    regions.Add(new("Cartridge ROM", 0x6000, length, "rom"));
                }
            }

            if (_machine.Cartridge is { Ram.IsEmpty: false } cartridge)
            {
                regions.Add(new("Cartridge RAM", cartridge.RamStart, cartridge.RamWindow, "ram"));
            }

            regions.Add(new("Scratchpad", ScratchpadStart, Ti99Bus.RamSize, "ram"));
            if (_machine.HasMemoryExpansion)
            {
                regions.Add(new("Memory expansion (low)", LowExpansionStart, LowExpansionSize, "ram"));
                regions.Add(new("Memory expansion (high)", HighExpansionStart, HighExpansionSize, "ram"));
            }

            return regions;
        }
    }

    /// <inheritdoc/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Workspace pointers and the program counter point at memory; the status register does not.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is "PC" or "WP" ? (int)(value & 0xFFFF) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Calls are <c>BL</c>, which leaves the return address in R11, and <c>BLWP</c> and <c>XOP</c>, which switch
    ///   workspaces. None leaves a frame on a stack, so the call cycle counts and contract checks, which watch one, see
    ///   none; the call stack follows them (<see cref="Tms9900CallStack"/>).
    ///  </para>
    /// </remarks>
    public override (uint Target, int Length)? CallAt(uint address) => null;

    /// <inheritdoc/>
    public override string? Trap(uint address) => null;

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">
    ///  The bytes don't fit in the scratchpad, <c>&gt;8300</c>-<c>&gt;83FF</c>, or, with the memory expansion, which
    ///  takes programs in the scratchpad's place, in its 24 KB, <c>&gt;A000</c>-<c>&gt;FFFF</c>.
    /// </exception>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (bytes.IsEmpty) { return; }
        int end = address + bytes.Length;
        (int start, int size, string where) = _machine.HasMemoryExpansion
            ? (HighExpansionStart, HighExpansionSize, "the memory expansion's >A000->FFFF")
            : (ScratchpadStart, Ti99Bus.RamSize, "the scratchpad, >8300->83FF");

        if (address < start || end > start + size)
        {
            throw new ArgumentException(
                $"A program goes in {where}; its {bytes.Length} bytes at >{address:X4} don't fit.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            Poke((uint)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The sources of the console's ROM and GROMs, of the disk controller's, the RS232 card's and the P-Code card's
    ///   ROMs and of the Extended BASIC cartridge's ROM and GROMs, for each that is the one its source assembles to.
    ///   The speech ROMs' source has no code to show, and the P-Code card's GROMs have p-code.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        AddFolderModules(debug, PartsOf);
        AssemblyResult? console = Ti99SdkModules.AddConsole(debug, directory, _machine.Console.Bus.Rom, _model)
            ?? FolderSource(s_consoleRomNames);

        if (_machine.DiskController is { } disk)
        {
            Ti99SdkModules.AddDisk(debug, directory, disk);
        }

        if (_machine.ExpansionBox?.Cards.OfType<Ti99Rs232Card>().FirstOrDefault() is { } card)
        {
            Ti99SdkModules.AddRs232(debug, directory, card.DsrRom.Span);
        }

        if (_machine.ExpansionBox?.Cards.OfType<Ti99PcodeCard>().FirstOrDefault() is { } pcodeCard)
        {
            Ti99SdkModules.AddPcodeCard(debug, directory, pcodeCard);
        }

        // The P-Code card's source has the interpreter's part that runs in the memory expansion, which the card copies there
        // from a GROM, so no chip of its own has it.
        foreach (RomChip chip in RomSelections.Where(roms => roms.Hardware.Id == PcodeHardware).SelectMany(roms => roms.Chips))
        {
            if (!chip.Socket.Id.StartsWith("rom", StringComparison.Ordinal)) { continue; }
            foreach (AssemblyResult built in chip.Found?.Sources ?? [])
            {
                debug.Add(new SourceMapModule(
                    built,
                    Ti99MemoryArea.LowExpansion,
                    range: (Ti99SdkModules.LowExpansionStart, Ti99PeripheralCard.DsrStart - 1)));
            }
        }

        AssemblyResult? extended = _machine.Cartridge is { } cartridge
            ? Ti99SdkModules.AddExtendedBasicRom(debug, directory, cartridge)
            : null;

        if (console is not null) { AddGroms(debug, directory, console, extended); }
    }

    // Where a card's ROMs come from, for its row.
    private string CardRoms(string sets) => Library is null
        ? $"Its ROM is MAME's {sets} set, in romDirectory or its folder there, or else the SDK's build."
        : "Its ROM is the ROM library's; the launch's roms option chooses it.";

    private static IEnumerable<RomChipPart> PartsOf(string hardware, string socket) => (hardware, socket) switch
    {
        (PcodeHardware, "rom0") => [new(Ti99MemoryArea.PcodeDsr, Ti99PeripheralCard.DsrStart, Ti99PcodeCard.RomSize)],
        (PcodeHardware, "rom1") =>
            BanksOf(Ti99MemoryArea.PcodeDsr, Ti99PcodeCard.PagedRomSize, Ti99PcodeCard.RomSize, Ti99PeripheralCard.DsrStart + Ti99PcodeCard.RomSize),
        (PcodeHardware or SpeechHardware, _) => [],
        (Rs232Hardware, _) => [new(Ti99MemoryArea.Rs232Dsr, Ti99PeripheralCard.DsrStart, Ti99Rs232Card.DsrRomSize)],
        (DiskHardware, "low") => [new(Ti99MemoryArea.DiskDsr, Ti99PeripheralCard.DsrStart, Ti99PeripheralCard.DsrSpace / 2)],
        (DiskHardware, _) =>
        [
            new(
                Ti99MemoryArea.DiskDsr,
                Ti99PeripheralCard.DsrStart + (Ti99PeripheralCard.DsrSpace / 2),
                Ti99PeripheralCard.DsrSpace / 2)
        ],
        (CorCompHardware, _) => [new(Ti99MemoryArea.DiskDsr, Ti99PeripheralCard.DsrStart, Ti99PeripheralCard.DsrSpace)],
        (MyarcHardware, _) =>
            BanksOf(Ti99MemoryArea.DiskDsr, Ti99MyarcController.RomSize, Ti99SdkModules.MyarcBank, Ti99PeripheralCard.DsrStart),
        (HfdcHardware, _) =>
            BanksOf(Ti99MemoryArea.DiskDsr, Ti99HfdcController.RomSize, Ti99SdkModules.HfdcBank, Ti99PeripheralCard.DsrStart),
        (_, "rom-even" or "rom-odd") => [new(Ti99MemoryArea.Rom, 0, Ti99Bus.RomSize)],
        (_, "grom0") => [new(Ti99GromArea.Grom, 0, Tmc0430.Size)],
        (_, "grom1") => [new(Ti99GromArea.Grom, Tmc0430.Space, Tmc0430.Size)],
        (_, "grom2") => [new(Ti99GromArea.Grom, 2 * Tmc0430.Space, Tmc0430.Size)],
        _ => []
    };

    // The banks of a card's ROM are all at the same addresses.
    private static IEnumerable<RomChipPart> BanksOf(Enum area, int size, int bank, int start) =>
        Enumerable.Range(0, size / bank).Select(index => new RomChipPart(area, start, bank, index * bank));

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents() => [];

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (Ti99CassetteDrive drive, "insert"):
                (LevelTape tape, string full) = TapeMedia.ReadLevels(path);
                drive.Eject();
                drive.Play(tape, full);
                break;
            case (Ti99CassetteDrive drive, "record"):
                (LevelTape blank, string written) = TapeMedia.RecordLevels(drive, args);
                drive.Eject();
                drive.Record(blank, written);
                break;
            case (Ti99CassetteDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "insert"):
                // The image is read before the disk in the drive comes out, so one that cannot be read leaves it.
                FloppyMedia.Insert(drive, path ?? throw new ArgumentException("path is required."), FloppyFamily.Ti99);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                bool locked = args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
                drive.SetWriteProtected(locked);
                break;
            case (Ti99HardDrive drive, _) when HardDiskMedia.Act(drive, action, args):
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Ti99,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc/>
    public override JsonObject ScreenState() => new()
    {
        ["video"] = VideoObject(),
        ["screen"] = _screen,
        ["screens"] = Screens.ToJsonArray()
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => SoundMode;

    /// <summary>
    ///  Gets the file the cartridge's RAM is kept in between sessions, or null when the launch named none.
    /// </summary>
    internal string? CartridgeRamPath => _cartridgeRamPath;

    /// <inheritdoc/>
    public string RecordingName => "The cartridge RAM file";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Writes the cartridge's RAM to the launch's <c>cartridgeRam</c> file, as its battery keeps it: to a file beside
    ///   it first, then over it, so a save that fails leaves the file as it was.
    ///  </para>
    /// </remarks>
    public void SaveRecordings() => SaveCartridgeRam(onlyChanged: false);

    /// <inheritdoc/>
    public void CheckpointRecordings() => SaveCartridgeRam(onlyChanged: true);

    private void SaveCartridgeRam(bool onlyChanged)
    {
        if (_cartridgeRamPath is not { } path || _machine.Cartridge is not { Ram.IsEmpty: false } cartridge)
        {
            return;
        }

        byte[] ram = cartridge.Ram.ToArray();
        if (onlyChanged && _savedCartridgeRam is not null && ram.AsSpan().SequenceEqual(_savedCartridgeRam))
        {
            return;
        }

        string temporary = $"{path}.{Environment.ProcessId}.tmp";
        try
        {
            File.WriteAllBytes(temporary, ram);
            File.Move(temporary, path, overwrite: true);
            _savedCartridgeRam = ram;
        }
        finally
        {
            if (File.Exists(temporary)) { File.Delete(temporary); }
        }
    }

    /// <inheritdoc/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new(
            "model",
            "Model",
            ModelName,
            _model switch
            {
                Ti99Model.Ti994QI =>
                    "Texas Instruments' later TI-99/4A (1983), whose menu lists no programs in a cartridge's ROM alone.",
                Ti99Model.Ti994 =>
                    "Texas Instruments' TI-99/4 (1979): a TMS 9900 at 3 MHz, 40 keys and no bitmap mode.",
                _ => "Texas Instruments' TI-99/4A (1981): a TMS 9900 at 3 MHz."
            }),
        RomRow(
            "Console ROM (8K), GROMs 0-2 (18K)",
            $"MAME's {DumpSets} from romDirectory, RETROCORE_TI99_ROMS or the cache's ti99-roms/extract folder, "
                + "else the SDK's build of them."),
        new(
            "cartridge",
            "Cartridge",
            CartridgeText(_machine.Cartridge),
            "The launch's cartridge (a .rpk, or its ROM's image, 8K a bank) and cartridgeGroms (from G>6000)."),
        new(
            "cassette",
            "Cassette",
            CassetteText(_machine.Console.Cassette),
            "The recorders CS1 and CS2, with .wav tapes from the launch's cassette1 and cassette2 options or put in "
                + "from Retro Devices: PLAY goes down when the console reads the tape input with the motor running.",
            [_machine.Cs1Drive.Id, _machine.Cs2Drive.Id]),
        new(
            "memory",
            "Memory",
            MemoryText(),
            "The scratchpad repeats through >8000->83FF; a cartridge's RAM is in >6000->7FFF; the memory "
                + "expansion, from the launch's memoryExpansion or pcodeCard option, at >2000->3FFF and >A000->FFFF."),
        new("video", "Video", _machine.Console.Bus.Video.Model.ToString().ToUpperInvariant(), "Its interrupt reaches the processor through the TMS 9901."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "SN76489",
            "Three tones and a noise channel; the launch's sound option: speaker or off."),
        new("keyboard", "Keyboard", "Typed keys", "Typed characters press their keys, with SHIFT as needed, or on all but the 99/4 FCTN or CTRL."),
        new(
            "cartridgeRam",
            "Cartridge RAM file",
            _cartridgeRamPath ?? "none",
            "The launch's cartridgeRam option: the file that keeps the cartridge's RAM between sessions, as its "
                + "battery does; saved as the session ends and at checkpoints."),
        new(
            "disks",
            "Disks",
            DisksText(),
            "The disk controller card in the expansion box, from the launch's diskController option or its disks "
                + "(DSK1-DSK3, .dsk sector dumps, DMK, HFE, or flux captures); or, for four drives in double density, CorComp's "
                + "or Myarc's; or Myarc's Hard and Floppy Disk Controller, for hard disks WDS1-WDS3 too, from the launch's "
                + "hardDisks (.img or .chd). "
                + CardRoms("ti99_fdc, ti99_ccdcc, ti99_ccfdc, ti99_ddcc1 or ti99_hfdc"),
            [
                .. _machine.DiskController?.Drives.Select(drive => drive.Id) ?? [],
                .. _machine.DiskController?.HardDrives.Select(drive => drive.Id) ?? []
            ]),
        new(
            "rs232",
            "RS232",
            Rs232Text(),
            "The RS232 card in the expansion box, from the launch's rs232Card option: two TMS 9902 "
                + "serial ports whose characters go to the file Record names, or the first's to the launch's printer, "
                + "and a parallel port. "
                + CardRoms("ti99_rs232"),
            [.. _machine.Rs232Cards.SelectMany(card => card.Ports).Select(port => port.Device.Id)]),
        LaunchPrinter.SerialRow(
            _machine.Rs232Cards is [{ } card, ..] ? card.Ports[0].Printer : null,
            "the RS232 card's first serial port, RS232"),
        new(
            "speech",
            "Speech",
            _machine.Speech is null ? "none" : "Speech Synthesizer",
            "The Speech Synthesizer on the console's I/O port, from the launch's speech option: a TMS 5220 "
                + "and two TMS 6100s, with the expansion box, if any, behind it. "
                + CardRoms("ti99_speech"),
            []),
        new(
            "pcode",
            "P-Code",
            _machine.ExpansionBox?.Cards.OfType<Ti99PcodeCard>().Any() == true ? "P-Code card" : "none",
            "The P-Code card in the expansion box, from the launch's pcodeCard option, which brings the 32K card "
                + "unless memoryExpansion names another: the UCSD p-System's ROMs and GROMs, which start it at power-up. "
                + CardRoms("ti99_pcode"),
            []),
        new(
            "joysticks",
            "Joysticks",
            JoysticksText(),
            "The first game controller is joystick 1 and the second joystick 2, unless the launch's controllers "
                + "option is false. The display's keys can move them too.")
    ];

    // The RS232 row: none without the card, else its serial ports by name.
    private string Rs232Text() => _machine.Rs232Cards.Count == 0
        ? "none"
        : string.Join(", ", _machine.Rs232Cards.SelectMany(card => card.Ports).Select(port => port.Device.Info.Name));

    // The disks row: none without the card, else each drive's disk.
    private string DisksText()
    {
        if (_machine.DiskController is not { } controller) { return "none"; }
        IEnumerable<IDevice> drives = [.. controller.Drives, .. controller.HardDrives];
        return string.Join(
            ", ",
            drives.Select(drive => $"{drive.Info.Name}: {Path.GetFileName(drive.Media?.Label) ?? "empty"}"));
    }

    /// <inheritdoc/>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory")) { return null; }

        Tms9918 video = _machine.Console.Bus.Video;
        if (_text.Rows(video) is not { } rows) { return null; }

        bool enabled = (video.Registers[1] & 0x40) != 0;
        return new(
            DebugMachines.Ti99,
            ModelName,
            enabled ? "text" : "blank",
            rows[0].Length,
            rows.Length,
            0,
            enabled || surface == "textMemory" ? rows : [],
            "consolePatterns");
    }

    /// <inheritdoc/>
    public override IReadOnlyList<string> Screens =>
        IsPal ? DebugScreens.WithColor : DebugScreens.WithTelevision;

    /// <inheritdoc/>
    public override string Screen
    {
        get => _screen;
        set => _screen = DebugScreens.Require(value, Screens);
    }

    /// <inheritdoc/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Video.Render(_pixels, scanned: true);
        ShowOnScreen();
        return _pixels;
    }

    /// <inheritdoc/>
    public override (int Width, int Height) VideoSize => (_machine.Video.Width, _machine.Video.Height);

    private void ShowOnScreen() => DebugScreens.Show(
        _pixels,
        VideoSize.Width,
        _screen,
        ref _television,
        Tms9918.ColecoClockHertz / Tms9918.ClocksPerDot,
        Tms9918.DotsPerLine);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The console has no reset button, so a reset switches it off and on.
    ///  </para>
    /// </remarks>
    protected override ResetKind ResetKind => ResetKind.PowerOn;

    // The bytes of the cartridge ROM's longest bank, or of all of it on a board without banks; 0 for none.
    private static int CartridgeRomLength(Ti99Cartridge? cartridge) =>
        cartridge?.RomBanks.Select(bank => bank.Length).DefaultIfEmpty().Max() ?? 0;

    // The memory row: the scratchpad, a cartridge's RAM, the memory expansion and the video RAM.
    private string MemoryText()
    {
        List<string> parts = ["256 bytes of RAM"];
        if (_machine.Cartridge is { Ram.IsEmpty: false } cartridge)
        {
            parts.Add($"{cartridge.Ram.Length / 1024}K of cartridge RAM");
        }

        if (!_machine.Console.Bus.ExpansionRam.IsEmpty)
        {
            parts.Add("the 32K memory expansion on the 16-bit bus");
        }
        else if (_machine.ExpansionBox?.MemoryExpansion is { } card)
        {
            parts.Add(card.Description);
        }

        parts.Add("16 KB of video RAM");
        return string.Join(", ", parts);
    }

    // What the cartridge holds: its ROM's size (each bank's and the one selected, when paged), its RAM's and its
    // GROMs' numbers.
    private static string CartridgeText(Ti99Cartridge? cartridge)
    {
        if (cartridge is null) { return "none"; }
        List<string> parts = [];
        // A program can select a bank past an image that isn't a power of two of them.
        string past = cartridge.Bank < cartridge.BankCount ? "" : ", empty";
        string selected = $"bank {cartridge.Bank + 1} of {cartridge.BankCount}{past}";
        if (cartridge.Board is Ti99CartridgeBoard.Paged)
        {
            string banks = $"{Kilobytes(cartridge.Rom.Length)}K + {Kilobytes(cartridge.Rom2.Length)}K";
            parts.Add($"paged ROM ({banks}, bank {cartridge.Bank + 1})");
        }
        else if (cartridge.RomBanks.Sum(bank => bank.Length) is > 0 and int length)
        {
            string size = $"{Kilobytes(length)}K";
            parts.Add(cartridge.RomBanks.Count > 1 ? $"ROM ({size}, {selected})" : $"ROM ({size})");
        }

        if (!cartridge.Ram.IsEmpty)
        {
            string size = $"{Kilobytes(cartridge.Ram.Length)}K";
            parts.Add(cartridge.Board is Ti99CartridgeBoard.SuperSpace ? $"RAM ({size}, {selected})" : $"RAM ({size})");
        }

        if (cartridge.Groms.Count == 1) { parts.Add($"GROM {cartridge.Groms[0].Number}"); }
        else if (cartridge.Groms.Count > 1)
        {
            parts.Add($"GROMs {cartridge.Groms[0].Number}-{cartridge.Groms[^1].Number}");
        }

        return parts.Count == 0 ? "empty" : string.Join(", ", parts);

        static int Kilobytes(int bytes) => (bytes + 1023) / 1024;
    }

    // What each recorder holds and does: CS1 and CS2's tapes, whether they play or record, and whose motor runs.
    private static string CassetteText(Ti99Cassette cassette)
    {
        List<string> parts = [];
        Deck("CS1", cassette.Cs1, cassette.Cs1Motor);
        Deck("CS2", cassette.Cs2, cassette.Cs2Motor);
        return parts.Count == 0 ? "none" : string.Join(", ", parts);

        void Deck(string name, Ti99TapeDeck deck, bool motor)
        {
            string? mode = deck.Mode switch
            {
                TapeMode.Playing when !deck.PlayDown => "waiting for PLAY",
                TapeMode.Playing when deck.AtEnd => "at the end",
                TapeMode.Playing => "playing",
                TapeMode.Recording => "recording",
                _ => null
            };

            if (mode is null) { return; }
            parts.Add(motor ? $"{name} {mode}" : $"{name} {mode}, motor off");
        }
    }

    private JsonObject VideoObject() => new()
    {
        ["width"] = _machine.Video.Width,
        ["height"] = _machine.Video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Video.Render(_pixels, scanned);
        ShowOnScreen();
        JsonObject frame = VideoObject();
        frame["pixels"] = Convert.ToBase64String(_pixels);
        return frame;
    }
}
