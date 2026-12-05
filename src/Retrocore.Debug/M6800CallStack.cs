// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  Tracks MC6800 calls on the S stack: <c>JSR</c>, <c>BSR</c>, <c>SWI</c> and interrupts.
/// </summary>
internal sealed class M6800CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;
    private const int RegisterS = 3;
    private const int RegisterPc = 5;
    private readonly IDebugMemory _memory;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, int Base, bool Visible, ushort? SavedIndex)> _calls = [];
    private int _stack = -1;
    private int _visibleCalls;
    private bool _xFromStack;
    private Dictionary<ushort, ushort>? _savedIndices;

    /// <summary>
    ///  Creates the stack over a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    internal M6800CallStack(IDebugMemory memory) => _memory = memory;

    /// <inheritdoc/>
    public ulong ResetCount { get; private set; }

    /// <inheritdoc/>
    public void Reset()
    {
        ResetCount++;
        _calls.Clear();
        _stack = -1;
        _visibleCalls = 0;
        _xFromStack = false;
        _savedIndices?.Clear();
    }

    /// <summary>
    ///  Records what a call, software interrupt or hardware interrupt did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="opcode">The fetched opcode, or null when no opcode was fetched.</param>
    /// <param name="interrupt">Whether an interrupt response ran rather than an instruction.</param>
    /// <param name="waiting">Whether the response began while WAI was waiting.</param>
    /// <param name="cycle">The instruction's final bus cycle.</param>
    internal void Complete(
        in DebugFrame before, in DebugFrame after, byte? opcode, bool interrupt, bool waiting, ProcessorCycle cycle)
    {
        _stack = after.StackPointer;
        ushort pc = before.ProgramCounter;
        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        if (interrupt)
        {
            ushort stored = Word(after.StackPointer + 6);
            if (waiting && lowered == 0 && stored == pc)
            {
                // WAI already stacked the return PC and registers before the interrupt arrived.
                DebugFrame caller = before;
                caller.ProgramCounter = (ushort)(pc - 1);
                caller.StackPointer = (before.StackPointer + 7) & 0xFFFF;
                caller[RegisterS] = (ushort)caller.StackPointer;
                caller[RegisterPc] = caller.ProgramCounter;
                Push(caller, stored, after.StackPointer + 6, after.StackPointer, _xFromStack ? before[2] : null);
            }
            else if (!waiting && lowered == 7 && stored == pc)
            {
                Push(before, stored, after.StackPointer + 6, after.StackPointer, _xFromStack ? before[2] : null);
            }

            Prune();
            return;
        }

        if (opcode == 0x30) { _xFromStack = true; }
        else if (before[2] != after[2] && opcode is not (0x08 or 0x09)) { _xFromStack = false; }
        TrackSavedIndex(after, opcode, cycle);
        if (opcode == 0x3B && ((after.StackPointer - before.StackPointer) & 0xFFFF) == 7)
        {
            _xFromStack = _calls.Count != 0
                && _calls[^1].Base == before.StackPointer
                && _calls[^1].SavedIndex is { } saved
                && saved == after[2];
        }

        if (before.StackPointer != after.StackPointer
            && opcode is 0x8E or 0x9E or 0xAE or 0xBE or 0x35)
        {
            bool allocated = opcode == 0x35 && _xFromStack && Allocates(before.StackPointer, after.StackPointer);
            if (!Restores(before.StackPointer, after.StackPointer) && !allocated)
            {
                Reset();
                _stack = after.StackPointer;
            }

            Prune();
            return;
        }

        int callLength = opcode switch
        {
            0x8D or 0xAD => 2,
            0xBD => 3,
            _ => 0
        };

        if (lowered == 2 && callLength != 0)
        {
            ushort stored = Word(after.StackPointer + 1);
            if (stored == (ushort)(pc + callLength))
            {
                Push(before, stored, after.StackPointer + 1, after.StackPointer);
            }
        }
        else if (lowered == 7 && opcode == 0x3F)
        {
            ushort stored = Word(after.StackPointer + 6);
            if (stored == (ushort)(pc + 1))
            {
                Push(before, stored, after.StackPointer + 6, after.StackPointer, _xFromStack ? before[2] : null);
            }
        }

        Prune();
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        Prune();
        DebugFrame[] frames = new DebugFrame[_visibleCalls + 1];
        frames[0] = current;
        int next = 1;
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            if (_calls[index].Visible) { frames[next++] = _calls[index].Caller; }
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
    public (ushort Address, int StackPointer)? ReturnTarget()
    {
        Prune();
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            if (_calls[index].Visible) { return (_calls[index].Return, _calls[index].Caller.StackPointer); }
        }

        return null;
    }

    /// <summary>
    ///  Tests whether a previously observed caller's frame bounds are still tracked.
    /// </summary>
    /// <param name="address">The original return address.</param>
    /// <param name="stackPointer">The caller's stack pointer.</param>
    /// <returns>Whether the frame is still tracked.</returns>
    public bool HasReturnTarget(ushort address, int stackPointer)
    {
        Prune();
        foreach (var call in _calls)
        {
            if (call.Return == address && call.Caller.StackPointer == stackPointer) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Gets the target and length of an MC6800 call instruction.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="index">The MC6800's X register, used by an indexed JSR.</param>
    /// <returns>The target and length, or null when the instruction is not a call.</returns>
    internal static (ushort Target, int Length)? CallAt(IDebugMemory memory, ushort address, ushort index)
    {
        byte opcode = memory.Peek(address);
        byte operand = memory.Peek((ushort)(address + 1));
        return opcode switch
        {
            0x8D => ((ushort)(address + 2 + (sbyte)operand), 2),
            0xAD => ((ushort)(index + operand), 2),
            0xBD => ((ushort)((operand << 8) | memory.Peek((ushort)(address + 2))), 3),
            0x3F => (0xFFFA, 1),
            _ => null
        };
    }

    private bool Restores(int before, int after)
    {
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            var call = _calls[index];
            if (!DebugStack.MovesToward(before, after, call.Base, 0xFFFF)
                || (call.Visible && Word(call.Stack) != call.Return))
            {
                continue;
            }

            if (index != _calls.Count - 1)
            {
                for (int removed = _calls.Count - 1; removed > index; removed--)
                {
                    if (_calls[removed].Visible) { _visibleCalls--; }
                    _calls.RemoveAt(removed);
                }

                ResetCount++;
            }

            return true;
        }

        return false;
    }

    private void TrackSavedIndex(in DebugFrame after, byte? opcode, ProcessorCycle cycle)
    {
        bool store = opcode is 0xDF or 0xEF or 0xFF;
        bool load = opcode is 0xDE or 0xEE or 0xFE;
        if (!(store && cycle.Operation == BusOperation.Write || load && cycle.Operation == BusOperation.Read))
        {
            return;
        }

        ushort slot = (ushort)(cycle.Address - 1);
        if (store)
        {
            _savedIndices?.Remove(slot);
            if (_xFromStack && Word(slot) == after[2]) { (_savedIndices ??= [])[slot] = after[2]; }
        }
        else if (_savedIndices is { } saved && saved.TryGetValue(slot, out ushort value) && after[2] == value)
        {
            _xFromStack = true;
        }
    }

    private bool Allocates(int before, int after)
    {
        if (_calls.Count == 0) { return false; }
        var call = _calls[^1];
        return DebugStack.Allocates(before, after, call.Base, 0xFFFF)
            && (!call.Visible || Word(call.Stack) == call.Return);
    }

    private void Push(in DebugFrame caller, ushort returnAddress, int stack, int stackBase, ushort? savedIndex = null)
    {
        if (_calls.Count == MaximumCalls)
        {
            if (_calls[0].Visible) { _visibleCalls--; }
            _calls.RemoveAt(0);
        }

        _calls.Add((caller, returnAddress, stack, stackBase, true, savedIndex));
        _visibleCalls++;
    }

    private void Prune()
    {
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            var call = _calls[index];
            bool unwound = _stack >= 0 && ((call.Stack - _stack) & 0xFFFF) > 0x8000;
            if (unwound)
            {
                if (call.Visible) { _visibleCalls--; }
                _calls.RemoveAt(index);
            }
            else if (call.Visible && Word(call.Stack) != call.Return)
            {
                // Hide a rewritten caller, retaining its stack bounds until that frame unwinds.
                call.Visible = false;
                _calls[index] = call;
                _visibleCalls--;
            }
        }
    }

    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
