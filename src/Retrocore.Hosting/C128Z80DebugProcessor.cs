// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Hosting;

/// <summary>
///  The 128's Z80 as the debugger sees it: its own thread, registers and calls, and the memory the MMU maps for it,
///  with the BIOS ROM at <c>$0000-$0FFF</c> of bank 0. Everything that is the machine's, not the CPU's, is the
///  8502's target's.
/// </summary>
/// <remarks>
///  <para>
///   The session runs this view while the Z80 has the bus (the MCR's bit 0 low). The Z80 stops in the T-state that
///   gives the 8502 the bus, so it can wait in the middle of the instruction that wrote the MCR (as a store's last
///   T-states), and finishes that instruction when it next has the bus; it never runs beside the 8502. Its calls are
///   followed from each T-state the machine runs, whichever view steps it.
///  </para>
/// </remarks>
internal sealed class C128Z80DebugProcessor : DebugProcessorBase, IBusTakingProcessor, IProgramLoader
{
    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    private readonly C128DebugTarget _target;
    private readonly C128Machine _machine;
    private readonly Z80CallStack _calls;
    private DebugFrame? _before;
    private bool _fromWait;
    private byte _mode;
    private Z80Instruction _ran;
    private int _resets;

    /// <summary>
    ///  Creates the view of the machine's Z80.
    /// </summary>
    /// <param name="target">The 8502's target.</param>
    /// <param name="machine">The machine.</param>
    internal C128Z80DebugProcessor(C128DebugTarget target, C128Machine machine)
    {
        _target = target;
        _machine = machine;
        _calls = new(this);
        _resets = machine.Resets;
        machine.Z80TStateStepped = TStateStepped;

        // The bank's areas follow the Z80's map: the BIOS where it reads the ROM at $0000-$0FFF of bank 0, so the
        // BIOS's source applies there, in the bank's views as on the Z80's thread, and its breakpoints stop there.
        C128Z80Bus bus = machine.Bus.Z80;
        Bank = new(
            "z80",
            "The Z80's memory",
            [C128Z80MemoryArea.Z80, C128Z80MemoryArea.Bios],
            [(0x0000, 0x10000)],
            address => bus.Peek(address),
            bus.TryPoke,
            Z80Isa.InstructionSet,
            bus.CanPoke,
            AreaAt: address => ReadArea(address));
    }

    /// <summary>
    ///  Gets the Z80's address space as a memory bank, which names it in references such as <c>z80:0x0100</c>.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    private Z80Processor<C128Z80Bus> Z80 => _machine.Z80;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80's T-states.
    ///  </para>
    /// </remarks>
    public ulong OwnCycles => Z80.CycleCount;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None: the Z80 waits for the bus wherever it gave it up, not at an opcode fetch.
    ///  </para>
    /// </remarks>
    public ulong HeldCycles => 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Always null: the Z80 runs nothing after the T-state that gives the 8502 the bus.
    ///  </para>
    /// </remarks>
    public ulong? DrainedAt => null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's resets, which start the Z80 again from zero with the bus.
    ///  </para>
    /// </remarks>
    public int Restarts => _machine.Resets;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Never: a reset gives the Z80 the bus at once.
    ///  </para>
    /// </remarks>
    public bool RestartPending => false;

    /// <inheritdoc/>
    public bool OwnsBus => _machine.Mmu.Z80Enabled;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only while it has the bus.
    ///  </para>
    /// </remarks>
    public bool Running => OwnsBus;

    /// <inheritdoc/>
    public ProcessorCycle OwnLastCycle => Z80.LastCycle;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Always the Z80's own map's: the 8502's differs where the BIOS and the colour RAM are, at its port, and at
    ///   <c>$D000-$DFFF</c>, where it may have the I/O and the Z80 has what is under it.
    ///  </para>
    /// </remarks>
    public Enum? AreaOf(in ProcessorCycle ownCycle, bool write) =>
        _machine.Bus.Z80.Area((ushort)ownCycle.Address, write);

    /// <inheritdoc/>
    public ulong Instructions { get; private set; }

