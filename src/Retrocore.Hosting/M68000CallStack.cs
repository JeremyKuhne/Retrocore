// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks a 68000's calls on its two stacks: <c>JSR</c>, <c>BSR</c>, <c>TRAP</c>, the exceptions instructions take,
///  interrupts, traces and address and bus errors.
/// </summary>
/// <remarks>
///  <para>
///   The 68000 lowers A7, then writes, so A7 points at the last byte pushed, and stores words high byte first. Stack 0
///   is the user stack (USP) and stack 1 the supervisor stack (SSP); A7 is the one the S bit picks. A call lowers A7 by
///   four and leaves its return address at A7. An exception switches to the supervisor stack and pushes six bytes, SR
///   then the return PC, so PC is at SSP+2; an address or bus error pushes fourteen, with PC at SSP+10. A call ends as
///   <see cref="CallFrames"/> states, on its own stack: once an instruction other than a load of A7 moves that stack's
///   pointer past its return address (<c>RTS</c>, <c>RTR</c>, <c>RTE</c>, or an <c>ADDQ</c> or pull that drops it).
///   <c>MOVEA</c> and <c>LEA</c> to A7, <c>MOVE USP</c>, <c>EXG</c> with A7, <c>UNLK A7</c> and <c>MOVEM</c> into A7
///   from memory other than <c>(A7)+</c> load a stack pointer, which ends no call; <c>MOVEM (A7)+</c> leaves A7 past
///   what it read, a pull. A frame on a stack not in use, such as the user stack while an interrupt's handler runs,
///   is suspended; its return address is read as its own mode reads it.
///  </para>
/// </remarks>
internal sealed class M68000CallStack : FrameTracker
{
    /// <summary>
    ///  The stack number of the supervisor stack; the user stack's is 0.
    /// </summary>
    internal const int SupervisorStack = 1;

    // The bytes an exception pushes, and where PC is in them, from SSP: SR then PC, or for an address or bus error, the
    // access's details, the instruction register, SR and PC.
    private const int ExceptionFrame = 6;
    private const int StackedProgramCounter = 2;
    private const int FaultFrame = 14;
    private const int FaultProgramCounter = 10;
    private const ushort SupervisorBit = 0x2000;
    private const ushort SystemByte = 0xFF00;

    /// <summary>
    ///  The bytes in the longest 68000 instruction.
    /// </summary>
    private const uint LongestInstruction = 10;

    /// <summary>
    ///  The effective address field of <c>(A7)+</c>: a <c>MOVEM</c> from it leaves A7 stepped past what it read.
    /// </summary>
    private const int PullFromStack = 0x1F;
    private const uint Mask = M68000Frames.AddressMask;

    private readonly Func<uint, bool, byte> _peek;
    private int _stack;

    /// <summary>
    ///  Creates the stack over a machine's memory, read as the 68000 reads it in either mode.
    /// </summary>
    /// <param name="peek">Reads a byte without side effects: the address, then whether in supervisor mode.</param>
    internal M68000CallStack(Func<uint, bool, byte> peek)
        : base(pageStack: false, pointsAtLastByte: true, returnBytes: 4, stackMask: M68000Frames.AddressMask)
    {
        _peek = peek;
    }

    /// <inheritdoc/>
    protected override int CurrentStack => _stack;

