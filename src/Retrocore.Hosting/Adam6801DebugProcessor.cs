// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  One of the Adam's 6801s as a processor of its own beside the Z80: the ADAMnet master's, or the keyboard's, the
///  printer's, the Data Pack drive's or a disk drive's.
/// </summary>
/// <remarks>
///  <para>
///   Every 6801 runs while the machine runs, each clocked in E cycles as the Adam steps, so this view follows its
///   instructions as they end, for its call stack, whichever processor's view is running. What belongs to the machine
///   (its clock, displays, devices and input) is the Adam's.
///  </para>
///  <para>
///   Its memory is the 6801's own address space: the registers at <c>$00-$1F</c>, the internal RAM at
///   <c>$80-$FF</c>, the firmware ROM, and what its external bus answers, read without side effects. The debugger
///   writes only the internal RAM.
///  </para>
/// </remarks>
internal sealed class Adam6801DebugProcessor : DebugProcessorBase, IAreaScopedMemory, IBesideProcessor
{
    private static readonly DebugRegisters s_registers = new(M6800Isa.Description);

    private readonly AdamDebugTarget _host;
    private readonly IM6801View _chip;
    private readonly M6800CallStack _calls;
    private M6800Registers _before;
    private bool _instruction;
    private bool _fromWait;
    private bool _fetched;
    private bool _interrupt;
    private byte _opcode;

    // The boundaries interrupts were taken at, PC and S, innermost last: the RTI that returns to one comes back to a
    // boundary already reached. At most InterruptsKept are kept; deeper nesting is forgotten from the outside.
    private readonly List<(ushort ProgramCounter, ushort StackPointer)> _interrupted = [];
    private const int InterruptsKept = 16;

    /// <summary>
    ///  Creates the view and starts following the 6801's instructions.
    /// </summary>
    /// <param name="host">The Adam.</param>
    /// <param name="chip">The 6801.</param>
    /// <param name="area">The area that names its memory, which its firmware's module names.</param>
    /// <param name="bank">The prefix that names its memory in memory references, such as <c>keyboard</c>.</param>
    /// <param name="threadName">The name its thread shows.</param>
    internal Adam6801DebugProcessor(AdamDebugTarget host, IM6801View chip, Adam6801Area area, string bank, string threadName)
    {
        _host = host;
        _chip = chip;
        Area = area;
        ThreadName = threadName;
        _calls = new(this, m6801: true);
        Bank = new(
            bank,
            threadName,
            [area],
            [(0x0000, 0x10000)],
            PeekByte,
            chip.PokeRam,
            M6800Isa.M6801InstructionSet,
            InRam,
            ScopesAreas: true)
        {
            Regions =
            [
                new("Registers", 0x0000, 0x20, "io"),
                new("Internal RAM", 0x0080, 0x80, "ram")
            ]
        };

        chip.Stepped = Observe;
    }

    /// <inheritdoc/>
    public bool ScopesAreas => true;

    /// <inheritdoc/>
    public ulong Boundaries { get; private set; }

    /// <summary>
    ///  Gets the area that names the 6801's memory.
    /// </summary>
    internal Adam6801Area Area { get; }

    /// <summary>
    ///  Gets the 6801's memory as a bank of the Adam's, which memory references name.
    /// </summary>
    internal DebugMemoryBank Bank { get; }

    // Forgets the calls followed so far, after a reset.
    private void Forget()
    {
        _calls.Reset();
        _instruction = false;
        _interrupted.Clear();
    }

    // Whether the boundary the 6801 is at is one an interrupt was taken at, which its return has come back to. An
    // interrupt is forgotten once the stack has moved above it, or is back at it somewhere else: its handler went on
    // elsewhere, as one that rewrites its return address does.
    private bool Returned()
    {
        ushort pc = _chip.Registers.PC;
        ushort s = _chip.Registers.S;
        while (_interrupted.Count != 0
            && (_interrupted[^1].StackPointer < s || (_interrupted[^1].StackPointer == s && _interrupted[^1].ProgramCounter != pc)))
        {
            _interrupted.RemoveAt(_interrupted.Count - 1);
        }

        if (_interrupted.Count == 0 || _interrupted[^1] != (pc, s)) { return false; }
        _interrupted.RemoveAt(_interrupted.Count - 1);
        return true;
    }

