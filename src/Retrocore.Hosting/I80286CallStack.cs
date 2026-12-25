// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Follows an 80286's calls and interrupts by what its instructions leave on the stack.
/// </summary>
/// <remarks>
///  <para>
///   As <see cref="I8086CallStack"/>, with the stacks told apart by the stack segment's base, so protected mode's too.
///   An exception returns to the instruction that it ended, and some push an error code after the return address.
///  </para>
///  <para>
///   Known limit: a call or an interrupt that changes stacks, for an inner level or another task, has no frame.
///  </para>
/// </remarks>
internal sealed class I80286CallStack : FrameTracker
{
    private const int NearReturn = 2;
    private const int FarReturn = 4;
    private const int InterruptBytes = 6;
    private const int ErrorCodeBytes = 2;
    private const byte Leave = 0xC9;

    private readonly IDebugMemory _memory;
    private int _stack;

    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="memory">The memory with the stack.</param>
    internal I80286CallStack(IDebugMemory memory)
        : base(pageStack: false, pointsAtLastByte: true) => _memory = memory;

    /// <inheritdoc/>
    protected override int CurrentStack => _stack;

    /// <summary>
    ///  Follows an instruction that ran, or an interrupt that was taken.
    /// </summary>
    /// <param name="before">The registers before it.</param>
    /// <param name="after">The registers after it.</param>
    /// <param name="ran">The instruction, or null for an interrupt between instructions.</param>
    /// <param name="faulted">Whether an exception ended the instruction.</param>
    internal void Complete(in I80286Context before, in I80286Context after, I8086Instruction? ran, bool faulted)
    {
        bool loads = ran is { LoadsStackPointer: true } or { Opcode: Leave };
        bool isSwitch = before.StackBase != after.StackBase;

        // An interrupt to an inner level loads SS and SP at once, so the old SP says nothing of the new stack.
        ushort from = isSwitch ? after.Registers.SP : before.Registers.SP;
        Calls.Moved(from, after.Registers.SP, (int)after.StackBase, loads || isSwitch);
        _stack = (int)after.StackBase;
        StackPointer = after.Registers.SP;
        if (isSwitch) { return; }

        int pushed = (ushort)(before.Registers.SP - after.Registers.SP);
        switch (pushed)
        {
            case NearReturn when ran is { IsNearCall: true } call:
                Push(before, after, After(before, call), NearReturn, interrupt: false);
                break;
            case FarReturn when ran is { IsFarCall: true } call:
                Push(before, after, After(before, call), FarReturn, interrupt: false);
                break;
            case InterruptBytes:
            case InterruptBytes + ErrorCodeBytes:
                // INT, INT 3 and INTO return to the next instruction. An exception, which INT can cause too, returns to
                // the instruction that it ended, and an interrupt from outside to the one that it came before. An
                // instruction that only lowers SP as much, such as SUB SP,6, is none of these.
                bool returnsPast = !faulted && ran is { Opcode: 0xCC or 0xCD or 0xCE };
                if (!faulted && !returnsPast && ran is not null) { break; }
                ushort next = returnsPast && ran is { } instruction ? After(before, instruction) : before.Registers.IP;
                bool isInterrupt = faulted || ran is not { IsSoftwareInterrupt: true };
                Push(before, after, next, FarReturn, isInterrupt, above: pushed - InterruptBytes);
                break;
        }
    }

    private static ushort After(in I80286Context at, I8086Instruction instruction) =>
        (ushort)(at.Registers.IP + instruction.Length);

    // Adds the frame, when the stack holds the return address that it should.
    private void Push(
        in I80286Context before,
        in I80286Context after,
        ushort next,
        int returnBytes,
        bool interrupt,
        int above = 0)
    {
        uint expected = returnBytes == NearReturn ? next : ((uint)before.Registers.CS << 16) | next;
        ushort slot = (ushort)(after.Registers.SP + above);
        if (Stored((int)after.StackBase, slot, returnBytes) != expected) { return; }
        Calls.Push(
            before.ToFrame(),
            I80286Context.Address(before.CodeBase, next),
            (int)after.StackBase,
            slot,
            interrupt,
            returnBytes,
            expected);
    }

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame) =>
        Stored(frame.Stack, (ushort)frame.Slot, frame.ReturnBytes) == frame.StackedReturn;

    private uint Stored(int stack, ushort offset, int bytes)
    {
        uint value = 0;
        for (int index = 0; index < bytes; index++)
        {
            uint address = I80286Context.Address((uint)stack, (ushort)(offset + index));
            value |= (uint)_memory.Peek(address) << (index * 8);
        }

        return value;
    }

    /// <summary>
    ///  Gets the call at an address: where it goes, and its length.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="context">The registers, whose code segment the address is in when that reaches it.</param>
    /// <param name="vectors">The first address of the interrupt table.</param>
    /// <param name="address">The address.</param>
    /// <returns>
    ///  The target, 0 when registers, memory or a descriptor decide it, and the length, or null for another
    ///  instruction.
    /// </returns>
    internal static (uint Target, int Length)? CallAt(
        IDebugMemory memory,
        in I80286Context context,
        uint vectors,
        uint address)
    {
        I8086Instruction instruction = I8086Instruction.At(memory, address, I80286Context.AddressMask, offset: 0);
        int length = instruction.Length;
        uint operand = address + (uint)instruction.Prefixes + 1;
        uint offset = address - context.CodeBase;
        uint segment = offset <= ushort.MaxValue ? context.CodeBase : address & 0xFF_0000;
        return instruction switch
        {
            { Opcode: 0xE8 } => (
                I80286Context.Address(segment, (ushort)(address - segment + (uint)length + Word(operand))),
                length),
            { Opcode: 0x9A } when !context.IsProtected => (Far(operand), length),
            { IsSoftwareInterrupt: true } when !context.IsProtected => (
                Far(vectors + (instruction.Operand * 4u)),
                length),
            { IsNearCall: true } or { IsFarCall: true } or { IsSoftwareInterrupt: true } => (0, length),
            _ => null
        };

        uint Far(uint at) => I80286Context.Address((uint)Word(at + 2) << 4, Word(at));

        ushort Word(uint at)
        {
            byte low = memory.Peek(at & I80286Context.AddressMask);
            return (ushort)((memory.Peek((at + 1) & I80286Context.AddressMask) << 8) | low);
        }
    }
}
