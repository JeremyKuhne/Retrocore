// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  A caller-clocked Texas Instruments TMS 9900 with a caller-owned memory bus and CRU.
/// </summary>
/// <typeparam name="TBus">The memory bus and CRU.</typeparam>
/// <remarks>
///  <para>
///   Designed from the <i>TMS 9900 Microprocessor Data Manual</i> (May 1976), cited by section. Each
///   <see cref="Step"/> runs one clock of the hold state while HOLD is active, or else one instruction, or one
///   RESET, LOAD or interrupt sequence, or one pass of the idle state, in the order of the data manual's flow chart
///   (Figure 8): after an instruction, LOAD is taken first; after RESET, <c>BLWP</c> and <c>XOP</c> only LOAD is
///   tested, not interrupts; after the LOAD and interrupt sequences the next instruction runs before anything else is
///   tested.
///  </para>
///  <para>
///   Clocks follow Table 3 and address modification tables A and B (§3.6): an instruction takes its C clocks plus
///   the wait clocks the bus adds to each of its M memory cycles, T = tc(C + W·M). Within an instruction or a sequence
///   the machine cycles, two clocks each and a memory cycle's waits, come in the order of the <i>9900 Family Systems
///   Design and Data Book</i> (1978), "Complete Listing of Machine Cycles", pp. 4-89 to 4-105, cited as [MC]. So
///   <see cref="Clocks"/>, read from the bus, is the clock a memory cycle starts at or a CRU bit moves in: its cycle's
///   second (§2.9.3). Where the listing's total differs from Table 3's (<c>LIMI</c>, <c>NEG</c>, <c>DIV</c>'s overflow and
///   most counts of <c>STCR</c>, by a cycle or two), the table decides and the extra cycle's place is this core's choice.
///  </para>
///  <para>
///   HOLD (§2.9.2) is taken between steps rather than at the next non-memory cycle within an instruction, so an
///   instruction in progress finishes before the hold state starts, which can take longer than the data manual's
///   bound of (4 + W) clocks plus setup and HOLDA's one; and as a hold never falls inside an instruction, the
///   extra clock the chip takes after a hold that interrupts a CRU transfer is never taken.
///  </para>
/// </remarks>
public sealed partial class Tms9900Processor<TBus>
    where TBus : ISignaledBus<ushort, ushort, Tms9900BusAccess>, ITms9900CruBus
{
    /// <summary>
    ///  The clocks of a pass of the idle state, which repeats <c>IDLE</c>'s code and CRUCLK pulse (§2.6). The data
    ///  manual does not give its period, so this is the two clocks of one CRU output bit (Figure 11).
    /// </summary>
    internal const int IdleClocks = 2;

    /// <summary>
    ///  The clocks of a step in the hold state: one clock, tc(φ), the unit HOLD's timing is given in (§2.9.2).
    /// </summary>
    internal const int HoldClocks = 1;

    private const ushort ResetVector = 0x0000;
    private const ushort LoadVector = 0xFFFC;
    private const ushort XopVectors = 0x0040;

    private TBus _bus;
    private ushort _pc;
    private ushort _wp;
    private ushort _st;
    private ulong _clocks;
    private byte? _interruptLevel;
    private bool _resetPending = true;
    private bool _loadPending;
    private bool _idle;
    private bool _hold;
    private Tms9900Check _check = Tms9900Check.All;

    /// <summary>
    ///  Initializes a TMS 9900 with RESET pending, as at power-up: the first <see cref="Step"/> runs the RESET
    ///  sequence, unless <see cref="Registers"/> is set first.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public Tms9900Processor(TBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        _bus = bus;
    }

    /// <summary>
    ///  Gets a read-only reference to the live bus.
    /// </summary>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Gets the elapsed clock count: each instruction's and sequence's clocks, with the bus's wait clocks. During a
    ///  bus call it is the clock that access is at.
    /// </summary>
    public ulong Clocks => _clocks;

    /// <summary>
    ///  Adds wait clocks for READY held low longer than a bus response carries (at most 255 clocks), as a disk
    ///  controller holding it until its data is ready; they count in <see cref="Clocks"/>.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    public void AddWaitClocks(ulong clocks) => _clocks += clocks;

    /// <summary>
    ///  Gets or sets the registers. Setting them drops a pending RESET or LOAD and ends the idle state; what is tested
    ///  before the next instruction stays as it was, so after the LOAD or an interrupt sequence the next instruction
    ///  still runs first. HOLD and HOLDA stay as they were.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The status register's unused bits, ST7-ST11, read as zero (§3.4).
    ///  </para>
    ///  <para>
    ///   PC and WP keep the least significant bit they are given (TI's bit 15, which A15 would carry), although the
    ///   bus has no A15 to drive it: the data manual does not say whether the registers have it. Memory cycles use
    ///   the even address, and a workspace register is always the word at WP + 2R with that bit clear, so a byte
    ///   instruction's register operand is its left byte.
    ///  </para>
    /// </remarks>
    public Tms9900Registers Registers
    {
        get => new() { ProgramCounter = _pc, WorkspacePointer = _wp, Status = _st };
        set
        {
            _pc = value.ProgramCounter;
            _wp = value.WorkspacePointer;
            _st = (ushort)(value.Status & Tms9900Status.Implemented);
            _resetPending = false;
            _loadPending = false;
            _idle = false;
        }
    }

    /// <summary>
    ///  Gets or sets the interrupt request: <see langword="null"/> while INTREQ is inactive, otherwise the level the
    ///  interrupt code IC0-IC3 gives, 0 (highest priority) to 15. The processor takes it after an instruction when the
    ///  level is at most the status register's mask (§2.2, Table 1); it should stay asserted until the service routine
    ///  clears its cause.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The level is above 15.</exception>
    public byte? InterruptLevel
    {
        get => _interruptLevel;
        set
        {
            if (value > 15)
            {
                throw new ArgumentOutOfRangeException(nameof(value), value, "The interrupt levels are 0 to 15.");
            }

            _interruptLevel = value;
        }
    }

    /// <summary>
    ///  Gets whether an <c>IDLE</c> instruction has suspended execution until an interrupt, LOAD or RESET.
    /// </summary>
    public bool IsIdle => _idle;

    /// <summary>
    ///  Gets or sets the HOLD input: <see langword="true"/> while an external controller holds it active (low) to
    ///  use the memory bus (§2.9.2). The processor enters the hold state at the next step and stays there, doing
    ///  nothing else, until HOLD is released.
    /// </summary>
    public bool Hold
    {
        get => _hold;
        set => _hold = value;
    }

    /// <summary>
    ///  Gets HOLDA: whether the processor is in the hold state, its buses released (§2.9.2). It follows
    ///  <see cref="Hold"/> at the next step, so it stays set until a step after HOLD is released.
    /// </summary>
    public bool IsHoldAcknowledged { get; private set; }

    /// <summary>
    ///  Gets whether a line holds the processor, as every core reports it: here HOLD, while
    ///  <see cref="IsHoldAcknowledged"/> is set. READY's waits are part of each step's clocks, so they never show.
    /// </summary>
    public bool IsHeld => IsHoldAcknowledged;

    /// <summary>
    ///  Gets whether LOAD has been asserted and not yet taken.
    /// </summary>
    public bool IsLoadPending => _loadPending;

    /// <summary>
    ///  Gets whether RESET has been asserted and its sequence not yet run, as at power-up.
    /// </summary>
    public bool IsResetPending => _resetPending;

    /// <summary>
    ///  Gets the execution status: <see cref="ProcessorExecutionStatus.Waiting"/> in the idle state. The hold state
    ///  does not change it, as a line that holds the processor changes no core's status; <see cref="IsHeld"/> shows
    ///  it.
    /// </summary>
    public ProcessorExecutionStatus Status =>
        _idle ? ProcessorExecutionStatus.Waiting : ProcessorExecutionStatus.Running;

    /// <summary>
    ///  Asserts RESET: the next <see cref="Step"/> runs the RESET sequence, which takes the level 0 vector and clears
    ///  the status register (§2.8, Table 2). A pending LOAD stays pending and is taken right after it.
    /// </summary>
    public void Reset()
    {
        _resetPending = true;
        _idle = false;
    }

    /// <summary>
    ///  Pulses LOAD, the nonmaskable interrupt: the processor takes the vector at <c>>FFFC</c> after the instruction
    ///  in progress, or at once in the idle state (§2.7, Table 2).
    /// </summary>
    public void Load() => _loadPending = true;

    /// <summary>
    ///  Runs one instruction, or one RESET, LOAD or interrupt sequence, or one pass of the idle state, or one clock
    ///  of the hold state.
    /// </summary>
    /// <returns>
    ///  What the step reached: <see cref="StepStop.Waiting"/> for <c>IDLE</c> and each pass of the idle state. A
    ///  clock of the hold state reaches no boundary, so it gives <see cref="StepStop.BudgetExhausted"/>, or
    ///  <see cref="StepStop.Waiting"/> if the processor is also idle.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   The hold state comes before everything else, a pending RESET included: the data manual does not say which
    ///   wins, and this core takes the hold, since RESET's sequence starts with memory cycles the processor cannot
    ///   make while it has released the bus. Leaving it, the processor carries on where it stopped: in the idle state
    ///   if it was idle and no RESET came, otherwise with what it would have tested or run next.
    ///  </para>
    /// </remarks>
    public StepStop Step()
    {
        IsHoldAcknowledged = _hold;
        if (_hold)
        {
            _clocks += HoldClocks;
            return ProcessorExecutionResult.StopFor(Status, StepStop.BudgetExhausted);
        }

        if (_resetPending)
        {
            ResetSequence();
            return StepStop.ResetCompleted;
        }

        if (_check != Tms9900Check.None || _idle)
        {
            if (_loadPending)
            {
                _loadPending = false;
                _idle = false;
                Internal(1);
                ContextSwitch(LoadVector);
                _st &= unchecked((ushort)~Tms9900Status.InterruptMask);
                _check = Tms9900Check.None;
                return StepStop.InterruptEntered;
            }

            bool testInterrupt = _check == Tms9900Check.All || _idle;
            if (testInterrupt && _interruptLevel is byte level && level <= (_st & Tms9900Status.InterruptMask))
            {
                _idle = false;
                Internal(1);
                ContextSwitch((ushort)(level * 4));
                _st = (ushort)((_st & ~Tms9900Status.InterruptMask) | (level == 0 ? 0 : level - 1));
                _check = Tms9900Check.None;
                return StepStop.InterruptEntered;
            }

            if (_idle)
            {
                _clocks += IdleClocks - 1;
                _bus.External(Tms9900ExternalInstruction.Idle);
                _clocks++;
                return StepStop.Waiting;
            }
        }

        _check = Tms9900Check.All;
        ushort opcode = ReadWord(_pc, Tms9900BusAccess.InstructionAcquisition);
        _pc += 2;
        Internal(1);
        Execute(opcode);
        return ProcessorExecutionResult.StopFor(Status, StepStop.InstructionRetired);
    }

    /// <summary>
    ///  Runs steps until at least a number of clocks have passed.
    /// </summary>
    /// <param name="clockBudget">The clocks to run.</param>
    /// <returns>
    ///  The clocks run, which can pass the budget by part of an instruction, and why the run returned:
    ///  <see cref="StepStop.Waiting"/> if it ended in the idle state, otherwise
    ///  <see cref="StepStop.BudgetExhausted"/>.
    /// </returns>
    public ProcessorExecutionResult Run(ulong clockBudget)
    {
        ulong start = _clocks;
        while (_clocks - start < clockBudget)
        {
            Step();
        }

        StepStop stop = ProcessorExecutionResult.StopFor(Status, StepStop.BudgetExhausted);
        return new ProcessorExecutionResult { Stop = stop, Cycles = _clocks - start };
    }

    private void ResetSequence()
    {
        // 26 clocks, 5 memory cycles (Table 3): the vector, then the previous context into the new workspace; the
        // status register is cleared (Table 2's RESET).
        _resetPending = false;
        _idle = false;
        Internal(3);
        ContextSwitch(ResetVector);
        _st = 0;
        _check = Tms9900Check.Load;
    }

    // Takes a vector's WP and PC and stores the previous WP, PC and ST in the new workspace's R13-R15 (§2.1-2.2).
    private void ContextSwitch(ushort vector) => SwitchContext(ReadWord(vector), (ushort)(vector + 2));

    // Stores the context in a workspace, ST, PC and then WP, and only then reads the new PC [MC].
    private void SwitchContext(ushort workspace, ushort counterAddress)
    {
        Internal(1);
        WriteWord((ushort)(workspace + 30), _st);
        Internal(1);
        WriteWord((ushort)(workspace + 28), _pc);
        Internal(1);
        WriteWord((ushort)(workspace + 26), _wp);
        Internal(1);
        _pc = ReadWord(counterAddress);
        _wp = workspace;
        Internal(1);
    }

    // Machine cycles that use neither the memory nor the CRU: two clocks each.
    private void Internal(int cycles) => _clocks += (ulong)(cycles * 2);

    private ushort ReadWord(ushort address, Tms9900BusAccess access = Tms9900BusAccess.None)
    {
        BusResponse response = _bus.Read((ushort)(address & 0xFFFE), access, out ushort value);
        _clocks += 2UL + response.WaitClocks;
        return value;
    }

    private void WriteWord(ushort address, ushort value, Tms9900BusAccess access = Tms9900BusAccess.None)
    {
        BusResponse response = _bus.Write((ushort)(address & 0xFFFE), access, value);
        _clocks += 2UL + response.WaitClocks;
    }

    // A CRU bit's cycle: the address is out from the first clock, and CRUIN is sampled or CRUCLK pulsed in the second.
    private bool ReadCru(ushort bitAddress)
    {
        _clocks++;
        bool value = _bus.ReadCru(bitAddress);
        _clocks++;
        return value;
    }

    private void WriteCru(ushort bitAddress, bool value)
    {
        _clocks++;
        _bus.WriteCru(bitAddress, value);
        _clocks++;
    }

    private ushort RegisterAddress(int register) => (ushort)((_wp + (register * 2)) & 0xFFFE);

    private ushort ReadRegister(int register, Tms9900BusAccess access = Tms9900BusAccess.None) =>
        ReadWord(RegisterAddress(register), access);

    private void WriteRegister(int register, ushort value) => WriteWord(RegisterAddress(register), value);

    // Reads the word after the instruction: an address or an immediate.
    private ushort FetchOperand()
    {
        ushort value = ReadWord(_pc);
        _pc += 2;
        return value;
    }
}
