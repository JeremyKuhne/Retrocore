// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  The 8080's and 8085's calls and interrupts, found by watching the stack fall by two as each instruction ends, and
///  pruned when their return address leaves the stack.
/// </summary>
/// <remarks>
///  <para>
///   A call is <c>CALL</c>, a conditional call, <c>RST</c>, the 8080's undocumented <c>CALL</c> aliases or the 8085's
///   <c>RSTV</c>, when the word pushed is the address after it. An interrupt, which the target reports, pushes the
///   address of the instruction it comes before; the opcode there did not run, so it is not judged. A device-supplied
///   opcode does run, and its register effects are followed. <c>PUSH</c> also lowers SP by two and is neither.
///   <c>LXI SP</c> and <c>SPHL</c> forget the calls when they change SP to a different stack, but retain tracked
///   frames when they restore space pushed below them.
///  </para>
/// </remarks>
internal sealed class I8080CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;

    private readonly IDebugMemory _memory;
    private readonly bool _is8085;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, bool Interrupt, bool Visible, ulong Identity)> _calls = [];
    private ulong _nextIdentity;
    private int _stack = -1;
    private int _visibleCalls;
    private bool _hlFromStack;
    private bool _deFromStack;
    private Dictionary<ushort, ushort>? _savedStackBases;

    /// <summary>
    ///  Tracks the calls of a CPU.
    /// </summary>
    /// <param name="memory">The memory the stack is in.</param>
    /// <param name="is8085">Whether the CPU is the 8085, whose undocumented opcodes differ from the 8080's.</param>
    internal I8080CallStack(IDebugMemory memory, bool is8085)
    {
        _memory = memory;
        _is8085 = is8085;
    }

    /// <inheritdoc/>
    public ulong ResetCount { get; private set; }

    /// <inheritdoc/>
    public void Reset()
    {
        ResetCount++;
        _calls.Clear();
        _stack = -1;
        _visibleCalls = 0;
        _hlFromStack = false;
        _deFromStack = false;
        _savedStackBases?.Clear();
    }

    /// <summary>
    ///  Records what an instruction did to the stack, given the frames before and after it.
    /// </summary>
    /// <param name="before">The registers as the instruction started.</param>
    /// <param name="after">The registers as it ended.</param>
    /// <param name="fetchedOpcode">
    ///  The opcode fetched, or <see langword="null"/> for a vector that pushes without a fetch.
    /// </param>
    /// <param name="interrupt">
    ///  Whether it was an interrupt response, such as an acknowledged <c>RST</c>, rather than the instruction at PC.
    /// </param>
    internal void Complete(in DebugFrame before, in DebugFrame after, byte? fetchedOpcode, bool interrupt)
    {
        _stack = after.StackPointer;
        ushort pc = before.ProgramCounter;
        bool pushed = ((before.StackPointer - after.StackPointer) & 0xFFFF) == 2;
        if (interrupt && pushed)
        {
            int length = fetchedOpcode is byte supplied ? CallLength(supplied, _is8085) : 1;
            ushort returned = (ushort)(pc + length - 1);
            if (length != 0 && Word(after.StackPointer) == returned)
            {
                Push(before, returned, after.StackPointer, interrupt: true);
            }
        }

        if (fetchedOpcode is not byte opcode)
        {
            if (!interrupt)
            {
                throw new ArgumentException("Only a vector response can complete without an opcode.", nameof(fetchedOpcode));
            }

            Prune();
            return;
        }

        if (opcode is 0xD5 or 0xE5 && pushed)
        {
            ushort slot = (ushort)after.StackPointer;
            _savedStackBases?.Remove(slot);
            bool fromStack = opcode == 0xD5 ? _deFromStack : _hlFromStack;
            ushort value = opcode == 0xD5 ? before[9] : before[10];
            if (fromStack && Word(slot) == value) { (_savedStackBases ??= [])[slot] = value; }
        }

        if (opcode == 0xEB)
        {
            (_hlFromStack, _deFromStack) = (_deFromStack, _hlFromStack);
        }
        else if (opcode == 0xE3 && before.StackPointer == after.StackPointer)
        {
            ushort slot = (ushort)before.StackPointer;
            bool restoredExchange = _savedStackBases is { } exchanged
                && exchanged.Remove(slot, out ushort savedValue)
                && savedValue == after[10];

            if (_hlFromStack && Word(slot) == before[10]) { (_savedStackBases ??= [])[slot] = before[10]; }
            _hlFromStack = restoredExchange;
        }
        else
        {
            if (opcode == 0x39) { _hlFromStack = true; }
            else if (before[10] != after[10] && opcode is not (0x09 or 0x19 or 0x23 or 0x2B)) { _hlFromStack = false; }
            if (_is8085 && opcode is 0x28 or 0x38) { _deFromStack = opcode == 0x38 || _hlFromStack; }
            else if (before[9] != after[9] && opcode is not (0x13 or 0x1B)) { _deFromStack = false; }
        }

        if (opcode is 0xD1 or 0xE1
            && ((after.StackPointer - before.StackPointer) & 0xFFFF) == 2
            && _savedStackBases is { } saved
            && saved.Remove((ushort)before.StackPointer, out ushort restored))
        {
            if (opcode == 0xD1 && restored == after[9]) { _deFromStack = true; }
            if (opcode == 0xE1 && restored == after[10]) { _hlFromStack = true; }
        }

        // LXI SP,nn and SPHL can move to another stack.
        if (before.StackPointer != after.StackPointer && opcode is 0x31 or 0xF9)
        {
            bool allocated = opcode == 0xF9 && _hlFromStack && Allocates(before.StackPointer, after.StackPointer);
            if (!Restores(before.StackPointer, after.StackPointer) && !allocated)
            {
                Reset();
                _stack = after.StackPointer;
            }

            Prune();
            return;
        }

        if (!interrupt && pushed)
        {
            ushort stored = Word(after.StackPointer);
            int length = CallLength(opcode, _is8085);
            if (length != 0 && stored == (ushort)(pc + length))
            {
                Push(before, stored, after.StackPointer, interrupt: false);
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
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            if (_calls[i].Visible) { frames[next++] = _calls[i].Caller; }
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

    /// <summary>
    ///  Gets the length of a call instruction, or 0 for another: 3 for <c>CALL</c>, the conditional calls and the
    ///  8080's undocumented <c>CALL</c>s at $DD, $ED and $FD; 1 for <c>RST</c> and the 8085's <c>RSTV</c>.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <param name="is8085">Whether the CPU is the 8085, where $DD, $ED and $FD are not calls and $CB is RSTV.</param>
    /// <returns>The length.</returns>
    internal static int CallLength(byte opcode, bool is8085) => opcode switch
    {
        0xCD or 0xC4 or 0xCC or 0xD4 or 0xDC or 0xE4 or 0xEC or 0xF4 or 0xFC => 3,
        0xDD or 0xED or 0xFD => is8085 ? 0 : 3,
        0xCB => is8085 ? 1 : 0,
        _ when (opcode & 0xC7) == 0xC7 => 1,
        _ => 0
    };

    private bool Restores(int before, int after)
    {
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            var call = _calls[index];
            if (!DebugStack.MovesToward(before, after, call.Stack, 0xFFFF)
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

    private bool Allocates(int before, int after)
    {
        if (_calls.Count == 0) { return false; }
        var call = _calls[^1];
        return DebugStack.Allocates(before, after, call.Stack, 0xFFFF)
            && (!call.Visible || Word(call.Stack) == call.Return);
    }

    private void Push(in DebugFrame caller, ushort returnAddress, int stack, bool interrupt)
    {
        if (_calls.Count == MaximumCalls)
        {
            ResetCount++;
            if (_calls[0].Visible) { _visibleCalls--; }
            _calls.RemoveAt(0);
        }

        _calls.Add((caller, returnAddress, stack, interrupt, true, _nextIdentity++));
        _visibleCalls++;
    }

    private void Prune()
    {
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            var call = _calls[i];

            // A stack pointer above the call's slot has unwound past it; one far below is another stack.
            bool unwound = _stack >= 0 && ((call.Stack - _stack) & 0xFFFF) > 0x8000;
            if (unwound)
            {
                if (call.Visible) { _visibleCalls--; }
                _calls.RemoveAt(i);
            }
            else if (call.Visible && Word(call.Stack) != call.Return)
            {
                // Hide a rewritten caller, retaining its stack bounds until that frame unwinds.
                call.Visible = false;
                _calls[i] = call;
                _visibleCalls--;
            }
        }
    }

    private ushort Word(int address) => (ushort)(_memory.Peek((ushort)address) | (_memory.Peek((ushort)(address + 1)) << 8));
}
