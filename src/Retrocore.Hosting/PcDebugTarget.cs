// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Cpu.I8086;
using Retrocore.Hosting.Roms;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an IBM PC or PC XT: its 8088, memory and ports, screen, diskettes, hard disks, cassette and speaker.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 8088's 20-bit ones, a segment times 16 plus an offset. The program counter is <c>CS:IP</c>'s, and
///   the stack pointer is <c>SP</c> alone, an offset in the stack segment.
///  </para>
/// </remarks>
internal sealed partial class PcDebugTarget : PcFamilyDebugTarget<I8086Stepper<PcDebugTarget.Core>>, ISegmentedProgramLoader
{
    private const int BasicAddress = 0xF_6000;
    private const int BiosAddress = 0xF_E000;
    private const int BiosDateAddress = 0xF_FFF5;
    private const int XtRomAddress = 0xF_0000;
    private const int FixedDiskRomAddress = 0xC_8000;

    private static readonly DebugRegisters s_registers = new(I8086Isa.Description);

    private readonly PcMachine _machine;
    private readonly bool _hasBasic;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal PcDebugTarget(PcMachine machine)
        : base(
            machine,
            machine.Video,
            machine.Printer,
            machine.Game,
            machine.Serial,
            machine.CassetteDrive,
            machine.Bus.Diskettes.Slots,
            machine.Bus.FixedDisks?.Drives ?? [])
    {
        _machine = machine;
        Stepper = new(new Core(machine), this);
        _hasBasic = machine.Bus.AreaAt(BasicAddress) == PcMemoryArea.Rom;
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal PcMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => $"{Name} 8088";

    /// <inheritdoc/>
    public override string Cpu => I8086Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I8086Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => I8086Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new address keeps the code segment when its 64K holds the address, and otherwise gets the segment of the 64K
    ///   it is in.
    ///  </para>
    /// </remarks>
    public override uint ProgramCounter
    {
        get
        {
            I8086Registers registers = _machine.Processor.Registers;
            return I8086Frames.Address(registers.CS, registers.IP);
        }
        set
        {
            I8086Registers registers = _machine.Processor.Registers;
            _machine.Processor.Registers = I8086Frames.MovedTo(registers, value);
        }
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while a disk controller is busy, or the cassette plays or records, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        (FastDisk && (_machine.Bus.Diskettes.Drives.IsBusy || _machine.Bus.FixedDisks is { IsBusy: true }))
            || (FastCassette && _machine.CassetteDrive is { } deck && deck.Activity != DeviceActivity.Idle);

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while the cassette plays or records.
    /// </summary>
    internal bool FastCassette { get; set; } = true;

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("Interrupt vectors", 0x0_0000, 0x400, "ram"),
        new("BIOS data", 0x0_0400, 0x100, "ram"),
        .. VideoRegions,
        .. _machine.Bus.FixedDisks is not { } disks
            ? (ReadOnlySpan<DebugRegion>)[]
            : [new("Fixed disk adapter ROM", FixedDiskRomAddress, disks.Rom[2] * 512, "rom")],
        .. IsXt ? (ReadOnlySpan<DebugRegion>)[new("System ROM", XtRomAddress, BasicAddress - XtRomAddress, "rom")] : [],
        .. _hasBasic
            ? (ReadOnlySpan<DebugRegion>)[new("Cassette BASIC", BasicAddress, PcRoms.BasicSize, "rom")]
            : [],
        new("BIOS", BiosAddress, PcRoms.BiosSize, "rom")
    ];

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        I8086Frames.PointsTo(_machine.Processor.Registers, register.Name, (ushort)value);

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        I8086CallStack.CallAt(this, I8086Frames.MovedTo(_machine.Processor.Registers, address).CS, address);

    /// <summary>
    ///  Gets drive A, which the BIOS boots, or <see langword="null"/> in a machine without drives.
    /// </summary>
    internal FloppyDrive? BootDrive => _machine.Bus.Diskettes.Slots is [var first, ..] ? first : null;

    /// <inheritdoc/>
    public ushort CodeSegment => _machine.Processor.Registers.CS;

    /// <inheritdoc/>
    public void Settle()
    {
        I8086ProgramStart.Settle(new Core(_machine), _machine.Bus.Interrupts);
        Stepper.Forget();
    }

    /// <inheritdoc/>
    public void Enter(ushort segment, ushort entry)
    {
        _machine.Processor.Registers = I8086ProgramStart.Registers(_machine.Bus.Ram.Length / 1024, segment, entry);
        Stepper.Forget();
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The BIOS's source and Cassette BASIC's, whichever of their versions the machine runs, and those of an Enhanced
    ///   Graphics Adapter's and a fixed disk adapter's BIOS.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        foreach (RomSelection roms in RomSelections)
        {
            PcRomLibrary.AddFolderModules(debug, roms, IsBoard(roms) ? PcMemoryArea.Rom : PcMemoryArea.AdapterRom);
        }

        if (Is1986Bios)
        {
            PcSdkModules.AddXt1986(debug, directory, PeekRom(XtRomAddress, PcRoms.XtBiosSize));
        }
        else
        {
            PcSdkModules.Add(
                debug,
                directory,
                PeekRom(BiosAddress, PcRoms.BiosSize),
                _hasBasic ? PeekRom(BasicAddress, PcRoms.BasicSize) : []);
        }

        if (_machine.Bus.FixedDisks is { } disks) { PcSdkModules.AddFixedDisk(debug, directory, disks.Rom); }

        base.AddSdkModules(debug, directory);
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        IsXt
            ? new(
                "model",
                "IBM PC XT",
                "8088 at 4.77 MHz",
                "IBM's Personal Computer XT, the 5160 (1983). The launch's biosYear option, 1986, makes it the last model, with "
                    + "101 keys.")
            : new("model", "IBM PC", "8088 at 4.77 MHz", "IBM's Personal Computer, the 5150 (1981)."),
        new(
            "rom",
            "ROM",
            $"BIOS{(char.IsAsciiDigit(BiosDate[0]) ? $" {BiosDate}" : "")}" + (_hasBasic ? " and Cassette BASIC" : ""),
            RomSelections.FirstOrDefault(IsBoard) is { } board
                ? $"{board.Set.Name} from the ROM library: {string.Join(", ", board.Chips.Select(chip => chip.Name ?? "nothing"))}. "
                    + "The launch's roms option chooses the set and each chip."
                : "MAME's dumps from romDirectory, RETROCORE_IBMPC_ROMS or the cache's ibmpc-roms/extract folder, or the SDK's "
                    + "build of the same."),
        new(
            "memory",
            "Memory",
            $"{_machine.Bus.Ram.Length / 1024} KB of RAM",
            $"On the system board and cards. The launch's ramKilobytes option: {(IsXt ? "128, 192, or 256" : "16, 32, 48, or 64")} to "
                + "640 in steps of 32."),
        .. DeviceRows
    ];

    /// <inheritdoc/>
    protected override string Name => IsXt ? "IBM PC XT" : "IBM PC";

    // The date that the BIOS has after its first instruction, such as 11/08/82.
    private string BiosDate => Encoding.ASCII.GetString(PeekRom(BiosDateAddress, 8));

    private bool Is1986Bios => BiosDate.EndsWith("86", StringComparison.Ordinal);

    private bool IsXt => _machine.Model == PcModel.Ibm5160;

    /// <inheritdoc/>
    protected override IReadOnlyList<HardwareRow> HardDiskRows =>
    [
        .. (_machine.Bus.FixedDisks?.Drives ?? []).Select(static (disk, number) => new HardwareRow(
            $"hardDisk{number}",
            disk.Info.Name,
            Path.GetFileName(disk.Media?.Label) ?? "none",
            disk.IsConnected
                ? $"{disk.Cylinders} cylinders, {disk.Heads} heads, 17 sectors a track, on IBM's Fixed Disk Adapter, whose "
                    + "BIOS looks for drives when the machine starts."
                : "No drive is there without an image. The launch's hardDisks option, or an image inserted, connects one, "
                    + "which the adapter's BIOS finds at the next start.",
            [disk.Id]))
    ];

    /// <inheritdoc/>
    protected override AdLibCard? SoundCard => _machine.AdLib;

    /// <inheritdoc/>
    protected override Mpu401Card? MidiCard => _machine.Midi;

    /// <inheritdoc/>
    protected override int RamSize => _machine.Bus.Ram.Length;

    /// <inheritdoc/>
    protected override void SetKey(PcKey key, bool isDown) => _machine.Bus.Keyboard.SetKey(key, isDown);

    /// <inheritdoc/>
    protected override bool IsKey(PcKey key) => _machine.Bus.Keyboard.Has(key);

    /// <inheritdoc/>
    protected override void ReleaseAll() => _machine.Bus.Keyboard.ReleaseAll();
}
