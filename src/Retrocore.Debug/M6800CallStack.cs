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
    private readonly IDebugMemory _memory;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack)> _calls = [];
    private int _stack = -1;

    /// <summary>
    ///  Creates the stack over a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    internal M6800CallStack(IDebugMemory memory) => _memory = memory;

    /// <inheritdoc/>
    public void Reset()
    {
        _calls.Clear();
        _stack = -1;
    }

    /// <summary>
    ///  Records what a call, software interrupt or hardware interrupt did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after)
    {
        _stack = after.StackPointer;
        ushort pc = before.ProgramCounter;
        byte opcode = _memory.Peek(pc);

        if (opcode is 0x8E or 0x9E or 0xAE or 0xBE)
        {
            Reset();
            _stack = after.StackPointer;
            return;
        }

        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        if (lowered == 2 && CallAt(_memory, pc) is { Length: not 0 } call)
        {
            ushort stored = Word(after.StackPointer + 1);
            if (stored == (ushort)(pc + call.Length)) { Push(before, stored, after.StackPointer + 1); }
        }
        else if (lowered == 7)
        {
            ushort stored = Word(after.StackPointer + 6);
            bool software = CallAt(_memory, pc) is { Length: not 0 } swi
                && stored == (ushort)(pc + swi.Length);

            if (software || stored == pc)
            {
                Push(before, stored, after.StackPointer + 6);
            }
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
    /// <returns>The target and length, or null when the instruction is not a call.</returns>
    internal static (ushort Target, int Length)? CallAt(IDebugMemory memory, ushort address)
    {
        byte opcode = memory.Peek(address);
        byte operand = memory.Peek((ushort)(address + 1));
        return opcode switch
        {
            0x8D => ((ushort)(address + 2 + (sbyte)operand), 2),
            0x9D => (operand, 2),
            0xAD => (0, 2),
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
