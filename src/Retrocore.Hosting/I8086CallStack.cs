// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Hosting;

/// <summary>
///  Follows an 8086's or 8088's calls and interrupts from the registers on either side of each instruction.
/// </summary>
/// <remarks>
///  <para>
///   A call within a segment pushes IP, one to another segment CS too, and an interrupt the flags before both. What
///   ran is judged from the instruction at the address before it and from what the stack then holds. A call stays in
///   progress until the stack unwinds past its return address.
///  </para>
///  <para>
///   Each value of SS is a stack of its own. A program that goes to another, as DOS does for its own calls, suspends
///   the frames on the first until it comes back. Two values of SS that reach the same memory count as two stacks.
///  </para>
/// </remarks>
internal sealed class I8086CallStack : FrameTracker
{
    private const int NearReturn = 2;
    private const int FarReturn = 4;
    private const int InterruptBytes = 6;

    private readonly IDebugMemory _memory;
    private ushort _stack;

    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="memory">The machine's memory, which holds the stacks.</param>
    internal I8086CallStack(IDebugMemory memory)
        : base(pageStack: false, pointsAtLastByte: true) => _memory = memory;

    /// <inheritdoc/>
    protected override int CurrentStack => _stack;

    /// <summary>
    ///  Observes a completed instruction, or an interrupt's response.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="after">The registers after it.</param>
    /// <param name="ran">The instruction, or null for the response to an interrupt from outside or a trap.</param>
    internal void Complete(in I8086Registers before, in I8086Registers after, I8086Instruction? ran)
    {
        Calls.Moved(before.SP, after.SP, before.SS, load: ran is { LoadsStackPointer: true });
        _stack = after.SS;
        StackPointer = after.SP;
        int pushed = (ushort)(before.SP - after.SP);
        if (before.SS != after.SS || pushed is not (NearReturn or FarReturn or InterruptBytes)) { return; }

        if (pushed == InterruptBytes)
        {
            if (ran is not { } instruction)
            {
                Push(before, after, before.IP, FarReturn, interrupt: true);
            }
            else if (instruction.IsSoftwareInterrupt || instruction.CanInterrupt)
            {
                ushort next = (ushort)(before.IP + instruction.Length);
                Push(before, after, next, FarReturn, interrupt: !instruction.IsSoftwareInterrupt);
            }

            return;
        }

        if (ran is { } call && (pushed == NearReturn ? call.IsNearCall : call.IsFarCall))
        {
            Push(before, after, (ushort)(before.IP + call.Length), pushed, interrupt: false);
        }
    }

    // Adds the frame, when the stack holds the return address that it should.
    private void Push(in I8086Registers before, in I8086Registers after, ushort next, int returnBytes, bool interrupt)
    {
        uint expected = returnBytes == NearReturn ? next : ((uint)before.CS << 16) | next;
        if (Stored(after.SS, after.SP, returnBytes) != expected) { return; }
        Calls.Push(
            I8086Frames.Of(before),
            I8086Frames.Address(before.CS, next),
            after.SS,
            after.SP,
            interrupt,
            returnBytes,
            expected);
    }

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame) =>
        Stored((ushort)frame.Stack, (ushort)frame.Slot, frame.ReturnBytes) == frame.StackedReturn;

    private uint Stored(ushort segment, ushort offset, int bytes)
    {
        uint value = 0;
        for (int index = 0; index < bytes; index++)
        {
            uint address = I8086Frames.Address(segment, (ushort)(offset + index));
            value |= (uint)_memory.Peek(address) << (index * 8);
        }

        return value;
    }

    /// <summary>
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="segment">The code segment in use.</param>
    /// <param name="address">The instruction's address.</param>
    /// <returns>
    ///  The target and length, the target 0 for a call through a register or memory, and what the vector points at for
    ///  <c>INT</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (uint Target, int Length)? CallAt(IDebugMemory memory, ushort segment, uint address)
    {
        I8086Registers at = I8086Frames.MovedTo(new() { CS = segment }, address);
        I8086Instruction instruction = I8086Instruction.At(memory, at.CS, at.IP);
        int length = instruction.Length;
        ushort operand = (ushort)(at.IP + instruction.Prefixes + 1);
        return instruction switch
        {
            { Opcode: 0xE8 } => (I8086Frames.Address(at.CS, (ushort)(at.IP + length + Word(at.CS, operand))), length),
            { Opcode: 0x9A } => (I8086Frames.Address(Word(at.CS, (ushort)(operand + 2)), Word(at.CS, operand)), length),
            { IsSoftwareInterrupt: true } => (Vector(instruction.Operand), length),
            { IsNearCall: true } or { IsFarCall: true } => (0, length),
            _ => null
        };

        uint Vector(byte number) =>
            I8086Frames.Address(Word(0, (ushort)((number * 4) + 2)), Word(0, (ushort)(number * 4)));

        ushort Word(ushort from, ushort offset)
        {
            byte low = memory.Peek(I8086Frames.Address(from, offset));
            byte high = memory.Peek(I8086Frames.Address(from, (ushort)(offset + 1)));
            return (ushort)((high << 8) | low);
        }
    }
}
