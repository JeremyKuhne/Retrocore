// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A slot card with a Z80 that borrows its host's bus by DMA while the 6502 waits, as Microsoft's SoftCards do.
/// </summary>
/// <remarks>
///  <para>
///   The Z80 is held in WAIT while the 6502 runs, and resumes where it stopped. When it gives the bus back it
///   finishes its instruction and waits at the next one's opcode fetch. The host's machine steps the card, one Z80
///   T-state at a time, and holds its 6502 at its next opcode fetch while the Z80 has the bus.
///  </para>
/// </remarks>
[Stateful]
public abstract partial class Z80Card
{
    // Whether the Z80 reached an instruction boundary after giving the bus back, so WAIT holds it at the next one's
    // opcode fetch rather than in the middle of an instruction. It stays until that fetch reads its opcode.
    private bool _drained;

    // The Z80's T-state count at the boundary it drained to.
    private ulong _drainedAt;

    /// <summary>
    ///  Constructs a card, off, with its Z80 waiting.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <param name="refreshesHost">Whether the waiting 6502 reads in each opcode fetch's refresh, at first.</param>
    protected Z80Card(int slot, bool refreshesHost)
        : this(slot, refreshesHost, apple2: null)
    {
    }

    /// <summary>
    ///  Constructs a card, off, with its Z80 waiting, whose bus reaches an Apple II's directly.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <param name="refreshesHost">Whether the waiting 6502 reads in each opcode fetch's refresh, at first.</param>
    /// <param name="apple2">
    ///  The Apple II's bus, which the Z80's reads and writes reach directly rather than through <see cref="HostRead"/>
    ///  and <see cref="HostWrite"/>.
    /// </param>
    private protected Z80Card(int slot, bool refreshesHost, Apple2Bus? apple2)
    {
        Slot = slot;
        RefreshesHost = refreshesHost;
        Bus = new(this, apple2);
        Processor = new(Bus);
        Processor.Signals = Z80Signals.Wait;
    }

    /// <summary>
    ///  Gets the slot the card is in.
    /// </summary>
    public int Slot { get; }

    /// <summary>
    ///  Gets the card's Z80.
    /// </summary>
    public Z80Processor<Z80CardBus> Processor { get; }

    /// <summary>
    ///  Gets whether the Z80 has the bus, with the 6502 held.
    /// </summary>
    public bool OwnsBus { get; private set; }

    /// <summary>
    ///  Gets whether the Z80 is running: while it has the bus, and after it gives the bus back until its next
    ///  access, which WAIT holds.
    /// </summary>
    public bool Running { get; private set; }

    /// <summary>
    ///  Gets or sets whether the waiting 6502 reads once in each opcode fetch's refresh.
    /// </summary>
    [NotState("A setting of the card, which its slot's settings restore")]
    public bool RefreshesHost { get; set; }

    /// <summary>
    ///  Gets or sets what to call each time the Z80 reaches an instruction boundary, such as a debugger's check for
    ///  a breakpoint at the next instruction.
    /// </summary>
    [NotState("The debugger's")]
    public Action<Z80Card>? InstructionBoundary { get; set; }

    /// <summary>
    ///  Gets or sets what to call after each T-state the Z80 runs, before <see cref="InstructionBoundary"/>, such as a
    ///  debugger following the opcodes it fetches.
    /// </summary>
    [NotState("The debugger's")]
    public Action<Z80Card>? TStateStepped { get; set; }

    /// <summary>
    ///  Gets whether WAIT holds the Z80 at the opcode fetch of its next instruction, with the 6502 running, or held it
    ///  there and the Z80, given the bus back, has not stepped since: its PC is that instruction's address, and nothing
    ///  of it has run past its fetch's first T-state.
    /// </summary>
    public bool WaitingAtInstruction => _drained && Processor.AccessSamplingWait == Z80MemoryAccess.OpcodeFetch;

    /// <summary>
    ///  Gets the T-states the instruction <see cref="WaitingAtInstruction"/> waits at has run: its fetch's first and
    ///  the wait states that held its read. Zero when it does not wait.
    /// </summary>
    public ulong HeldTStates => WaitingAtInstruction ? Processor.CycleCount - _drainedAt : 0;

    /// <summary>
    ///  Gets the Z80's T-state count at the instruction boundary it reached after giving the bus back, until it reads
    ///  the next instruction's opcode; null while it has not reached one.
    /// </summary>
    public ulong? DrainedAt => _drained ? _drainedAt : null;

    // The Z80's bus, which keeps the card's translation page by page.
    [NotState("Set as the machine is built")]
    private Z80CardBus Bus { get; }

    /// <summary>
    ///  Gets the host address a Z80 address reaches.
    /// </summary>
    /// <param name="address">The Z80 address.</param>
    /// <returns>The host address.</returns>
    public abstract ushort Translate(ushort address);

    /// <summary>
    ///  Reads what the Z80 would see at an address, without side effects.
    /// </summary>
    /// <param name="address">The Z80 address.</param>
    /// <returns>The value.</returns>
    public abstract byte Peek(ushort address);

    /// <summary>
    ///  Gets how many times the Z80 has been reset or stopped by a reset, so a debugger knows to forget its calls.
    /// </summary>
    [NotState("The debugger's")]
    public int Resets { get; private set; }