    /// <inheritdoc/>
    public bool Stepped { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Never: the 8502 runs no cycle beside the Z80.
    ///  </para>
    /// </remarks>
    public bool StartsHostCycle => false;

    /// <inheritdoc/>
    public ProcessorCycle? HostCycle => null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the 8502 does, by clearing the MCR's bit 0; the Z80 then runs to the end of the instruction it gave the
    ///   bus up in, so a program can start at its next instruction. The 8502 is held where it is, which for a launch
    ///   is between its instructions.
    ///  </para>
    /// </remarks>
    public void TakeBus()
    {
        if (OwnsBus) { return; }
        _machine.Mmu.WriteIo(5, (byte)(_machine.Mmu.ModeLatches & ~C128Mmu.Mcr8502));

        // At most the rest of an instruction's T-states, however long the VIC-IIe holds the Z80 off the bus.
        for (int count = 0, steps = 0;
            count < 64 && steps < 0x10000 && _machine.Mmu.Z80Enabled && !Z80.IsInstructionBoundary;
            steps++)
        {
            _machine.StepCycle();
            if (_machine.Z80Stepped) { count++; }
        }
    }

    /// <inheritdoc/>
    public void Begin()
    {
        Forget();
        _calls.Reset();
        Begin(Frame);
    }

    // Each T-state the Z80 runs, whichever view steps the machine: the opcodes it fetches and whether it is taking an
    // interrupt, which tell what ran, and at an instruction boundary the instruction that ended, for the calls.
    private void TStateStepped()
    {
        bool fetched = Z80.FetchedOpcode;
        _ran.Observe(Z80.IsTakingInterrupt, fetched, fetched ? Z80.LastCycle : default, _mode);
        if (!Z80.IsInstructionBoundary) { return; }

        bool restarted = _machine.Resets != _resets;
        Forget();
        DebugFrame after = Frame;

        // A halted Z80's refresh fetches read the instruction after its HALT without running it.
        bool refresh = _fromWait && Z80.IsWaiting;
        if (!restarted && !refresh) { Instructions++; }
        if (_before is { } before && !refresh) { _calls.Complete(before, after, _ran); }
        Begin(after);
    }

    // Starts following what runs from a boundary.
    private void Begin(in DebugFrame at)
    {
        _before = at;
        _fromWait = Z80.IsWaiting;
        _mode = Z80.Registers.InterruptMode;
        _ran = default;
    }

    // Forgets the Z80's calls once a reset has started it again.
    private void Forget()
    {
        if (_machine.Resets == _resets) { return; }
        _resets = _machine.Resets;
        _calls.Reset();
        _before = null;
    }

    /// <summary>
    ///  Starts following the Z80 afresh after a reset, from its start at zero.
    /// </summary>
    internal void Restarted()
    {
        Forget();
        Begin(Frame);
    }

    /// <inheritdoc/>
    public override string ThreadName => "C128 Z80";

    /// <inheritdoc/>
    public override string Cpu => "Z80";

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => Z80Isa.InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A memory access's address is the 8502's for the same memory, so data breakpoints watch it there: the BIOS at
    ///   <c>$D000-$DFFF</c> (the kernal chip's ROM for a read, bank 0's RAM for a write) and the colour RAM at
    ///   <c>$D800-$DBFF</c>; elsewhere the two maps are the same, but for the 8502's port at <c>$00</c> and <c>$01</c>
    ///   and the I/O at <c>$D000-$DFFF</c>, where the Z80 reaches the RAM or ROM under them.
    ///  </para>
    /// </remarks>
    public override ProcessorCycle LastCycle
    {
        get
        {
            ProcessorCycle cycle = Z80.LastCycle;
            return cycle.Operation is BusOperation.Read or BusOperation.Write
                ? cycle with { Address = _machine.Bus.Z80.MachineAddress((ushort)cycle.Address) }
                : cycle;
        }
    }

    /// <inheritdoc/>
    public override DebugFrame Frame => Trs80DebugTarget.FrameOf(Z80.Registers);

    /// <inheritdoc/>
    public override int StackPointer => Z80.Registers.SP;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => Z80.Registers.PC;
        set
        {
            Z80Registers registers = Z80.Registers;
            registers.PC = (ushort)value;
            Z80.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => Z80.IsInstructionBoundary;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => Z80.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A halted Z80 runs a refresh fetch every four T-states without leaving the instruction after its HALT.
    ///  </para>
    /// </remarks>
    public override bool IsIdle => Z80.IsWaiting;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the 8502 has the bus.
    ///  </para>
    /// </remarks>
    public override bool IsHeld => !OwnsBus;

    /// <inheritdoc/>
    public override bool InInstruction => !IsInstructionBoundary;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The VIC-IIe's bad lines hold the Z80 off the bus for 40 cycles at a time, in the middle of an instruction.
    ///  </para>
    /// </remarks>
    public override int InstructionSteps => 256;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack
    {
        get
        {
            Forget();
            return _calls;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The view itself: a program built for the Z80 loads in the Z80's addresses.
    ///  </para>
    /// </remarks>
    public override IProgramLoader? Loader => this;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>$3000</c>, in RAM bank 0 with the map BASIC leaves: <c>$0000-$0FFF</c> is the BIOS ROM there, and
    ///   <c>$1000-$13FF</c> the colour RAM while the I/O is mapped.
    ///  </para>
    /// </remarks>
    public int DefaultLoadAddress => 0x3000;

    /// <inheritdoc/>
    public Enum ProgramArea => C128Z80MemoryArea.Z80;

    /// <inheritdoc/>
    public bool CollapsesMacros(AssemblyDialect? dialect) => dialect == AssemblyDialect.Macro10;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "C", "D", "E", "H", "L", "IX", "IY"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Page zero, which is CP/M's in bank 1.
    ///  </para>
    /// </remarks>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Page zero", 0, 256);

    /// <inheritdoc/>
    public override byte Peek(uint address) => _machine.Bus.Z80.Peek((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The BIOS where the Z80 reads its ROM, so the BIOS's source applies only there; the rest of its memory is one
    ///   area, which a Z80 program loads in.
    ///  </para>
    /// </remarks>
    public override Enum ReadArea(uint address) =>
        _machine.Bus.Z80.Area((ushort)address) == C128MemoryArea.Kernal && address < C128SdkModules.Z80BiosSize
            ? C128Z80MemoryArea.Bios
            : C128Z80MemoryArea.Z80;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80's memory: a write never reaches the BIOS ROM.
    ///  </para>
    /// </remarks>
    public override Enum WriteArea(uint address) => C128Z80MemoryArea.Z80;

    /// <inheritdoc/>
    public override int? PointsTo(IsaRegister register, long value) =>
        register.Name is not ("AF" or "AF'") ? base.PointsTo(register, value) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One of the Z80's T-states, half of a 1 MHz cycle, or a whole cycle in which the VIC-IIe holds it off the bus.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        _machine.StepCycle();
        _target.ReleaseWhenDue();
        Stepped = _machine.Z80Stepped;
        return Stepped && Z80.FetchedOpcode;
    }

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

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">The Z80 reads ROM or I/O there now.</exception>
    public override void Poke(uint address, byte value)
    {
        if (!_machine.Bus.Z80.TryPoke((ushort)address, value))
        {
            throw new ArgumentException($"The Z80 reads ROM or I/O at ${address:X4} now, not RAM.");
        }
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => _machine.Bus.Z80.CanPoke((ushort)address);

    /// <inheritdoc/>
    public override string KindAt(uint address)
    {
        C128MemoryArea area = _machine.Bus.Z80.Area((ushort)address);
        return IDebugTarget.KindName(((IMachine)_machine).AreaKind((int)area), area == C128MemoryArea.ColourRam);
    }

    /// <inheritdoc/>
    public void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0 || bytes.Length > 0x10000 - address)
        {
            throw new ArgumentException("Program must fit in the Z80's 64K.");
        }

        for (int index = 0; index < bytes.Length; index++)
        {
            Poke((uint)(address + index), bytes[index]);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its <see cref="Bank"/>: the memory the MMU maps for the Z80, named <c>z80</c>.
    ///  </para>
    /// </remarks>
    public override IAddressSpace Memory => Bank;
}