    // After each E cycle: what the instruction running fetched and whether it is an interrupt's sequence, and at its
    // end what it did to the stack, as M6800Stepper follows a 6800 it steps itself.
    private void Observe()
    {
        // A reset leaves no calls; following starts again where the reset sequence ends.
        if (_chip.IsResetting)
        {
            Forget();
            return;
        }

        bool boundary = _chip.IsInstructionBoundary;
        if (_instruction)
        {
            bool fetched = _chip.LastCycle.IsOpcodeFetch;
            if (fetched && !_fetched) { _opcode = (byte)_chip.LastCycle.Value; }
            _fetched |= fetched;
            _interrupt |= _chip.IsTakingInterrupt;
            if (!boundary) { return; }
            _instruction = false;

            // A cycle spent waiting in WAI does nothing to follow.
            if (!(_fromWait && _chip.IsWaiting) && (_fetched || _interrupt || _fromWait))
            {
                _calls.Complete(
                    M6800Frames.Of(_before),
                    M6800Frames.Of(_chip.Registers),
                    _fromWait,
                    _interrupt,
                    _fetched ? _opcode : null);
            }

            // An interrupt taken at a boundary, not out of WAI's wait, comes back to that boundary when it returns.
            if (_interrupt && !_fromWait)
            {
                if (_interrupted.Count == InterruptsKept) { _interrupted.RemoveAt(0); }
                _interrupted.Add((_before.PC, _before.S));
            }
        }

        if (boundary)
        {
            if (!_chip.IsWaiting && !Returned()) { Boundaries++; }
            _before = _chip.Registers;
            _instruction = true;
            _fromWait = _chip.IsWaiting;
            _fetched = false;
            _interrupt = false;
        }
    }

    /// <inheritdoc/>
    public override string ThreadName { get; }

    /// <inheritdoc/>
    public override string Cpu => M6800Isa.M6801Name;

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6800Isa.M6801InstructionSet;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _chip.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6800Frames.Of(_chip.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _chip.Registers.S;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _chip.Registers.PC;
        set
        {
            M6800Registers registers = _chip.Registers;
            registers.PC = (ushort)value;
            _chip.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _chip.IsInstructionBoundary;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _chip.IsTakingInterrupt;

    /// <inheritdoc/>
    public override bool IsIdle => _chip.IsWaiting;

    /// <inheritdoc/>
    public override bool IsWaiting => _chip.IsWaiting;

    /// <inheritdoc/>
    public override bool InInstruction => !_chip.IsInstructionBoundary;

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "B", "X"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("internal RAM", 0x0080, 0x80);

    /// <inheritdoc/>
    public override byte Peek(uint address) => _chip.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => Area;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One E cycle of this 6801: the Adam's Z80 cycles until the 6801 has run its next one.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        ulong before = _chip.CycleCount;

        // The 6801s run an E cycle every few Z80 cycles, even in reset; the bound only guards against a machine that
        // stops stepping its 6801s.
        for (int count = 0; count < 64 && _chip.CycleCount == before; count++) { _host.Processor.StepCycle(); }
        return _chip.CycleCount != before && _chip.LastCycle.IsOpcodeFetch;
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) => M6800CallStack.CallAt(this, (ushort)address, m6801: true);

    /// <inheritdoc/>
    public override string? Trap(uint address) =>
        Peek(address) == M6800CallStack.SwiOpcode ? $"SWI at ${address:X4}." : null;

    /// <inheritdoc/>
    public override void Poke(uint address, byte value)
    {
        if (!_chip.PokeRam((ushort)address, value))
        {
            throw new ArgumentException($"${address:X4} is not the 6801's internal RAM.", nameof(address));
        }
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => InRam((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The register block at <c>$00-$1F</c> is I/O (in some modes a few of its addresses reach the external bus
    ///   instead) and the internal RAM is RAM; the view doesn't tell the firmware ROM from what the external bus
    ///   answers, so the rest is <c>none</c>.
    ///  </para>
    /// </remarks>
    public override string KindAt(uint address) =>
        InRam((ushort)address) ? "ram" : address < 0x20 ? "io" : "none";

    // Whether the internal RAM answers at an address now: writing back the byte it holds changes nothing.
    private bool InRam(ushort address) => _chip.PokeRam(address, _chip.Peek(address));

    private byte? PeekByte(ushort address) => _chip.Peek(address);

    /// <inheritdoc/>
    public override IAddressSpace Memory => Bank;
}
