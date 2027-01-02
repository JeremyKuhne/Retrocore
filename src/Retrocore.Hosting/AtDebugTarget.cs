// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  Debugs an IBM PC AT, or a clone of one: its 80286, memory and ports, screen, disks and speaker.
/// </summary>
/// <remarks>
///  <para>
///   Addresses are the 80286's 24-bit ones, a segment's base plus an offset. The program counter is <c>CS:IP</c>'s,
///   with the base that the processor has for CS in protected mode too, and the stack pointer is <c>SP</c> alone, an
///   offset in the stack segment. Memory is read as if address line 20 were let through.
///  </para>
/// </remarks>
internal sealed partial class AtDebugTarget : PcFamilyDebugTarget<AtStepper>, ISegmentedProgramLoader
{
    private const int SystemRomAddress = 0xF_0000;

    private static readonly DebugRegisters s_registers = new(I80286Isa.Description);

    private readonly AtMachine _machine;
    private readonly string _bios;
    private readonly bool _isQuick;

    /// <summary>
    ///  Creates the target.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="bios">The date of its BIOS, or the name of its file.</param>
    /// <param name="isQuick">Whether the BIOS is Retrocore's own, which starts a disk without tests.</param>
    internal AtDebugTarget(AtMachine machine, string bios, bool isQuick = false)
        : base(
            machine,
            machine.Video,
            machine.Printer,
            machine.Game,
            machine.Serial,
            cassette: null,
            machine.Bus.Diskettes.Slots,
            machine.Bus.FixedDisks.Drives)
    {
        _machine = machine;
        _bios = bios;
        _isQuick = isQuick;
        Stepper = new(machine, this);
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal AtMachine Machine => _machine;

    /// <inheritdoc/>
    public override string ThreadName => $"{Name} 80286";

    /// <inheritdoc/>
    public override string Cpu => I80286Isa.Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => I80286Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => Context.ToFrame();

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new address keeps the code segment when it holds the address. Otherwise in real mode it gets the segment of
    ///   the 64K it is in, and in protected mode it is refused, as only the program can load a descriptor.
    ///  </para>
    /// </remarks>
    public override uint ProgramCounter
    {
        get => I80286Context.Address(
            _machine.Processor.GetSegment(I80286Segment.Code).Base,
            _machine.Processor.Registers.IP);
        set
        {
            value &= I80286Context.AddressMask;
            I80286Registers moved = Context.MovedTo(value);
            if (I80286Context.Address(_machine.Processor.GetSegment(I80286Segment.Code).Base, moved.IP) != value)
            {
                // The processor keeps the base of a selector that stays, and after RESET CS's isn't the selector's.
                _machine.Processor.Registers = moved with { CS = (ushort)~moved.CS };
            }

            _machine.Processor.Registers = moved;
            Stepper.Move();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An instruction can end before its last write is on the bus. RAM reads as it will be then, when the processor has
    ///   the data.
    ///  </para>
    /// </remarks>
    public override byte Peek(uint address) =>
        _machine.Processor.TryGetPendingWrite(address, out byte value) && _machine.Bus.AreaAt(address) == PcMemoryArea.Ram
            ? value
            : base.Peek(address);

    /// <inheritdoc/>
    public override void Poke(uint address, byte value)
    {
        base.Poke(address, value);
        _machine.Processor.ReplacePendingWrite(address, value);
    }

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine runs as fast as it can while a disk controller is busy, unless the launch asks not to.
    ///  </para>
    /// </remarks>
    public override bool Accelerated =>
        FastDisk && (_machine.Bus.Diskettes.Drives.IsBusy || _machine.Bus.FixedDisks.IsBusy);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A clone then has the port by which Retrocore's BIOS takes the disks' waits away too.
    ///  </para>
    /// </remarks>
    internal override bool FastDisk
    {
        get => base.FastDisk;
        set
        {
            base.FastDisk = value;
            _machine.Bus.HasDiskShortcut = value && _machine.IsClone;
        }
    }

    /// <inheritdoc/>
    public override IReadOnlyList<DebugRegion> Regions =>
    [
        new("Interrupt vectors", 0x0_0000, 0x400, "ram"),
        new("BIOS data", 0x0_0400, 0x100, "ram"),
        .. VideoRegions,
        new("BIOS", SystemRomAddress, AtRoms.HalfSize * 2, "rom"),
        .. _machine.Bus.ExtendedRam.IsEmpty
            ? (ReadOnlySpan<DebugRegion>)[]
            : [new("Extended memory", 0x10_0000, _machine.Bus.ExtendedRam.Length, "ram")]
    ];

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) => Context.PointsTo(register.Name, (ushort)value);

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        I80286CallStack.CallAt(this, Context, _machine.Processor.InterruptDescriptorTable.Base, address);

    /// <summary>
    ///  Gets drive A, which the BIOS boots.
    /// </summary>
    internal FloppyDrive BootDrive => _machine.Bus.Diskettes.Slots[0];

    /// <inheritdoc/>
    public ushort CodeSegment => _machine.Processor.Registers.CS;

    /// <inheritdoc/>
    public void Settle()
    {
        // The BIOS's interrupt routines take milliseconds. A second is far more than one needs.
        int most = _machine.ClockHertz;
        while (most-- > 0)
        {
            int inService = _machine.Bus.Interrupts.InService | _machine.Bus.SecondInterrupts.InService;
            if (IsBetweenInstructions && inService == 0) { break; }
            _machine.StepCycle();
        }

        // A routine that never ends its interrupt leaves it in service, and the program starts all the same.
        most = _machine.ClockHertz;
        while (!IsBetweenInstructions)
        {
            if (most-- == 0)
            {
                throw new ArgumentException("The BIOS halted the 80286 before the program was loaded.");
            }

            _machine.StepCycle();
        }

        Stepper.Forget();
    }

    /// <inheritdoc/>
    public void Enter(ushort segment, ushort entry)
    {
        I8086Registers start = I8086ProgramStart.Registers(_machine.Bus.Ram.Length / 1024, segment, entry);
        _machine.Processor.Registers = new()
        {
            CS = start.CS,
            DS = start.DS,
            ES = start.ES,
            SS = start.SS,
            SP = start.SP,
            IP = start.IP,
            Flags = I80286Flags.InterruptEnable
        };

        Stepper.Forget();
        Stepper.Move();
    }

    // Where the registers can be replaced.
    private bool IsBetweenInstructions =>
        IsInstructionBoundary && _machine.Processor.IsInstructionBoundary && !_machine.Processor.IsTakingInterrupt;

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The BIOS's source, whichever of its versions the machine runs, a clone's too, Cassette BASIC's, and that of an
    ///   Enhanced Graphics Adapter's BIOS, in a machine that has one. The sources of chips that an SDK folder built come
    ///   first.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        PcRomLibrary.AddFolderModules(debug, _boardRoms, PcMemoryArea.Rom);
        PcRomLibrary.AddFolderModules(debug, _adapterRoms, PcMemoryArea.AdapterRom);
        PcSdkModules.AddAt(debug, directory, PeekRom(SystemRomAddress, AtRoms.HalfSize * 2));
        base.AddSdkModules(debug, directory);
    }

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new(
            "model",
            Name,
            $"80286 at {_machine.ClockHertz / 1_000_000} MHz",
            _machine.IsClone
                ? "A PC AT as other makers built it later, with its cards at 8 MHz. The launch's processorMegahertz option: 12, "
                    + "16, 20 or 25."
                : "IBM's Personal Computer AT, the 5170 (1984). The launch's processorMegahertz option: 6 or 8."),
        new(
            "rom",
            "ROM",
            $"BIOS {_bios}",
            _machine.IsClone
                ? "Built from the SDK. The launch's bios option: retrocore, Retrocore's own, or ibm, IBM's of November 15, 1985 "
                    + "for any speed. Its biosImage option: a file with another."
                : _boardRoms is { } board
                    ? $"{board.Set.Name} from the ROM library: {string.Join(" and ", board.Chips.Select(chip => chip.Name ?? "nothing"))}. "
                        + "The launch's roms option chooses the set and each chip."
                    : "MAME's dumps from romDirectory, RETROCORE_IBMPC_ROMS or the cache's ibmpc-roms/extract folder, or the SDK's "
                        + "build of the same."),
        new(
            "memory",
            "Memory",
            _machine.Bus.ExtendedRam.IsEmpty
                ? $"{RamSize / 1024} KB of RAM"
                : $"{RamSize / 1024} KB of RAM and {_machine.Bus.ExtendedRam.Length / 1024} KB above the first megabyte",
            "On the system board and cards. The launch's ramKilobytes option: 256, 512 or 640, and extendedKilobytes: 0 to "
                + "14848 in steps of 512."),
        .. DeviceRows
    ];

