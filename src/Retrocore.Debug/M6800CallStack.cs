// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  Tracks a 6800's calls on its stack: <c>JSR</c>, <c>BSR</c>, <c>SWI</c> and interrupts.
/// </summary>
/// <remarks>
///  <para>
///   The 6800 pushes a byte at S, then lowers S, so S points below the last byte pushed. A call lowers S by two and
///   leaves its return address at S+1, high byte first. An interrupt or <c>SWI</c> pushes seven bytes, PC, X, A, B and
///   CC, so PC is at S+6. <c>WAI</c> pushes the same seven bytes before it waits; the interrupt that ends the wait
///   pushes nothing, and is followed from the frame <c>WAI</c> left. A call is dropped once S rises past it or its
///   return address is overwritten; <c>LDS</c>, and <c>TXS</c> that moves S, start a new stack.
///  </para>
/// </remarks>
internal sealed class M6800CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;

    // The bytes an interrupt pushes, and where PC is in them, from S.
    private const int InterruptFrame = 7;
    private const int StackedProgramCounter = 6;

    // The frame's S entry, in the instruction set's register order A B X S CC PC.
    private const int RegisterS = 3;

    /// <summary>
    ///  The opcode of <c>SWI</c>, the 6800's software interrupt.
    /// </summary>
    internal const byte SwiOpcode = 0x3F;
    private const byte TxsOpcode = 0x35;

    private readonly IDebugMemory _memory;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, bool Interrupt)> _calls = [];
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
    ///  Records what an instruction, or an interrupt's entry, did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="fromWait">Whether it started in <c>WAI</c>'s wait, which only an interrupt ends.</param>
    /// <param name="interrupt">Whether it was an interrupt's response, rather than the instruction at PC.</param>
    /// <param name="opcode">
    ///  The opcode the CPU fetched, which memory may no longer hold; a tracker fed without the CPU's cycles leaves it
    ///  null, and it is read from memory.
    /// </param>
    internal void Complete(
        in DebugFrame before,
        in DebugFrame after,
        bool fromWait = false,
        bool interrupt = false,
        byte? opcode = null)
    {
        _stack = after.StackPointer;
        ushort pc = before.ProgramCounter;
        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        int slot = after.StackPointer + StackedProgramCounter;
        if (fromWait)
        {
            // WAI stacked the registers, with PC the instruction after it, where the wait was. The caller returns with
            // S as it was before WAI, seven above the wait's.
            if (Word(slot) == pc)
            {
                DebugFrame caller = before;
                caller.StackPointer = (before.StackPointer + InterruptFrame) & 0xFFFF;
                caller[RegisterS] = (ushort)caller.StackPointer;
                Push(caller, pc, slot, interrupt: true);
            }

            Prune();
            return;
        }

        // An interrupt's response stacks the instruction it comes before, whatever that instruction is, even an LDS.
        if (interrupt)
        {
            if (lowered == InterruptFrame && Word(slot) == pc) { Push(before, pc, slot, interrupt: true); }
            Prune();
            return;
        }

        // SWI stacks the address after it. WAI's frame waits for the interrupt that ends it.
        byte ran = opcode ?? _memory.Peek(pc);
        if (ran == SwiOpcode && lowered == InterruptFrame && Word(slot) == (ushort)(pc + 1))
        {
            Push(before, (ushort)(pc + 1), slot, interrupt: false);
            Prune();
            return;
        }

        // LDS in any mode, or TXS that moves S, starts another stack, even one seven below the old.
        if (SwitchesStack(ran) && (ran != TxsOpcode || lowered != 0))
        {
            Reset();
            _stack = after.StackPointer;
            return;
        }

        if (lowered == 2 && CallLength(ran) is int length)
        {
            ushort stored = Word(after.StackPointer + 1);
            if (stored == (ushort)(pc + length)) { Push(before, stored, after.StackPointer + 1, interrupt: false); }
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
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The instruction's address.</param>
    /// <returns>
    ///  The target and length, the target 0 for <c>JSR</c> indexed, whose target depends on X, and the vector's address
    ///  for <c>SWI</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (ushort Target, int Length)? CallAt(IDebugMemory memory, ushort address)
    {
        byte first = memory.Peek((ushort)(address + 1));
        return memory.Peek(address) switch
        {
            0xBD => ((ushort)((first << 8) | memory.Peek((ushort)(address + 2))), 3),
            0xAD => (0, 2),
            0x8D => ((ushort)(address + 2 + (sbyte)first), 2),
            SwiOpcode => (0xFFFA, 1),
            _ => null
        };
    }

    // LDS in any mode, and TXS.
    private static bool SwitchesStack(byte opcode) => opcode is 0x8E or 0x9E or 0xAE or 0xBE or TxsOpcode;

    // JSR extended and indexed and BSR, as CallAt gives them; SWI lowers S by seven.
    private static int? CallLength(byte opcode) => opcode switch
    {
        0xBD => 3,
        0xAD or 0x8D => 2,
        _ => null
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

    // The 6800 stores words high byte first.
    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
