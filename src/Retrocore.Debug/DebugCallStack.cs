// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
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
/// </remarks>
internal sealed class DebugCallStack : IDebugCallStack
{
    private readonly Func<int> _currentStack;
    private readonly Func<int, byte, byte> _readStack;
    private readonly List<(ProcessorRegisters Caller, ushort Return, byte Stack, int Depth, bool Interrupt, int Page, bool Visible, ulong Identity)> _calls = [];
    private ulong _nextIdentity;
    private ProcessorRegisters _beforeInstruction;
    private ProcessorRegisters? _beforeInterrupt;
    private byte _opcode;
    private bool _instruction;
    private int _page;
    private int _interruptWrites;
    private int _depth;
    private int _visibleCalls;
    private bool _indexFromStack;
    private int _indexDepth;
    private int _indexPage;
    private bool _accumulatorFromStack;
    private int _accumulatorDepth;
    private int _accumulatorPage;
    private Dictionary<(int Page, byte Slot), (byte Value, int Depth, int BasePage)>? _savedStackBases;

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
    {
        _currentStack = currentStack;
        _readStack = readStack;
    }

    /// <inheritdoc/>
    public ulong ResetCount { get; private set; }

    /// <inheritdoc/>
    public void Reset()
    {
        ResetCount++;
        _calls.Clear();
        _instruction = false;
        _beforeInterrupt = null;
        _interruptWrites = 0;
        _depth = 0;
        _visibleCalls = 0;
        _indexFromStack = false;
        _accumulatorFromStack = false;
        _savedStackBases?.Clear();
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
            Push(interrupted, after.StackPointer, interrupted.ProgramCounter, interrupt: true);
        }
        else
        {
            Reset();
        }