    /// <summary>
    ///  Records what an instruction, or an exception's or reset's sequence, did to the stacks.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="sequence">What ran between them.</param>
    /// <param name="opcode">
    ///  The instruction's first word, as it was read when it ran; a tracker fed without it reads it from memory.
    /// </param>
    internal void Complete(
        in M68000Registers before,
        in M68000Registers after,
        M68000Sequence sequence,
        ushort? opcode = null)
    {
        if (sequence == M68000Sequence.Reset)
        {
            // A reset leaves nothing to return to.
            Reset();
            _stack = SupervisorStack;
            StackPointer = (int)(after.SupervisorStackPointer & Mask);
            return;
        }

        bool supervisor = (before.StatusRegister & SupervisorBit) != 0;
        uint pc = before.ProgramCounter & Mask;
        bool instruction = sequence == M68000Sequence.Instruction;
        ushort ran = instruction ? opcode ?? Word(pc, supervisor) : (ushort)0;
        bool load = instruction && (LoadsStack(ran) || MovesIntoStackPointer(ran, pc, supervisor));
        int userBefore = (int)(before.UserStackPointer & Mask), userAfter = (int)(after.UserStackPointer & Mask);
        int systemBefore = (int)(before.SupervisorStackPointer & Mask);
        int systemAfter = (int)(after.SupervisorStackPointer & Mask);
        _stack = (after.StatusRegister & SupervisorBit) != 0 ? SupervisorStack : 0;
        if (userAfter != userBefore || _stack == 0) { Calls.Moved(userBefore, userAfter, stack: 0, load); }
        if (systemAfter != systemBefore || _stack == SupervisorStack)
        {
            Calls.Moved(systemBefore, systemAfter, SupervisorStack, load);
        }

        StackPointer = _stack == SupervisorStack ? systemAfter : userAfter;
        int lowered = (systemBefore - systemAfter) & (int)Mask;
        DebugFrame caller = M68000Frames.Of(before);
        switch (sequence)
        {
            case M68000Sequence.Interrupt or M68000Sequence.Trace when lowered == ExceptionFrame:
                Exception(caller, systemAfter + StackedProgramCounter, interrupt: true);
                return;
            case M68000Sequence.Fault when lowered == FaultFrame:
                Exception(caller, systemAfter + FaultProgramCounter, interrupt: true);
                return;
            case not M68000Sequence.Instruction:
                return;
        }

        // An exception the instruction took: TRAP's is a call to the system, returning after it; the others', such as
        // CHK's, a division by zero's or an illegal opcode's, interrupt it.
        // A push of six bytes that are not SR and a PC, as MOVEM.W of three registers is, is not one. CHK sets flags
        // and a division by zero clears C before they trap, so only SR's system byte is compared; the stacked PC is
        // the instruction's own or the next one's, at most ten bytes on.
        uint stackedPc = Long((uint)(systemAfter + StackedProgramCounter), supervisor: true);
        bool exception = lowered == ExceptionFrame
            && _stack == SupervisorStack
            && !IsCall(ran)
            && (Word((uint)systemAfter, supervisor: true) & SystemByte) == (before.StatusRegister & SystemByte)
            && ((stackedPc - pc) & Mask) <= LongestInstruction;

        if (exception)
        {
            Exception(caller, systemAfter + StackedProgramCounter, interrupt: !IsTrap(ran));
            return;
        }

        int stack = supervisor ? SupervisorStack : 0;
        int pointerBefore = supervisor ? systemBefore : userBefore, pointerAfter = supervisor ? systemAfter : userAfter;
        if (IsCall(ran) && ((pointerBefore - pointerAfter) & (int)Mask) == 4)
        {
            uint stored = Long((uint)pointerAfter, supervisor);
            if (CallLength(ran) is { } length && stored == ((pc + (uint)length) & Mask))
            {
                Calls.Push(caller, stored, stack, pointerAfter, interrupt: false);
            }
        }
    }

