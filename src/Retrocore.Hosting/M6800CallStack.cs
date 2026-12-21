// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Tracks a 6800's or 6801's calls on its stack: <c>JSR</c>, <c>BSR</c>, <c>SWI</c> and interrupts.
/// </summary>
/// <remarks>
///  <para>
///   The 6800 pushes a byte at S, then lowers S, so S points below the last byte pushed. A call lowers S by two and
///   leaves its return address at S+1, high byte first. An interrupt or <c>SWI</c> pushes seven bytes, PC, X, A, B and
///   CC, so PC is at S+6. <c>WAI</c> pushes the same seven bytes before it waits; the interrupt that ends the wait
///   pushes nothing, and is followed from the frame <c>WAI</c> left. A call ends as <see cref="CallFrames"/> states:
///   once an instruction other than a load of S moves S past its return address (<c>RTS</c>, <c>RTI</c>, or a
///   <c>PUL</c> or <c>INS</c> of the address's last byte), or, while suspended, its return address is overwritten.
///   <c>LDS</c> and <c>TXS</c> load S, which ends no call: a frame whose return address's last byte to be pulled is
///   then off the stack is suspended.
///  </para>
/// </remarks>
internal sealed class M6800CallStack : FrameTracker
{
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

    // JSR direct, which the 6801 adds; the 6800 has no instruction there.
    private const byte JsrDirectOpcode = 0x9D;

    private readonly IDebugMemory _memory;
    private readonly bool _m6801;

    /// <summary>
    ///  Creates the stack over a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="m6801">Whether the CPU is a 6801, which adds <c>JSR</c> direct.</param>
    internal M6800CallStack(IDebugMemory memory, bool m6801 = false)
        : base(pageStack: false, pointsAtLastByte: false)
    {
        _memory = memory;
        _m6801 = m6801;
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
        ushort pc = (ushort)before.ProgramCounter;
        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        int slot = (after.StackPointer + StackedProgramCounter) & 0xFFFF;
        byte ran = fromWait || interrupt ? (byte)0 : opcode ?? _memory.Peek(pc);
        Calls.Moved(before.StackPointer, after.StackPointer, stack: 0, SwitchesStack(ran));
        StackPointer = after.StackPointer;
        if (fromWait)
        {
            // WAI stacked the registers, with PC the instruction after it, where the wait was. The caller returns with
            // S as it was before WAI, seven above the wait's.
            if (Word(slot) == pc)
            {
                DebugFrame caller = before;
                caller.StackPointer = (before.StackPointer + InterruptFrame) & 0xFFFF;
                caller[RegisterS] = (ushort)caller.StackPointer;
                Calls.Push(caller, pc, stack: 0, slot, interrupt: true);
            }

            return;
        }

        // An interrupt's response stacks the instruction it comes before, whatever that instruction is, even an LDS.
        if (interrupt)
        {
            if (lowered == InterruptFrame && Word(slot) == pc)
            {
                Calls.Push(before, pc, stack: 0, slot, interrupt: true);
            }

            return;
        }

        // SWI stacks the address after it. WAI's frame waits for the interrupt that ends it.
        if (ran == SwiOpcode && lowered == InterruptFrame && Word(slot) == (ushort)(pc + 1))
        {
            Calls.Push(before, (ushort)(pc + 1), stack: 0, slot, interrupt: false);
            return;
        }

        if (lowered == 2 && CallLength(ran, _m6801) is int length)
        {
            int call = (after.StackPointer + 1) & 0xFFFF;
            ushort stored = Word(call);
            if (stored == (ushort)(pc + length))
            {
                Calls.Push(before, stored, stack: 0, call, interrupt: false);
            }
        }
    }

    /// <summary>
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="m6801">Whether the CPU is a 6801, which adds <c>JSR</c> direct.</param>
    /// <returns>
    ///  The target and length, the target 0 for <c>JSR</c> indexed, whose target depends on X, and the vector's address
    ///  for <c>SWI</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (ushort Target, int Length)? CallAt(IDebugMemory memory, ushort address, bool m6801 = false)
    {
        byte first = memory.Peek((ushort)(address + 1));
        return memory.Peek(address) switch
        {
            JsrDirectOpcode when m6801 => (first, 2),
            0xBD => ((ushort)((first << 8) | memory.Peek((ushort)(address + 2))), 3),
            0xAD => (0, 2),
            0x8D => ((ushort)(address + 2 + (sbyte)first), 2),
            SwiOpcode => (0xFFFA, 1),
            _ => null
        };
    }

    // LDS in any mode, and TXS, which load S.
    private static bool SwitchesStack(byte opcode) => opcode is 0x8E or 0x9E or 0xAE or 0xBE or TxsOpcode;

    // JSR extended, indexed and, on the 6801, direct, and BSR, as CallAt gives them; SWI lowers S by seven.
    private static int? CallLength(byte opcode, bool m6801) => opcode switch
    {
        JsrDirectOpcode when m6801 => 2,
        0xBD => 3,
        0xAD or 0x8D => 2,
        _ => null
    };

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame) => Word(frame.Slot) == frame.Return;

    // The 6800 stores words high byte first.
    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
