// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;

namespace Retrocore.Debug;

/// <summary>
///  Follows a Z80's calls and interrupts from the registers on either side of each instruction.
/// </summary>
/// <remarks>
///  <para>
///   A <c>CALL</c>, a taken conditional call or an <c>RST</c> pushes its return address; an interrupt or NMI
///   pushes the address of the instruction it interrupted. A call stays in progress while the stack has not
///   unwound past it and its return address is still where the call put it, so a <c>RET</c>, a routine that
///   drops its return address, or one that returns elsewhere (as BASIC's <c>RST $08</c> skips its inline byte)
///   hides it. Loading SP starts over unless it restores space pushed below a tracked frame.
///  </para>
/// </remarks>
internal sealed class Z80CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;

    private readonly IDebugMemory _memory;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, bool Interrupt, bool Visible, ulong Identity)> _calls = [];
    private ulong _nextIdentity;
    private int _stack = -1;
    private int _visibleCalls;
    private bool _hlFromStack;
    private bool _deFromStack;
    private bool _alternateHlFromStack;
    private bool _alternateDeFromStack;
    private bool _ixFromStack;
    private bool _iyFromStack;
    private Dictionary<ushort, ushort>? _savedStackBases;

    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    internal Z80CallStack(IDebugMemory memory) => _memory = memory;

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
        _alternateHlFromStack = false;
        _alternateDeFromStack = false;
        _ixFromStack = false;
        _iyFromStack = false;
        _savedStackBases?.Clear();
    }

    /// <summary>
    ///  Observes a completed instruction, or an interrupt's response.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="after">The registers after it.</param>
    /// <param name="instruction">The opcode bytes actually fetched.</param>
    /// <param name="interrupt">Whether an interrupt response ran instead of the instruction there.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after, in Z80InstructionFetch instruction, bool interrupt = false)
    {
        TrackRegisters(before[13], after[13], before[12], after[12], before[21], after[21], before[20], after[20],
            before[14], after[14], before[15], after[15], before.StackPointer, after.StackPointer, instruction);

        if (Pushed(before.ProgramCounter, before.StackPointer, after.StackPointer, instruction, interrupt) is { } pushed)
        {
            Push(before, pushed.Return, after.StackPointer, pushed.Interrupt);
        }

        Prune();
    }

    /// <summary>
    ///  Observes a completed instruction, or an interrupt's response, building the caller's frame only for a call or
    ///  an interrupt, which is all the tracker keeps.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="after">The registers after it.</param>
    /// <param name="instruction">The opcode bytes actually fetched.</param>
    /// <param name="interrupt">Whether an interrupt response ran instead of the instruction there.</param>
    internal void Complete(in Z80Registers before, in Z80Registers after, in Z80InstructionFetch instruction, bool interrupt = false)
    {
        TrackRegisters(before.HL, after.HL, before.DE, after.DE, before.AlternateHL, after.AlternateHL,
            before.AlternateDE, after.AlternateDE, before.IX, after.IX, before.IY, after.IY, before.SP, after.SP, instruction);

        if (Pushed(before.PC, before.SP, after.SP, instruction, interrupt) is { } pushed)
        {
            Push(Trs80DebugTarget.FrameOf(before), pushed.Return, after.SP, pushed.Interrupt);
        }

        Prune();
    }

    // Follows the stack pointer across an instruction at pc, starting over when it loads SP, and gives the return address
    // a call or an interrupt pushed, if it pushed one.
    private (ushort Return, bool Interrupt)? Pushed(
        ushort pc, int before, int after, in Z80InstructionFetch instruction, bool interrupt)
    {
        _stack = after;
        bool executesOpcode = instruction.HasOpcode;
        byte opcode = instruction.Opcode;

        // LD SP,nn / LD SP,(nn) / LD SP,HL / LD SP,IX / LD SP,IY can move to another stack.
        if (executesOpcode
            && before != after
            && (opcode is 0x31 or 0xF9 || (opcode == 0xED && instruction.ExtendedOpcode == 0x7B)))
        {
            bool fromStack = instruction.IndexPrefix switch
            {
                0xDD => _ixFromStack,
                0xFD => _iyFromStack,
                _ => _hlFromStack
            };

            bool allocated = opcode == 0xF9 && fromStack && Allocates(before, after);
            if (!Restores(before, after) && !allocated)
            {
                Reset();
                _stack = after;
            }

            return null;
        }

        if (((before - after) & 0xFFFF) == 2)
        {
            ushort stored = Word(after);
            int length = CallLength(opcode);
            if (executesOpcode
                && length != 0
                && stored == (ushort)(pc + instruction.MemoryBytes + length - 1))
            {
                return (stored, interrupt);
            }

            if (stored == pc && (interrupt && !instruction.Supplied || !interrupt && !Pushes(opcode)))
            {
                return (stored, true);
            }
        }

        return null;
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

    private void TrackRegisters(
        ushort beforeHl, ushort afterHl, ushort beforeDe, ushort afterDe, ushort beforeAlternateHl, ushort afterAlternateHl,
        ushort beforeAlternateDe, ushort afterAlternateDe, ushort beforeIx, ushort afterIx, ushort beforeIy, ushort afterIy,
        int beforeStack, int afterStack, in Z80InstructionFetch instruction)
    {
        if (!instruction.HasOpcode) { return; }
        byte opcode = instruction.Opcode;
        byte prefix = instruction.IndexPrefix;
        bool adjustment = opcode is 0x09 or 0x19 or 0x23 or 0x2B;
        bool fromStack = prefix switch { 0xDD => _ixFromStack, 0xFD => _iyFromStack, _ => _hlFromStack };
        ushort before = prefix switch { 0xDD => beforeIx, 0xFD => beforeIy, _ => beforeHl };
        ushort after = prefix switch { 0xDD => afterIx, 0xFD => afterIy, _ => afterHl };
        bool exchangedStack = opcode == 0xE3 && beforeStack == afterStack;
        bool restoredExchange = false;
        if (exchangedStack)
        {
            ushort slot = (ushort)beforeStack;
            restoredExchange = _savedStackBases is { } exchanged
                && exchanged.Remove(slot, out ushort savedValue)
                && savedValue == after;

            if (fromStack && Word(slot) == before) { (_savedStackBases ??= [])[slot] = before; }
        }

        if (opcode is 0xD5 or 0xE5 && ((beforeStack - afterStack) & 0xFFFF) == 2)
        {
            ushort slot = (ushort)afterStack;
            _savedStackBases?.Remove(slot);
            bool savingStack = opcode == 0xD5 ? _deFromStack : fromStack;
            ushort storedValue = opcode == 0xD5 ? beforeDe : before;
            if (savingStack && Word(slot) == storedValue) { (_savedStackBases ??= [])[slot] = storedValue; }
        }

        if (opcode == 0xEB)
        {
            (_hlFromStack, _deFromStack) = (_deFromStack, _hlFromStack);
        }
        else if (opcode == 0xD9)
        {
            (_hlFromStack, _alternateHlFromStack) = (_alternateHlFromStack, _hlFromStack);
            (_deFromStack, _alternateDeFromStack) = (_alternateDeFromStack, _deFromStack);
        }
        else
        {
            if (beforeHl != afterHl && !(adjustment && prefix == 0)) { _hlFromStack = false; }
            if (beforeDe != afterDe && opcode is not (0x13 or 0x1B)) { _deFromStack = false; }
            if (beforeAlternateHl != afterAlternateHl) { _alternateHlFromStack = false; }
            if (beforeAlternateDe != afterAlternateDe) { _alternateDeFromStack = false; }
        }

        if (beforeIx != afterIx && !(adjustment && prefix == 0xDD)) { _ixFromStack = false; }
        if (beforeIy != afterIy && !(adjustment && prefix == 0xFD)) { _iyFromStack = false; }
        if (opcode == 0x39)
        {
            switch (prefix)
            {
                case 0xDD: _ixFromStack = true; break;
                case 0xFD: _iyFromStack = true; break;
                default: _hlFromStack = true; break;
            }
        }

        if (exchangedStack)
        {
            switch (prefix)
            {
                case 0xDD: _ixFromStack = restoredExchange; break;
                case 0xFD: _iyFromStack = restoredExchange; break;
                default: _hlFromStack = restoredExchange; break;
            }
        }

        if (opcode is 0xD1 or 0xE1
            && ((afterStack - beforeStack) & 0xFFFF) == 2
            && _savedStackBases is { } saved
            && saved.Remove((ushort)beforeStack, out ushort value))
        {
            if (opcode == 0xD1 && value == afterDe) { _deFromStack = true; }
            else if (opcode == 0xE1 && value == after)
            {
                switch (prefix)
                {
                    case 0xDD: _ixFromStack = true; break;
                    case 0xFD: _iyFromStack = true; break;
                    default: _hlFromStack = true; break;
                }
            }
        }
    }

    /// <summary>
    ///  Gets the length of a call instruction.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <returns>3 for <c>CALL</c>, 1 for <c>RST</c>, or 0 when it is not a call.</returns>
    internal static int CallLength(byte opcode) => opcode switch
    {
        0xCD or 0xC4 or 0xCC or 0xD4 or 0xDC or 0xE4 or 0xEC or 0xF4 or 0xFC => 3,
        _ when (opcode & 0xC7) == 0xC7 => 1,
        _ => 0
    };

    // PUSH rr, PUSH IX and PUSH IY, which also lower SP by two.
    private static bool Pushes(byte opcode) => (opcode & 0xCF) == 0xC5;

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