        _beforeInterrupt = null;
        Prune();
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        Prune();
        DebugFrame[] frames = new DebugFrame[_visibleCalls + 1];
        frames[0] = current;
        int next = 1;
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            if (_calls[i].Visible) { frames[next++] = M6502Frames.Of(_calls[i].Caller); }
        }

        return frames;
    }

    /// <inheritdoc/>
    public int Depth()
    {
        Prune();
        return _visibleCalls;
    }

    /// <inheritdoc/>
    public (ushort Address, int StackPointer)? ReturnTarget() =>
        TrackedReturnTarget() is { } target ? (target.Address, target.StackPointer) : null;

    /// <inheritdoc/>
    public (ushort Address, int StackPointer, ulong Identity)? TrackedReturnTarget()
    {
        Prune();
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            if (_calls[i].Visible) { return (_calls[i].Return, _calls[i].Caller.StackPointer, _calls[i].Identity); }
        }

        return null;
    }

    /// <inheritdoc/>
    public bool HasReturnTarget(ulong identity)
    {
        Prune();
        foreach (var call in _calls)
        {
            if (call.Identity == identity) { return true; }
        }

        return false;
    }

    private void CompleteInstruction(ProcessorRegisters after)
    {
        SaveStackBase(after);
        switch (_opcode)
        {
            case 0x20:
                if (after.StackPointer == (byte)(_beforeInstruction.StackPointer - 2))
                {
                    Push(
                        _beforeInstruction,
                        after.StackPointer,
                        (ushort)(_beforeInstruction.ProgramCounter + 3),
                        interrupt: false);
                }

                break;
            case 0x00:
                Push(
                    _beforeInstruction,
                    after.StackPointer,
                    (ushort)(_beforeInstruction.ProgramCounter + 2),
                    interrupt: true);

                break;
            case 0x48:
            case 0x08:
            case 0xDA when after.StackPointer == (byte)(_beforeInstruction.StackPointer - 1):
            case 0x5A when after.StackPointer == (byte)(_beforeInstruction.StackPointer - 1):
                _depth++;
                break;
            case 0x68:
            case 0x28:
            case 0xFA when after.StackPointer == (byte)(_beforeInstruction.StackPointer + 1):
            case 0x7A when after.StackPointer == (byte)(_beforeInstruction.StackPointer + 1):
                _depth = Math.Max(_depth - 1, 0);
                break;
            case 0x60: _depth = Math.Max(_depth - 2, 0);
                break;
            case 0x40: _depth = Math.Max(_depth - 3, 0);
                break;
            case 0x9A when after.StackPointer != _beforeInstruction.StackPointer:
                if (!MoveStack(after.StackPointer)) { Reset(); }
                break;
        }

        if (_opcode == 0x8A)
        {
            _accumulatorFromStack = _indexFromStack;
            _accumulatorDepth = _indexDepth;
            _accumulatorPage = _indexPage;
        }
        else if (_accumulatorFromStack
            && (_opcode is 0x61 or 0x65 or 0x69 or 0x6D or 0x71 or 0x72 or 0x75 or 0x79 or 0x7D
                || _opcode is 0xE1 or 0xE5 or 0xE9 or 0xEB or 0xED or 0xF1 or 0xF2 or 0xF5 or 0xF9 or 0xFD
                || _opcode is 0x1A or 0x3A))
        {
            int change = unchecked((sbyte)(after.Accumulator - _beforeInstruction.Accumulator));
            int depth = _accumulatorDepth - change;
            bool subtraction = _opcode is 0xE1 or 0xE5 or 0xE9 or 0xEB or 0xED or 0xF1 or 0xF2 or 0xF5 or 0xF9 or 0xFD;
            bool ambiguous = _opcode is not (0x1A or 0x3A) && (subtraction ? change > 0 : change < 0);
            // The byte result has two possible depths; prefer the one within the current call's stack page.
            int alternative = depth + (change < 0 ? -256 : 256);
            if (ambiguous && !WithinTopCall(depth) && WithinTopCall(alternative)) { depth = alternative; }
            _accumulatorDepth = depth;
        }
        else if (after.Accumulator != _beforeInstruction.Accumulator)
        {
            _accumulatorFromStack = false;
        }

        switch (_opcode)
        {
            case 0xBA:
                _indexFromStack = true;
                _indexDepth = _depth;
                _indexPage = _currentStack();
                break;
            case 0xCA when _indexFromStack:
                _indexDepth++;
                break;
            case 0xE8 when _indexFromStack:
                _indexDepth--;
                break;
            case 0xAA when _accumulatorFromStack:
                _indexFromStack = true;
                _indexDepth = _accumulatorDepth;
                _indexPage = _accumulatorPage;
                break;
            default:
                if (after.X != _beforeInstruction.X) { _indexFromStack = false; }
                break;
        }

        RestoreStackBase(after);
    }

    private void SaveStackBase(ProcessorRegisters after)
    {
        if (after.StackPointer != (byte)(_beforeInstruction.StackPointer - 1)
            || _opcode is not (0x48 or 0x08 or 0xDA or 0x5A))
        {
            return;
        }

        (int Page, byte Slot) slot = (_page, _beforeInstruction.StackPointer);
        _savedStackBases?.Remove(slot);
        bool accumulator = _opcode == 0x48 && _accumulatorFromStack;
        bool index = _opcode == 0xDA && _indexFromStack;
        if (!accumulator && !index) { return; }
        byte value = accumulator ? _beforeInstruction.Accumulator : _beforeInstruction.X;
        if (_readStack(slot.Page, slot.Slot) != value) { return; }
        int depth = accumulator ? _accumulatorDepth : _indexDepth;
        int page = accumulator ? _accumulatorPage : _indexPage;
        (_savedStackBases ??= [])[slot] = (value, depth, page);
    }

    private void RestoreStackBase(ProcessorRegisters after)
    {
        if (after.StackPointer != (byte)(_beforeInstruction.StackPointer + 1)
            || _opcode is not (0x68 or 0x28 or 0xFA or 0x7A)
            || _savedStackBases is not { } saved
            || !saved.Remove((_page, after.StackPointer), out var value))
        {
            return;
        }

        if (_opcode == 0x68 && after.Accumulator == value.Value)
        {
            _accumulatorFromStack = true;
            _accumulatorDepth = value.Depth;
            _accumulatorPage = value.BasePage;
        }
        else if (_opcode == 0xFA && after.X == value.Value)
        {
            _indexFromStack = true;
            _indexDepth = value.Depth;
            _indexPage = value.BasePage;
        }
    }

    private bool WithinTopCall(int depth)
    {
        if (_calls.Count == 0) { return false; }
        var call = _calls[^1];
        return call.Page == _accumulatorPage && depth >= call.Depth && depth - call.Depth < 256;
    }

    private bool MoveStack(byte after)
    {
        if (_calls.Count == 0) { return false; }
        bool derived = _indexFromStack && _indexPage == _currentStack();
        int depth = derived
            ? _indexDepth
            : _depth - ((after - _beforeInstruction.StackPointer) & 0xFF);

        if (depth < 0 || (byte)(_beforeInstruction.StackPointer - (depth - _depth)) != after) { return false; }
        if (depth > _depth)
        {
            var top = _calls[^1];
            if (!derived
                || top.Page != _currentStack()
                || depth - top.Depth >= 256
                || (top.Visible && !ContainsReturn(top.Page, top.Stack, top.Interrupt, top.Return)))
            {
                return false;
            }

            _depth = depth;
            return true;
        }

        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            var call = _calls[index];
            if (call.Depth > depth
                || call.Page != _currentStack()
                || (call.Visible && !ContainsReturn(call.Page, call.Stack, call.Interrupt, call.Return)))
            {
                continue;
            }

            if (index != _calls.Count - 1) { ResetCount++; }
            _depth = depth;
            return true;
        }

        return false;
    }

    private void Push(ProcessorRegisters caller, byte stack, ushort returnAddress, bool interrupt)
    {
        _depth += interrupt ? 3 : 2;
        _calls.Add((caller, returnAddress, stack, _depth, interrupt, _page, true, _nextIdentity++));
        _visibleCalls++;
    }

    private void Prune()
    {
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            ref var call = ref CollectionsMarshal.AsSpan(_calls)[i];

            // A call deeper than the stack has returned; reading the stack, which has no side effects, waits for one
            // that may still be there.
            bool overwritten = _depth - call.Depth >= 256;
            bool returned = call.Depth > _depth || overwritten;
            if (returned)
            {
                if (overwritten) { ResetCount++; }
                if (call.Visible) { _visibleCalls--; }
                _calls.RemoveAt(i);
            }
            else if (call.Visible && !ContainsReturn(call.Page, call.Stack, call.Interrupt, call.Return))
            {
                // Hide a rewritten caller, retaining its stack bounds until that frame unwinds.
                call.Visible = false;
                _visibleCalls--;
            }
        }
    }

    private bool ContainsReturn(int page, byte stack, bool interrupt, ushort address)
    {
        int offset = interrupt ? 2 : 1;
        byte low = _readStack(page, (byte)(stack + offset));
        byte high = _readStack(page, (byte)(stack + offset + 1));
        ushort stored = (ushort)(low | (high << 8));
        return stored == (interrupt ? address : (ushort)(address - 1));
    }
}