    /// <summary>
    ///  Gets how many times the card has reset its Z80 to start from zero, abandoning the instruction it was in; a
    ///  host's RESET that only stops the Z80 leaves that instruction to finish once the Z80 has the bus again.
    /// </summary>
    [NotState("The debugger's")]
    public int Restarts { get; private set; }

    /// <summary>
    ///  Gets whether the card starts its Z80 from zero when it next gives it the bus, as after the host's RESET, so a
    ///  halted Z80 without the bus can run again.
    /// </summary>
    public virtual bool RestartPending => false;

    /// <summary>
    ///  Gives the Z80 the bus, as the 6502's switch does, unless it has it; a debugger starting a Z80 program uses
    ///  it. The Z80 goes on from where it is, and a reset the card has waiting for its next switch is spent.
    /// </summary>
    public virtual void TakeBus() => Start(reset: false);

    /// <summary>
    ///  Runs the Z80 for one T-state, if it is running.
    /// </summary>
    /// <param name="heldAddress">The address the waiting 6502 reads in a refresh: its next opcode's.</param>
    public void StepTState(ushort heldAddress)
    {
        if (!Running) { return; }
        Processor.StepCycle();
        TStateStepped?.Invoke(this);
        if (Processor.FetchedOpcode) { _drained = false; }
        // The 6502's read comes in the refresh T-state of each opcode fetch, the one after the opcode's read.
        if (RefreshesHost && OwnsBus && Processor.IsRefreshing) { HostRead(heldAddress); }
        if (!OwnsBus)
        {
            if (!_drained && Processor.IsInstructionBoundary)
            {
                _drained = true;
                _drainedAt = Processor.CycleCount;
            }

            if (Processor.IsHeld) { Running = false; }
        }

        if (InstructionBoundary is { } boundary && Processor.IsInstructionBoundary) { boundary(this); }
    }

    /// <summary>
    ///  Reads the host's bus for the Z80, at a host address, with side effects.
    /// </summary>
    /// <param name="address">The host address.</param>
    /// <returns>The value.</returns>
    protected internal abstract byte HostRead(ushort address);

    /// <summary>
    ///  Has the Z80's bus take its pages from <see cref="Translate"/>: once the card can translate, and whenever its
    ///  translation changes.
    /// </summary>
    protected void TranslationChanged() => Bus.MapPages();

    /// <summary>
    ///  Writes the host's bus for the Z80, at a host address.
    /// </summary>
    /// <param name="address">The host address.</param>
    /// <param name="value">The value.</param>
    protected internal abstract void HostWrite(ushort address, byte value);

    /// <summary>
    ///  Answers a Z80 <c>IN</c>.
    /// </summary>
    /// <param name="port">The port, with the high byte the Z80 puts on the bus.</param>
    /// <returns>The value; nothing drives the bus unless the card decodes the port.</returns>
    protected internal virtual byte In(ushort port) => 0xFF;

    /// <summary>
    ///  Answers a Z80 <c>OUT</c>; nothing decodes it unless the card does.
    /// </summary>
    /// <param name="port">The port, with the high byte the Z80 puts on the bus.</param>
    /// <param name="value">The value.</param>
    protected internal virtual void Out(ushort port, byte value)
    {
    }

    /// <summary>
    ///  Gives the Z80 the bus, unless it has it.
    /// </summary>
    /// <param name="reset">
    ///  Whether the Z80 starts from zero, abandoning the instruction it waited at; the reset is an instruction boundary
    ///  for <see cref="InstructionBoundary"/>.
    /// </param>
    protected void Start(bool reset)
    {
        if (OwnsBus) { return; }
        OwnsBus = true;
        Running = true;
        Processor.Signals &= ~Z80Signals.Wait;

        // A Z80 given the bus back at a boundary, before its next fetch began, is at an instruction as any running
        // one is; the drain stands only for a fetch begun with the 6502 holding the bus. (CycleCount only grows, so
        // the T-states counted from the drain never wrap.)
        if (Processor.IsInstructionBoundary) { _drained = false; }
        if (reset)
        {
            _drained = false;
            Processor.Reset();
            Resets++;
            Restarts++;
            InstructionBoundary?.Invoke(this);
        }
    }

    /// <summary>
    ///  Gives the 6502 the bus back, if the Z80 has it. The Z80 finishes its instruction, then waits at its next
    ///  access.
    /// </summary>
    protected void Stop()
    {
        if (!OwnsBus) { return; }
        OwnsBus = false;

        // A supervision timer can take the bus between instructions, with nothing left to finish. A Z80 still waiting
        // at the fetch it drained to, given the bus and taken it again before it stepped, keeps that drain.
        if (!_drained && Processor.IsInstructionBoundary)
        {
            _drained = true;
            _drainedAt = Processor.CycleCount;
        }

        Processor.Signals |= Z80Signals.Wait;
    }

    /// <summary>
    ///  Stops the Z80 at once, wherever it is, as the host's RESET does.
    /// </summary>
    protected void Halt()
    {
        Resets++;
        OwnsBus = false;
        Running = false;
        _drained = false;
        Processor.Signals |= Z80Signals.Wait;
    }
}
