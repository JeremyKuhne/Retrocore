// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  Tracks a 6809's calls on the S stack: <c>JSR</c>, <c>BSR</c>, <c>LBSR</c>, the three <c>SWI</c>s and interrupts.
/// </summary>
/// <remarks>
///  <para>
///   A call is an instruction that lowers S by two and leaves its return address there, big-endian. An interrupt or
///   <c>SWI</c> stacks the whole register set, twelve bytes with PC on top of the rest, or FIRQ three bytes, CC and PC;
///   <c>CWAI</c> stacks the whole set before it waits, and the interrupt that wakes it uses that frame. What ran is
///   judged from the opcode and page byte the CPU fetched and whether it was taking an interrupt, not from memory read
///   afterwards, so an interrupt taken before an <c>LDS</c> is not that <c>LDS</c>; only <c>JSR</c> indexed, for its
///   length, and <c>TFR</c>, <c>EXG</c>, <c>PULU</c> and <c>LEAS</c>, for their registers, read their postbyte from
///   memory. A call ends as <see cref="CallFrames"/> states: once instructions other than a load of S move S past its
///   return address (<c>RTS</c>, <c>RTI</c>, or <c>PULS</c> or <c>LEAS n,S</c> enough to pop it), or, while suspended,
///   its return address is overwritten. <c>LDS</c>, <c>TFR</c> or <c>EXG</c> into S, <c>PULU</c> of S, and <c>LEAS</c>
///   from another register or indirect load S, which ends no call: frames above the new S are suspended.
///  </para>
/// </remarks>
internal sealed class M6809CallStack : FrameTracker
{
    // The frame's S and PC entries, in the instruction set's register order A B D X Y U S DP CC PC.
    private const int RegisterS = 6;

    // The bytes an IRQ, NMI, SWI or CWAI stacks: CC, A, B, DP, X, Y, U and PC.
    private const int WholeFrame = 12;

    private readonly IDebugMemory _memory;

    /// <summary>
    ///  Creates the stack over a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    internal M6809CallStack(IDebugMemory memory)
        : base(pageStack: false) => _memory = memory;

    /// <summary>
    ///  Records what an instruction, or an interrupt's entry, did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="interrupt">Whether it was an interrupt's response, rather than the instruction at PC.</param>
    /// <param name="opcode">
    ///  The opcode the CPU fetched, which memory may no longer hold; a tracker fed without the CPU's cycles leaves it
    ///  null, and it and its page byte are read from memory.
    /// </param>
    /// <param name="page">The byte after a <c>$10</c> or <c>$11</c> opcode, as the CPU read it.</param>
    internal void Complete(
        in DebugFrame before,
        in DebugFrame after,
        bool interrupt = false,
        byte? opcode = null,
        byte page = 0)
    {
        ushort pc = before.ProgramCounter;
        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        byte ran = interrupt ? (byte)0 : opcode ?? _memory.Peek(pc);
        byte next = interrupt ? (byte)0 : opcode is null ? _memory.Peek((ushort)(pc + 1)) : page;
        Calls.Moved(before.StackPointer, after.StackPointer, stack: 0, !interrupt && LoadsS(ran, next, pc));
        StackPointer = after.StackPointer;
        if (interrupt)
        {
            // A response stacks the instruction it comes before, whatever that instruction is, even an LDS: the whole
            // set with PC above CC, A, B, DP, X, Y and U, or FIRQ's CC and PC. One that wakes CWAI stacks nothing, as
            // CWAI stacked the whole set, E set, before it waited; the caller's S is above that frame.
            int slot = lowered switch
            {
                WholeFrame => after.StackPointer + 10,
                3 => after.StackPointer + 1,
                0 when (_memory.Peek((ushort)after.StackPointer) & 0x80) != 0 => after.StackPointer + 10,
                _ => -1
            };

            if (slot >= 0 && Word(slot) == pc)
            {
                DebugFrame caller = before;
                if (lowered == 0)
                {
                    caller.StackPointer = (before.StackPointer + WholeFrame) & 0xFFFF;
                    caller[RegisterS] = (ushort)caller.StackPointer;
                }

                Calls.Push(
                    caller,
                    pc,
                    after.StackPointer,
                    caller.StackPointer,
                    stack: 0,
                    slot & 0xFFFF,
                    interrupt: true);
            }

            return;
        }

        int length = CallLength(ran, next, pc);
        switch (lowered)
        {
            case 2 when length != 0 && !IsSoftwareInterrupt(ran, next):
                ushort stored = Word(after.StackPointer);
                if (stored == (ushort)(pc + length))
                {
                    Calls.Push(
                        before,
                        stored,
                        after.StackPointer,
                        before.StackPointer,
                        stack: 0,
                        after.StackPointer,
                        interrupt: false);
                }

                break;
            case WholeFrame when IsSoftwareInterrupt(ran, next):
                // SWI stacks the whole set, with PC the address after it.
                int slot = (after.StackPointer + 10) & 0xFFFF;
                ushort entire = Word(slot);
                if (entire == (ushort)(pc + length))
                {
                    Calls.Push(
                        before,
                        entire,
                        after.StackPointer,
                        before.StackPointer,
                        stack: 0,
                        slot,
                        interrupt: false);
                }

                break;
        }
    }