    /// <inheritdoc/>
    protected override string Name => _machine.IsClone ? "286 clone" : "IBM PC AT";

    /// <inheritdoc/>
    protected override AdLibCard? SoundCard => _machine.AdLib;

    /// <inheritdoc/>
    protected override Mpu401Card? MidiCard => _machine.Midi;

    /// <inheritdoc/>
    protected override int RamSize => _machine.Bus.Ram.Length;

    /// <inheritdoc/>
    protected override IReadOnlyList<HardwareRow> HardDiskRows =>
    [
        .. _machine.Bus.FixedDisks.Drives.Select(static (disk, number) => new HardwareRow(
            $"hardDisk{number}",
            disk.Info.Name,
            Path.GetFileName(disk.Media?.Label) ?? "none",
            disk.Type == 0
                ? "No drive is there without an image. The launch's hardDisks option, or an image inserted, connects one."
                : $"Type {disk.Type}: {disk.Cylinders} cylinders, {disk.Heads} heads, {disk.Sectors} sectors a track. The BIOS uses "
                    + "another drive's type from the next start.",
            [disk.Id]))
    ];

    /// <inheritdoc/>
    protected override void SetKey(PcKey key, bool isDown) => _machine.Bus.Keyboard.Keyboard.SetKey(key, isDown);

    /// <inheritdoc/>
    protected override void ReleaseAll() => _machine.Bus.Keyboard.Keyboard.ReleaseAll();

    /// <inheritdoc/>
    protected override bool IsKey(PcKey key) => key == AtKeyboardController.SystemRequest || base.IsKey(key);

    private I80286Context Context => I80286Context.Of(_machine.Processor);
}
