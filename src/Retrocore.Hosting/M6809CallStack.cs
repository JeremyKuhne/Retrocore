// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks a 6809's or 6309's calls on the S stack: <c>JSR</c>, <c>BSR</c>, <c>LBSR</c>, the three <c>SWI</c>s and interrupts.
/// </summary>
/// <remarks>
///  <para>
///   A call is an instruction that lowers S by two and leaves its return address there, big-endian. An interrupt or
///   <c>SWI</c> stacks the whole register set, twelve bytes with PC on top of the rest, or FIRQ three bytes, CC and
///   PC; <c>CWAI</c> stacks the whole set before it waits, and the interrupt that wakes it uses that frame. What ran
///   is judged from the opcode and page byte the CPU fetched and whether it was taking an interrupt, not from memory
///   read afterwards, so an interrupt taken before an <c>LDS</c> is not that <c>LDS</c>; only <c>JSR</c> indexed, for
///   its length, and <c>TFR</c>, <c>EXG</c>, <c>PULU</c> and <c>LEAS</c>, for their registers, read their postbyte
///   from memory. A call ends as <see cref="CallFrames"/> states: once an instruction other than a load of S moves S
///   past its return address (<c>RTS</c>, <c>RTI</c>, or a <c>PULS</c> or <c>LEAS n,S</c> that passes it), or, while
///   suspended, its return address is overwritten; a pull of the registers stacked below an interrupt's PC ends
///   nothing. <c>LDS</c>, <c>TFR</c> or <c>EXG</c> into S, <c>PULU</c> of S, and <c>LEAS</c> from another register
///   or indirect load S, which ends no call: a frame whose return address's last byte to be pulled is then off the
///   stack is suspended.
///  </para>
///  <para>
///   An HD6309 in native mode stacks E and F with the whole set, fourteen bytes, and its MD register can have FIRQ
///   stack the set too. Its trap for an undefined instruction or a division by zero is a call too, which
///   returns past what the CPU read of the instruction.
///  </para>
/// </remarks>
internal sealed class M6809CallStack : FrameTracker
{
    // The frame's S entry, in the register order of each instruction set: A B D X Y U S DP CC PC, and the 6309's
    // A B D E F W Q X Y U S V DP CC MD PC.
    private const int RegisterS = 6;
    private const int HD6309RegisterS = 10;

    // The 6309's MD entry, whose bit 0 is native mode.
    private const int RegisterMD = 14;

    // The bytes an IRQ, NMI, SWI or CWAI stacks: CC, A, B, DP, X, Y, U and PC, and in native mode E and F after B.
    private const int WholeFrame = 12;
    private const int NativeFrame = 14;

    // The 6309's vector for its trap.
    private const ushort TrapVector = 0xFFF0;

    private readonly IDebugMemory _memory;
    private readonly bool _hd6309;

    /// <summary>
    ///  Creates the stack over a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="hd6309">
    ///  Whether the CPU is an HD6309, and the frames given to <see cref="Complete"/> in its register order.
    /// </param>
    internal M6809CallStack(IDebugMemory memory, bool hd6309 = false)
        : base(pageStack: false, pointsAtLastByte: true)
    {
        _memory = memory;
        _hd6309 = hd6309;
    }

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
        ushort pc = (ushort)before.ProgramCounter;
        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        int whole = _hd6309 && (before[RegisterMD] & (uint)HD6309Mode.Native) != 0 ? NativeFrame : WholeFrame;
        byte ran = interrupt ? (byte)0 : opcode ?? _memory.Peek(pc);
        byte next = interrupt ? (byte)0 : opcode is null ? _memory.Peek((ushort)(pc + 1)) : page;
        Calls.Moved(before.StackPointer, after.StackPointer, stack: 0, !interrupt && LoadsS(ran, next, pc));
        StackPointer = after.StackPointer;
        if (interrupt)
        {
            // A response stacks the instruction it comes before, whatever that instruction is, even an LDS: the whole
            // set with PC above the rest, or FIRQ's CC and PC. One that wakes CWAI stacks nothing, as
            // CWAI stacked the whole set, E set, before it waited; the caller's S is above that frame.
            int slot = lowered switch
            {
                3 => after.StackPointer + 1,
                0 when (_memory.Peek((ushort)after.StackPointer) & 0x80) != 0 => after.StackPointer + whole - 2,
                _ when lowered == whole => after.StackPointer + whole - 2,
                _ => -1
            };

            if (slot >= 0 && Word(slot) == pc)
            {
                DebugFrame caller = before;
                if (lowered == 0)
                {
                    caller.StackPointer = (before.StackPointer + whole) & 0xFFFF;
                    caller[_hd6309 ? HD6309RegisterS : RegisterS] = (ushort)caller.StackPointer;
                }

                Calls.Push(caller, pc, stack: 0, slot & 0xFFFF, interrupt: true);
            }

            return;
        }

