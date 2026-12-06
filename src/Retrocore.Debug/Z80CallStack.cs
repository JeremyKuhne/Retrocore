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
///   A <c>CALL</c>, a taken conditional call or an <c>RST</c> pushes its return address; an interrupt or NMI pushes
///   the address of the instruction it interrupted, as does a mode 0 device's <c>RST</c>; its <c>CALL</c> pushes PC
///   past the address the CPU then reads from memory there. What ran is judged from the bytes the CPU fetched and
///   whether it was taking an interrupt (<see cref="Z80Instruction"/>), not from memory read afterwards. A call stays
///   in progress while the stack has not unwound past it and its return address is still where the call put it, so a
///   <c>RET</c>, a routine that drops its return address, or one that returns elsewhere (as BASIC's <c>RST $08</c>
///   skips its inline byte) ends it. Loading SP starts over.
///  </para>
/// </remarks>
internal sealed class Z80CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;

    private readonly IDebugMemory _memory;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, bool Interrupt)> _calls = [];
    private int _stack = -1;

    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="memory">The machine's memory, which holds the stack.</param>
    internal Z80CallStack(IDebugMemory memory) => _memory = memory;

    /// <inheritdoc/>
    public void Reset()
    {
        _calls.Clear();
        _stack = -1;
    }

    /// <summary>
    ///  Observes a completed instruction as memory now holds it, for a tracker fed without the CPU's cycles.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="after">The registers after it.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after) =>
        Complete(before, after, Z80Instruction.At(_memory, before.ProgramCounter));

    /// <summary>
    ///  Observes a completed instruction, or an interrupt's response.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="after">The registers after it.</param>
    /// <param name="instruction">What ran, from the CPU's cycles.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after, in Z80Instruction instruction)
    {
        if (Pushed(before.ProgramCounter, before.StackPointer, after.StackPointer, instruction) is { } pushed)
        {
            Push(before, pushed.Return, after.StackPointer, pushed.Interrupt);
        }

        Prune();
    }

    /// <summary>
    ///  Observes a completed instruction, or an interrupt's response, from the Z80's registers before it and its stack
    ///  pointer after it, building the caller's frame only for a call or an interrupt, which is all the tracker keeps.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="stackPointer">The stack pointer after it.</param>
    /// <param name="instruction">What ran, from the CPU's cycles.</param>
    internal void Complete(in Z80Registers before, ushort stackPointer, in Z80Instruction instruction)
    {
        if (Pushed(before.PC, before.SP, stackPointer, instruction) is { } pushed)
        {
            Push(Trs80DebugTarget.FrameOf(before), pushed.Return, stackPointer, pushed.Interrupt);
        }

        Prune();
    }

    // Follows the stack pointer across what ran at pc, starting over when it loads SP, and gives the return address a
    // call or an interrupt pushed, if it pushed one.
    private (ushort Return, bool Interrupt)? Pushed(ushort pc, int before, int after, in Z80Instruction instruction)
    {
        _stack = after;

        // LD SP moves to another stack, whether the program or a mode 0 device ran it.
        if (instruction.LoadsStackPointer)
        {
            Reset();
            _stack = after;
            return null;
        }

        if (((before - after) & 0xFFFF) != 2) { return null; }
        ushort stored = Word(after);
        if (instruction.Interrupt)
        {
            // A response pushes the interrupted PC: an NMI, mode 1 or 2. A mode 0 device's RST or CALL pushes PC past
            // whatever of the instruction the CPU read from memory, as a CALL's address after a supplied opcode; its
            // PUSH pushes a register, which is no frame.
            if (!instruction.Supplied) { return stored == pc ? (stored, true) : null; }
            int call = instruction.CallLength;
            return call != 0 && stored == (ushort)(pc + call - instruction.SuppliedBytes) ? (stored, true) : null;
        }

        int length = instruction.CallLength;
        return length != 0 && stored == (ushort)(pc + length) ? (stored, false) : null;
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        Prune();
        DebugFrame[] frames = new DebugFrame[_calls.Count + 1];
        frames[0] = current;
        for (int i = 0; i < _calls.Count; i++) { frames[i + 1] = _calls[_calls.Count - i - 1].Caller; }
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

    private void Push(in DebugFrame caller, ushort returnAddress, int stack, bool interrupt)
    {
        if (_calls.Count == MaximumCalls) { _calls.RemoveAt(0); }
        _calls.Add((caller, returnAddress, stack, interrupt));
    }

    private void Prune()
    {
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            (_, ushort returnAddress, int stack, _) = _calls[i];

            // A stack pointer above the call's slot has unwound past it; one far below is another stack.
            bool unwound = _stack >= 0 && ((stack - _stack) & 0xFFFF) > 0x8000;
            if (unwound || Word(stack) != returnAddress) { _calls.RemoveAt(i); }
        }
    }

    private ushort Word(int address) => (ushort)(_memory.Peek((ushort)address) | (_memory.Peek((ushort)(address + 1)) << 8));
}
