// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks a 68000's calls on its two stacks: <c>JSR</c>, <c>BSR</c>, <c>TRAP</c>, the line A words, the exceptions
///  instructions take, interrupts, traces and address and bus errors.
/// </summary>
/// <remarks>
///  <para>
///   The 68000 lowers A7, then writes, so A7 points at the last byte pushed, and stores words high byte first. Stack 0
///   is the user stack (USP) and stack 1 the supervisor stack (SSP); A7 is the one the S bit picks. A call lowers A7 by
///   four and leaves its return address at A7. An exception switches to the supervisor stack and pushes six bytes, SR
///   then the return PC, so PC is at SSP+2; an address or bus error pushes fourteen, with PC at SSP+10. A call ends as
///   <see cref="CallFrames"/> states, on its own stack: once an instruction other than a load of A7 moves that stack's
///   pointer past its return address (<c>RTS</c>, <c>RTR</c>, <c>RTE</c>, or an <c>ADDQ</c> that drops it).
///   <c>MOVEA</c> and <c>LEA</c> to A7, <c>MOVE USP</c>, <c>EXG</c> with A7, <c>UNLK A7</c> and <c>MOVEM</c> into A7
///   from memory other than <c>(A7)+</c> load a stack pointer, which ends no call; <c>MOVEM (A7)+</c> leaves A7 past
///   what it read, a pull. A frame on a stack not in use, such as the user stack while an interrupt's handler runs,
///   is suspended; its return address is read as its own mode reads it.
///  </para>
///  <para>
///   A word from <c>$A000</c> to <c>$AFFF</c> is no instruction, and systems such as the Macintosh's make their calls
///   with one. The 68000 stacks the word's own address, which the system's handler moves past the word, so the frame
///   returns after it. A handler that drops the address, as the Macintosh's does for a word that returns to its
///   routine's caller, ends the frame as it goes to the call's routine, as if the word were a jump. The Lisa's own
///   systems call with such a word and the rest of a routine's address after it, four bytes in all: their handler
///   pulls the word's address without moving it, which ends the frame there.
///  </para>
///  <para>
///   A routine that takes its arguments off the stack, as Pascal's do, often pulls its return address into a register
///   (<c>MOVEA.L (A7)+,An</c>, or a <c>MOVEM</c> with the arguments), drops the arguments, and returns with
///   <c>JMP (An)</c> or pushes the address again for <c>RTS</c>. Others copy the address and write a result over it,
///   or move it up over the arguments (<c>MOVE.L (A7)+,(A7)</c>, or <c>MOVE.L (A7),d16(A7)</c>). The frame lasts
///   until control goes back. A <c>BSR</c> over data, used to push the data's address, looks like a call. It ends as
///   the routine called just past the data takes the address off as its argument; but when the code there pulls it
///   into a register itself, it is held until the routine that made it returns or makes it again.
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
    // How far past a call its routine is taken to move the return address, over data in line after the call.
    private const uint InlineData = 0xFF;
    // Where A0 is in M68000Frames' registers and MOVEM's list, after D0-D7.
    private const int AddressRegisters = 8;
    private const uint LineAVector = 0x28;
    private const int LineALength = 2;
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
        int own = supervisor ? SupervisorStack : 0;
        int ownBefore = supervisor ? systemBefore : userBefore, ownAfter = supervisor ? systemAfter : userAfter;
        if (instruction)
        {
            FollowPull(ran, pc, own, ownBefore, ownAfter);
            if (!IsReturn(ran)) { DropArguments(own, ownBefore, ownAfter); }
        }

        if (userAfter != userBefore || _stack == 0) { Calls.Moved(userBefore, userAfter, stack: 0, load); }
        if (systemAfter != systemBefore || _stack == SupervisorStack)
        {
            Calls.Moved(systemBefore, systemAfter, SupervisorStack, load);
        }

        if (instruction) { FollowHeld(ran, before, after, own, ownAfter); }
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

        // An exception the instruction took: TRAP's and a line A word's are calls to the system, returning after it;
        // the others', such as CHK's, a division by zero's or an illegal opcode's, interrupt it.
        // A push of six bytes that are not SR and a PC, as MOVEM.W of three registers is, is not one. CHK sets flags
        // and a division by zero clears C before they trap, so only SR's system byte is compared; the stacked PC is
        // the instruction's own or the next one's, at most ten bytes on.
        uint stackedPc = Long((uint)(systemAfter + StackedProgramCounter), supervisor: true);
        bool exception = lowered == ExceptionFrame
            && _stack == SupervisorStack
            && !IsCall(ran)
            && (Word((uint)systemAfter, supervisor: true) & SystemByte) == (before.StatusRegister & SystemByte)
            && ((stackedPc - pc) & Mask) <= LongestInstruction;

        if (exception && IsLineA(ran))
        {
            int slot = (systemAfter + StackedProgramCounter) & (int)Mask;
            Calls.Push(caller, (pc + LineALength) & Mask, SupervisorStack, slot, interrupt: false);
            return;
        }

        if (exception)
        {
            Exception(caller, systemAfter + StackedProgramCounter, interrupt: !IsTrap(ran));
            return;
        }

        if (IsCall(ran) && ((ownBefore - ownAfter) & (int)Mask) == 4)
        {
            uint stored = Long((uint)ownAfter, supervisor);
            if (CallLength(ran) is { } length && stored == ((pc + (uint)length) & Mask))
            {
                Calls.Push(caller, stored, own, ownAfter, interrupt: false);
            }
        }
    }

    // Follows a pull of a return address into a register, alone or in a MOVEM, or a move of it up the stack.
    private void FollowPull(ushort opcode, uint pc, int stack, int before, int after)
    {
        int register = (opcode >> 9) & 7;
        if ((opcode & 0xF1FF) == 0x201F)
        {
            Hold(before, stack, register);
        }
        else if ((opcode & 0xF1FF) == 0x205F && register != 7)
        {
            Hold(before, stack, AddressRegisters + register);
        }
        else if (opcode == 0x4CDF)
        {
            // MOVEM's list has D0 in bit 0 to A7 in bit 15, and it reads them in that order.
            int list = Word(pc + 2, stack == SupervisorStack), slot = before;
            for (int i = 0; i < AddressRegisters + 7; i++)
            {
                if ((list & (1 << i)) == 0) { continue; }
                Hold(slot & (int)Mask, stack, i);
                slot += 4;
            }
        }
        else if (opcode == 0x2E9F)
        {
            Calls.Relocate(before, stack, after);
        }
        else if (opcode is 0x2F5F or 0x2F57 && (short)Word(pc + 2, stack == SupervisorStack) is >= 0 and var up)
        {
            // MOVE.L (A7)+,d16(A7), or MOVE.L (A7),d16(A7) with the arguments dropped after it.
            Calls.Relocate(before, stack, after + up);
        }
    }

    // Holds the call whose return address a pull took into a register, unless its routine wrote a result over it.
    private void Hold(int slot, int stack, int register)
    {
        foreach (CallFrame frame in Calls.All)
        {
            if (frame.Stack != stack || frame.Slot != slot || frame.HeldIn is not null) { continue; }
            if (!IsArgument(in frame) && Long((uint)slot, stack == SupervisorStack) - frame.Return <= InlineData)
            {
                Calls.Hold(slot, stack, register);
            }

            return;
        }
    }

    // Ends the frames taken for a BSR's push of an argument for the innermost call, as its routine, which holds its
    // return address in a register, takes them off the stack.
    private void DropArguments(int stack, int before, int after)
    {
        if (before == after || Calls.All.Count < 2 || Calls.All[^1].HeldIn is null) { return; }
        for (int i = Calls.All.Count - 2; i >= 0; i--)
        {
            CallFrame frame = Calls.All[i];
            bool dropped = frame.Stack == stack && frame.Slot >= before && frame.Slot < after;
            if (dropped && frame.HeldIn is null && IsArgument(in frame)) { Calls.Drop(i); }
        }
    }

    // Whether a frame is taken for no call, but a BSR over data that pushed the data's address for the innermost call,
    // as that call is held in a register and was made from just past the frame's return address.
    private bool IsArgument(in CallFrame frame)
    {
        CallFrame call = Calls.All[^1];
        return call.HeldIn is not null
            && call.Stack == frame.Stack
            && call.Identity != frame.Identity
            && call.Caller.ProgramCounter - frame.Return <= InlineData;
    }

    // Follows what a routine that holds its return address in a register does with it: a JMP through the register, or
    // anything that gets to the address, returns, and a push of it, or a store at A7, puts it back on the stack. The
    // address pushed may have moved on past data in line after the call; any other value is not the address. That
    // JMP ends the call whatever the value, as a compiler's switch routine goes to a case it finds in a table after
    // the call. The calls inside it that are still held never came back.
    private void FollowHeld(
        ushort opcode, in M68000Registers before, in M68000Registers after, int stack, int pointer)
    {
        if (Calls.All.Count == 0) { return; }
        if (Calls.All[^1].HeldIn is null)
        {
            FollowResult(opcode, after, stack, pointer);
            return;
        }

        uint target = after.ProgramCounter & Mask;
        bool jump = IsRegisterJump(opcode), store = (opcode & 0xFFF0) is 0x2F00 or 0x2E80;
        for (int i = Calls.All.Count - 1; i >= 0; i--)
        {
            CallFrame frame = Calls.All[i];
            if (frame.HeldIn is not int register) { return; }
            if (target == frame.Return || (jump && AddressRegisters + (opcode & 7) == register))
            {
                Calls.ReturnAt(i, pointer, stack);
                return;
            }

            if (!store || (opcode & 0xF) != register || stack != frame.Stack) { continue; }
            uint value = (uint)(M68000Frames.Of(before)[register] & Mask);
            if (value - frame.Return <= InlineData)
            {
                Calls.Release(i, pointer);
                return;
            }
        }
    }

    // Follows a routine that copied its return address, and wrote a result over it: it returns with a JMP to the
    // address, with the result on top of the stack.
    private void FollowResult(ushort opcode, in M68000Registers after, int stack, int pointer)
    {
        CallFrame frame = Calls.All[^1];
        bool returned = IsRegisterJump(opcode) && (after.ProgramCounter & Mask) == frame.Return;
        if (returned && frame.Stack == stack && pointer == frame.Slot && !Intact(in frame))
        {
            Calls.ReturnAt(Calls.All.Count - 1, pointer, stack);
        }
    }

    // JMP (An), d16(An) and d8(An,Xn).
    private static bool IsRegisterJump(ushort opcode) =>
        (opcode & 0xFFC0) == 0x4EC0 && ((opcode >> 3) & 7) is 2 or 5 or 6;

    /// <summary>
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory, as the 68000 reads it now.</param>
    /// <param name="address">The instruction's address.</param>
    /// <returns>
    ///  The target and length, the target 0 for a <c>JSR</c> whose target depends on a register, and the vector's
    ///  address for <c>TRAP</c> and a line A word; or null when the instruction is not a call.
    /// </returns>
    internal static (uint Target, int Length)? CallAt(IDebugMemory memory, uint address)
    {
        ushort opcode = Word(memory, address);
        uint next = (address + 2) & Mask;
        if (IsTrap(opcode)) { return ((uint)(0x80 + (4 * (opcode & 0xF))), 2); }
        if (IsLineA(opcode)) { return (LineAVector, LineALength); }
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

    // A word the 68000 takes the line 1010 emulator exception for.
    private static bool IsLineA(ushort opcode) => (opcode & 0xF000) == 0xA000;

    // RTE, RTS and RTR.
    private static bool IsReturn(ushort opcode) => opcode is 0x4E73 or 0x4E75 or 0x4E77;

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