    /// <summary>
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="directPage">DP, for <c>JSR</c> direct.</param>
    /// <returns>
    ///  The target and length, the target 0 for <c>JSR</c> indexed, whose target depends on the registers, and the
    ///  vector's address for an <c>SWI</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (ushort Target, int Length)? CallAt(IDebugMemory memory, ushort address, byte directPage)
    {
        byte opcode = memory.Peek(address);
        byte first = memory.Peek((ushort)(address + 1));
        byte second = memory.Peek((ushort)(address + 2));
        return opcode switch
        {
            0xBD => ((ushort)((first << 8) | second), 3),
            0x9D => ((ushort)((directPage << 8) | first), 2),
            0xAD => (0, 1 + IndexedSize(first)),
            0x8D => ((ushort)(address + 2 + (sbyte)first), 2),
            0x17 => ((ushort)(address + 3 + (short)((first << 8) | second)), 3),
            0x3F => (0xFFFA, 1),
            0x10 when first == 0x3F => (0xFFF4, 2),
            0x11 when first == 0x3F => (0xFFF2, 2),
            _ => null
        };
    }

    // The bytes an indexed postbyte and its offset take.
    private static int IndexedSize(byte postbyte)
    {
        if ((postbyte & 0x80) == 0) { return 1; }
        return (postbyte & 0x0F) switch
        {
            8 or 12 => 2,
            9 or 13 => 3,
            15 => 3,
            _ => 1
        };
    }

    // The length of the call the CPU ran, from its opcode and page byte; JSR indexed adds its postbyte's operand.
    private int CallLength(byte opcode, byte page, ushort pc) => (opcode, page) switch
    {
        (0xBD or 0x17, _) => 3,
        (0x9D or 0x8D, _) => 2,
        (0xAD, _) => 1 + IndexedSize(_memory.Peek((ushort)(pc + 1))),
        (0x3F, _) => 1,
        (0x10 or 0x11, 0x3F) => 2,
        _ => 0
    };

    // SWI, SWI2 and SWI3.
    private static bool IsSoftwareInterrupt(byte opcode, byte page) =>
        opcode == 0x3F || (opcode is 0x10 or 0x11 && page == 0x3F);

    // LDS in any mode, TFR or EXG into S, whose postbyte names S as 4, PULU with S in its postbyte, and LEAS from
    // anything but S itself: only LEAS n,S moves S by an offset, a pull or an allocation.
    private bool LoadsS(byte opcode, byte next, ushort pc) => opcode switch
    {
        0x10 => next is 0xCE or 0xDE or 0xEE or 0xFE,
        0x37 => (_memory.Peek((ushort)(pc + 1)) & 0x40) != 0,
        0x32 => !OffsetsS(_memory.Peek((ushort)(pc + 1))),
        0x1F => (_memory.Peek((ushort)(pc + 1)) & 0x0F) == 4,
        0x1E => _memory.Peek((ushort)(pc + 1)) is var registers && ((registers & 0x0F) == 4 || (registers >> 4) == 4),
        _ => false
    };

    // Whether an indexed postbyte is S plus an offset, or a register: S as its base, not indirect, and not a mode the
    // core resolves without the register (PC-relative, 12 and 13; the undocumented $FFFF, 14; or an address, 15).
    private static bool OffsetsS(byte postbyte) =>
        (postbyte & 0x60) == 0x60 && ((postbyte & 0x80) == 0 || ((postbyte & 0x10) == 0 && (postbyte & 0x0F) < 0x0C));

    /// <inheritdoc/>
    protected override bool Intact(CallFrame frame) => Word(frame.Slot) == frame.Return;

    // The 6809 stores words high byte first.
    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