        int length = CallLength(ran, next, pc);
        if (_hd6309 && Trapped(after, lowered, whole, ran))
        {
            // The trap's PC is past what the CPU read of the instruction, whose operand may have moved S first.
            int trap = (after.StackPointer + whole - 2) & 0xFFFF;
            DebugFrame caller = before;
            caller.StackPointer = (after.StackPointer + whole) & 0xFFFF;
            caller[HD6309RegisterS] = (uint)caller.StackPointer;
            Calls.Push(caller, Word(trap), stack: 0, trap, interrupt: false);
            return;
        }

        switch (lowered)
        {
            case 2 when length != 0 && !IsSoftwareInterrupt(ran, next):
                ushort stored = Word(after.StackPointer);
                if (stored == (ushort)(pc + length))
                {
                    Calls.Push(before, stored, stack: 0, after.StackPointer, interrupt: false);
                }

                break;
            case WholeFrame or NativeFrame when lowered == whole && IsSoftwareInterrupt(ran, next):
                // SWI stacks the whole set, with PC the address after it.
                int slot = (after.StackPointer + whole - 2) & 0xFFFF;
                ushort entire = Word(slot);
                if (entire == (ushort)(pc + length))
                {
                    Calls.Push(before, entire, stack: 0, slot, interrupt: false);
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
    /// <param name="hd6309">Whether the CPU is an HD6309, whose <c>JSR</c> can index by W.</param>
    /// <returns>
    ///  The target and length, the target 0 for <c>JSR</c> indexed, whose target depends on the registers, and the
    ///  vector's address for an <c>SWI</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (ushort Target, int Length)? CallAt(
        IDebugMemory memory,
        ushort address,
        byte directPage,
        bool hd6309 = false)
    {
        byte opcode = memory.Peek(address);
        byte first = memory.Peek((ushort)(address + 1));
        byte second = memory.Peek((ushort)(address + 2));
        return opcode switch
        {
            0xBD => ((ushort)((first << 8) | second), 3),
            0x9D => ((ushort)((directPage << 8) | first), 2),
            0xAD => (0, 1 + IndexedSize(first, hd6309)),
            0x8D => ((ushort)(address + 2 + (sbyte)first), 2),
            0x17 => ((ushort)(address + 3 + (short)((first << 8) | second)), 3),
            0x3F => (0xFFFA, 1),
            0x10 when first == 0x3F => (0xFFF4, 2),
            0x11 when first == 0x3F => (0xFFF2, 2),
            _ => null
        };
    }

    // The bytes an indexed postbyte and its offset take.
    private static int IndexedSize(byte postbyte, bool hd6309)
    {
        if ((postbyte & 0x80) == 0) { return 1; }

        // The 6309's W modes: ,W and [,W], n,W and [n,W], ,W++ and [,W++], ,--W and [,--W].
        if (hd6309 && (postbyte & 0x1F) is 0x0F or 0x10) { return (postbyte & 0x60) == 0x20 ? 3 : 1; }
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
        (0xAD, _) => 1 + IndexedSize(_memory.Peek((ushort)(pc + 1)), _hd6309),
        (0x3F, _) => 1,
        (0x10 or 0x11, 0x3F) => 2,
        _ => 0
    };

    // Whether the 6309 trapped: it stacked the whole set and went through its vector. A division's indexed operand,
    // such as ,S++, moves S by up to two first. CWAI, whose set waits for an interrupt, traps nothing.
    private bool Trapped(in DebugFrame after, int lowered, int whole, byte ran) =>
        lowered >= whole - 2
            && lowered <= whole + 2
            && ran is not (0x3C or 0x3F)
            && (ushort)after.ProgramCounter == Word(TrapVector);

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
    // core resolves without the register (PC-relative, 12 and 13; the 6809's undocumented $FFFF, 14, which is the
    // 6309's W,S; or an address or the 6309's ,--W, 15).
    private bool OffsetsS(byte postbyte) =>
        (postbyte & 0x60) == 0x60
            && ((postbyte & 0x80) == 0
                || ((postbyte & 0x10) == 0 && ((postbyte & 0x0F) < 0x0C || (_hd6309 && (postbyte & 0x0F) == 0x0E))));

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame) => Word(frame.Slot) == frame.Return;

    // The 6809 stores words high byte first.
    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
