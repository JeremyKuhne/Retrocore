// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Debug;

/// <summary>
///  Tracks observed subroutine and interrupt entry on a 6502, rather than guessing callers from arbitrary stack bytes.
/// </summary>
/// <remarks>
///  <para>
///   A machine can have more than one stack page, as the IIe's auxiliary zero page or the Apple III's movable stack.
///   The machine names the stack in use when a call is made, and reads that stack's bytes when the call is checked.
///  </para>
///  <para>
///   A call ends as <see cref="CallFrames"/> states: once instructions other than <c>TXS</c> move S past its return
///   address (<c>RTS</c>, <c>RTI</c>, or <c>PLA</c>s enough to pop it; a handler's <c>PLA</c> of the P under an
///   interrupt's return address ends nothing), or, while suspended, its return address is overwritten. <c>TXS</c> loads
///   S, which ends no call: frames above the new S are suspended. A push or pull that wraps S past the page's end
///   overflows the stack, which forgets the calls on it.
///  </para>
/// </remarks>
internal sealed class DebugCallStack : FrameTracker
{
    private readonly Func<int> _currentStack;
    private readonly Func<int, byte, byte> _readStack;
    private ProcessorRegisters _beforeInstruction;
    private ProcessorRegisters? _beforeInterrupt;
    private byte _opcode;
    private bool _instruction;
    private int _page;
    private int _interruptWrites;

    /// <summary>
    ///  Creates the tracker for an Apple II: the stack is main or auxiliary page one.
    /// </summary>
    /// <param name="bus">The machine's memory, whose stack page holds the return addresses.</param>
    internal DebugCallStack(Apple2Bus bus)
        : this(
            () => (bus.Switches & Apple2Switches.AltZeroPage) != 0 ? 1 : 0,
            (page, offset) => (page == 1 ? bus.AuxiliaryMemory : bus.MainMemory)[0x100 | offset])
    {
    }

    /// <summary>
    ///  Creates the tracker for a machine whose stack page is plain RAM.
    /// </summary>
    /// <param name="peek">Reads memory without side effects.</param>
    internal DebugCallStack(Func<ushort, byte> peek)
        : this(() => 0, (_, offset) => peek((ushort)(0x100 | offset)))
    {
    }

    /// <summary>
    ///  Creates the tracker for a machine that says which stack is in use and reads it.
    /// </summary>
    /// <param name="currentStack">Names the stack in use, as the machine numbers its stacks.</param>
    /// <param name="readStack">Reads a byte of a stack: the stack's number, then the byte's offset in the page.</param>
    internal DebugCallStack(Func<int> currentStack, Func<int, byte, byte> readStack)
        : base(pageStack: true)
    {
        _currentStack = currentStack;
        _readStack = readStack;
    }

    /// <inheritdoc/>
    protected override int CurrentStack => _currentStack();

    /// <inheritdoc/>
    public override void Reset()
    {
        base.Reset();
        _instruction = false;
        _beforeInterrupt = null;
        _interruptWrites = 0;
    }

    /// <summary>
    ///  Observes a completed CPU cycle and the register state on either side of it.
    /// </summary>
    /// <param name="cycle">The completed cycle.</param>
    /// <param name="before">Registers before the cycle.</param>
    /// <param name="after">Registers after the cycle.</param>
    /// <param name="wasBoundary">Whether the CPU was at an instruction boundary before the cycle.</param>
    /// <param name="isBoundary">Whether the CPU completed a sequence during this cycle.</param>
    internal void Observe(
        ProcessorCycle cycle,
        ProcessorRegisters before,
        ProcessorRegisters after,
        bool wasBoundary,
        bool isBoundary)
    {
        if (cycle.IsStalled) { return; }
        if (cycle.IsOpcodeFetch)
        {
            _beforeInstruction = before;
            _opcode = cycle.Value;
            _instruction = true;
            _page = _currentStack();
        }
        else if (!_instruction && wasBoundary && cycle.Operation == BusOperation.Read)
        {
            _beforeInterrupt = before;
            _interruptWrites = 0;
            _page = _currentStack();
        }

        if (!_instruction
            && _beforeInterrupt is not null
            && cycle.Operation == BusOperation.Write
            && cycle.Address is >= 0x100 and <= 0x1FF)
        {
            _interruptWrites++;
        }

        if (!isBoundary) { return; }
        if (_instruction)
        {
            CompleteInstruction(after);
            _instruction = false;
        }
        else if (_beforeInterrupt is { } interrupted
            && _interruptWrites == 3
            && after.StackPointer == (byte)(interrupted.StackPointer - 3))
        {
            Moved(interrupted.StackPointer, after.StackPointer, load: false);
            Calls.Push(
                M6502Frames.Of(interrupted),
                interrupted.ProgramCounter,
                after.StackPointer,
                after.StackPointer + 3, // past $FF on a stack this push wraps, which Moved forgets
                _page,
                after.StackPointer,
                interrupt: true);
        }
        else
        {
            Reset();
        }

        _beforeInterrupt = null;
    }

    private void CompleteInstruction(ProcessorRegisters after)
    {
        Moved(_beforeInstruction.StackPointer, after.StackPointer, load: _opcode == 0x9A);
        switch (_opcode)
        {
            case 0x20 when after.StackPointer == (byte)(_beforeInstruction.StackPointer - 2):
                Calls.Push(
                    M6502Frames.Of(_beforeInstruction),
                    (ushort)(_beforeInstruction.ProgramCounter + 3),
                    after.StackPointer,
                    after.StackPointer + 2,
                    _page,
                    after.StackPointer,
                    interrupt: false);

                break;
            case 0x00:
                Calls.Push(
                    M6502Frames.Of(_beforeInstruction),
                    (ushort)(_beforeInstruction.ProgramCounter + 2),
                    after.StackPointer,
                    after.StackPointer + 3,
                    _page,
                    after.StackPointer,
                    interrupt: true);

                break;
        }
    }

    // Follows a move of S. One other than TXS moves by a few bytes, so one that crosses the page's end has wrapped,
    // overflowing the stack and leaving its calls' frames meaningless.
    private void Moved(byte before, byte after, bool load)
    {
        if (!load)
        {
            int moved = before + (sbyte)(byte)(after - before);
            if (moved is < 0 or > 0xFF) { Calls.Forget(_page); }
        }

        Calls.Moved(before, after, _page, load);
        StackPointer = after;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A JSR stacks its return address less one, an interrupt or BRK stacks P below its return address.
    ///  </para>
    /// </remarks>
    protected override bool Intact(CallFrame frame)
    {
        int offset = frame.Interrupt ? 2 : 1;
        ushort stored = (ushort)(_readStack(frame.Stack, (byte)(frame.Slot + offset))
                | (_readStack(frame.Stack, (byte)(frame.Slot + offset + 1)) << 8));

        return stored == (frame.Interrupt ? frame.Return : (ushort)(frame.Return - 1));
    }
}