    /// <summary>
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory, as the 68000 reads it now.</param>
    /// <param name="address">The instruction's address.</param>
    /// <returns>
    ///  The target and length, the target 0 for a <c>JSR</c> whose target depends on a register, and the vector's
    ///  address for <c>TRAP</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (uint Target, int Length)? CallAt(IDebugMemory memory, uint address)
    {
        ushort opcode = Word(memory, address);
        uint next = (address + 2) & Mask;
        if (IsTrap(opcode)) { return ((uint)(0x80 + (4 * (opcode & 0xF))), 2); }
        if ((opcode & 0xFF00) == 0x6100)
        {
            sbyte displacement = (sbyte)opcode;
            return displacement == 0
                ? ((uint)(next + (short)Word(memory, next)) & Mask, 4)
                : ((uint)(next + displacement) & Mask, 2);
        }

        if ((opcode & 0xFFC0) != 0x4E80) { return null; }
        return ((opcode >> 3) & 7, opcode & 7) switch
        {
            (2, _) => (0, 2),
            (5 or 6, _) => (0, 4),
            (7, 0) => ((uint)(short)Word(memory, next) & Mask, 4),
            (7, 1) => ((uint)((Word(memory, next) << 16) | Word(memory, (next + 2) & Mask)) & Mask, 6),
            (7, 2) => ((uint)(next + (short)Word(memory, next)) & Mask, 4),
            (7, 3) => (0, 4),
            _ => null
        };
    }

    /// <summary>
    ///  Gets whether an opcode is <c>TRAP</c>, the 68000's call to the system through one of 16 vectors.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsTrap(ushort opcode) => (opcode & 0xFFF0) == 0x4E40;

    // JSR in any mode, and BSR.
    private static bool IsCall(ushort opcode) => (opcode & 0xFFC0) == 0x4E80 || (opcode & 0xFF00) == 0x6100;

    // The length of a JSR or BSR, as CallAt gives it, from its first word alone.
    private static int? CallLength(ushort opcode)
    {
        if ((opcode & 0xFF00) == 0x6100) { return (sbyte)opcode == 0 ? 4 : 2; }
        return ((opcode >> 3) & 7, opcode & 7) switch
        {
            (2, _) => 2,
            (5 or 6, _) or (7, 0 or 2 or 3) => 4,
            (7, 1) => 6,
            _ => null
        };
    }

    // MOVEA to A7, LEA to A7, MOVE to or from USP, EXG with A7 and UNLK A7, which load a stack pointer.
    private static bool LoadsStack(ushort opcode)
    {
        bool movea = (opcode & 0xEFC0) == 0x2E40, lea = (opcode & 0xFFC0) == 0x4FC0;
        bool usp = (opcode & 0xFFF0) == 0x4E60, unlk = opcode == 0x4E5F;
        bool exgData = (opcode & 0xF1FF) == 0xC18F;
        bool exgAddress = (opcode & 0xF1F8) == 0xC148 && ((opcode & 7) == 7 || (opcode & 0x0E00) == 0x0E00);
        return movea || lea || usp || unlk || exgData || exgAddress;
    }

    // MOVEM from memory other than (A7)+ with A7, bit 15 of its register list word, among the registers it loads.
    private bool MovesIntoStackPointer(ushort opcode, uint pc, bool supervisor) =>
        (opcode & 0xFF80) == 0x4C80 && (opcode & 0x3F) != PullFromStack && (Word(pc + 2, supervisor) & 0x8000) != 0;

    /// <inheritdoc/>
    protected override bool Intact(in CallFrame frame) =>
        Long((uint)frame.Slot, frame.Stack == SupervisorStack) == frame.Return;

    // Pushes the frame an exception stacked, returning where its stacked PC says, on the supervisor stack.
    private void Exception(in DebugFrame caller, int slot, bool interrupt)
    {
        slot &= (int)Mask;
        Calls.Push(caller, Long((uint)slot, supervisor: true), SupervisorStack, slot, interrupt);
    }

    private ushort Word(uint address, bool supervisor) =>
        (ushort)((_peek(address & Mask, supervisor) << 8) | _peek((address + 1) & Mask, supervisor));

    private uint Long(uint address, bool supervisor) =>
        (uint)((Word(address, supervisor) << 16) | Word(address + 2, supervisor)) & Mask;

    private static ushort Word(IDebugMemory memory, uint address) =>
        (ushort)((memory.Peek(address & Mask) << 8) | memory.Peek((address + 1) & Mask));
}
