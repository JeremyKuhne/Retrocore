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
///   address of the instruction it comes before; the opcode there did not run, so it is not judged. An INTR runs the
///   opcode its device supplies instead, judged as fetched: its <c>RST</c> or <c>CALL</c> (whose address the CPU reads
///   from memory at PC) is the interrupt's frame, its <c>PUSH</c> none. Instructions are judged by the opcode the CPU fetched, not memory read afterwards.
///   <c>PUSH</c> also lowers SP by two and is neither. <c>LXI SP</c> and <c>SPHL</c> move to another stack, which
///   forgets the calls.
///  </para>
/// </remarks>
internal sealed class I8080CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;

    private readonly IDebugMemory _memory;
    private readonly bool _is8085;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, bool Interrupt)> _calls = [];
    private int _stack = -1;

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
    public void Reset()
    {
        _calls.Clear();
        _stack = -1;
    }

    /// <summary>
    ///  Records what an instruction did to the stack, given the frames before and after it.
    /// </summary>
    /// <param name="before">The registers as the instruction started.</param>
    /// <param name="after">The registers as it ended.</param>
    /// <param name="interrupt">
    ///  Whether it was an interrupt response, such as an acknowledged <c>RST</c>, rather than the instruction at PC.
    /// </param>
    /// <param name="opcode">
    ///  The opcode the CPU fetched: the instruction's, or the one a device supplied in an interrupt's acknowledge; null
    ///  for a response that fetches none, as the 8085's TRAP. A tracker fed without the CPU's cycles leaves it null for
    ///  an instruction, which then reads it from memory.
    /// </param>
    internal void Complete(in DebugFrame before, in DebugFrame after, bool interrupt, byte? opcode = null)
    {
        _stack = after.StackPointer;
        ushort pc = before.ProgramCounter;
        bool pushed = ((before.StackPointer - after.StackPointer) & 0xFFFF) == 2;
        if (interrupt && opcode is null)
        {
            if (pushed && Word(after.StackPointer) == pc) { Push(before, pc, after.StackPointer, interrupt: true); }
            Prune();
            return;
        }

        byte ran = opcode ?? _memory.Peek(pc);

        // LXI SP,nn and SPHL move to another stack, whether the program or a device ran it.
        if (ran is 0x31 or 0xF9)
        {
            Reset();
            _stack = after.StackPointer;
            return;
        }

        if (pushed)
        {
            // A device's opcode runs in place of the instruction at PC: its RST pushes the interrupted PC, its CALL PC
            // past the address the CPU then reads from memory there, and its PUSH a register, which is no frame. The
            // program's call pushes the address after it.
            ushort stored = Word(after.StackPointer);
            int length = CallLength(ran, _is8085);
            ushort expected = (ushort)(pc + (interrupt ? length - 1 : length));
            if (length != 0 && stored == expected)
            {
                Push(before, stored, after.StackPointer, interrupt);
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
