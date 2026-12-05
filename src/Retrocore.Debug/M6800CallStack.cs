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
    private readonly List<(DebugFrame Caller, ushort Return, int Stack)> _calls = [];
    private int _stack = -1;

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
    }

    /// <summary>
    ///  Records what a call, software interrupt or hardware interrupt did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="opcode">The fetched opcode, or null when no opcode was fetched.</param>
    /// <param name="interrupt">Whether an interrupt response ran rather than an instruction.</param>
    /// <param name="waiting">Whether the response began while WAI was waiting.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after, byte? opcode, bool interrupt, bool waiting)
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
                Push(caller, stored, after.StackPointer + 6);
            }
            else if (!waiting && lowered == 7 && stored == pc)
            {
                Push(before, stored, after.StackPointer + 6);
            }

            Prune();
            return;
        }

        if (opcode is 0x8E or 0x9E or 0xAE or 0xBE
            || (opcode == 0x35 && before.StackPointer != after.StackPointer))
        {
            Reset();
            _stack = after.StackPointer;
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
            if (stored == (ushort)(pc + callLength)) { Push(before, stored, after.StackPointer + 1); }
        }
        else if (lowered == 7 && opcode == 0x3F)
        {
            ushort stored = Word(after.StackPointer + 6);
            if (stored == (ushort)(pc + 1)) { Push(before, stored, after.StackPointer + 6); }
        }

        Prune();
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        Prune();
        DebugFrame[] frames = new DebugFrame[_calls.Count + 1];
        frames[0] = current;
        for (int index = 0; index < _calls.Count; index++)
        {
            frames[index + 1] = _calls[_calls.Count - index - 1].Caller;
        }

        return frames;
    }

    /// <inheritdoc/>
    public int Depth()
    {
        Prune();
        return _calls.Count;
    }

    /// <inheritdoc/>
    public (ushort Address, int StackPointer)? ReturnTarget()
    {
        Prune();
        return _calls.Count == 0 ? null : (_calls[^1].Return, _calls[^1].Caller.StackPointer);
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

    private void Push(in DebugFrame caller, ushort returnAddress, int stack)
    {
        if (_calls.Count == MaximumCalls) { _calls.RemoveAt(0); }
        _calls.Add((caller, returnAddress, stack));
    }

    private void Prune()
    {
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            (_, ushort returnAddress, int stack) = _calls[index];
            bool unwound = _stack >= 0 && ((stack - _stack) & 0xFFFF) > 0x8000;
            if (unwound || Word(stack) != returnAddress) { _calls.RemoveAt(index); }
        }
    }

    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
