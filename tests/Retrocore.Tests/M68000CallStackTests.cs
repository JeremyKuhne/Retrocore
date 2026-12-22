// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's 68000 call stack: calls, traps, exceptions and their returns on the user and supervisor stacks,
///  big-endian, with A7 at the last byte pushed and four-byte return addresses past 64K.
/// </summary>
[TestClass]
public class M68000CallStackTests
{
    // The stacks' tops, above 64K as the Lisa's are, and the status registers of each mode.
    private const uint UserTop = 0x07_F000;
    private const uint SystemTop = 0x06_0000;
    private const ushort User = 0x0000;
    private const ushort Supervisor = 0x2700;
    private const uint Code = 0x02_1000;
    private const uint Routine = 0x02_4000;
    private const uint Handler = 0xFE_0400;

    /// <summary>
    ///  <c>BSR.B</c>, <c>BSR.W</c>, <c>JSR (A0)</c>, <c>JSR d16(A0)</c>, <c>JSR abs.W</c> and <c>JSR abs.L</c> each
    ///  push a frame returning after them, and <c>RTS</c> pops it.
    /// </summary>
    /// <param name="bytes">The call.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x61, 0x10 })]
    [DataRow(new byte[] { 0x61, 0x00, 0x30, 0x00 })]
    [DataRow(new byte[] { 0x4E, 0x90 })]
    [DataRow(new byte[] { 0x4E, 0xA8, 0x00, 0x10 })]
    [DataRow(new byte[] { 0x4E, 0xB8, 0x40, 0x00 })]
    [DataRow(new byte[] { 0x4E, 0xB9, 0x00, 0x02, 0x40, 0x00 })]
    public void CallsPushAFrameThatRtsPops(byte[] bytes)
    {
        WideTestMemory memory = new();
        Set(memory, Code, bytes);
        uint back = Code + (uint)bytes.Length;
        SetLong(memory, UserTop - 4, back);
        M68000CallStack calls = Calls(memory);

        calls.Complete(Registers(Code, User, UserTop), Registers(Routine, User, UserTop - 4), M68000Sequence.Instruction);
        calls.ReturnTarget().Should().Be((back, (int)UserTop));

        Set(memory, Routine, 0x4E, 0x75);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(back, User, UserTop), M68000Sequence.Instruction);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A call whose stacked address is not the one after it, as a write the debugger can't see may leave, pushes
    ///  nothing.
    /// </summary>
    [TestMethod]
    public void CallWithAnotherStackedAddressPushesNothing()
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0x61, 0x10);
        SetLong(memory, UserTop - 4, Code + 4);
        M68000CallStack calls = Calls(memory);

        calls.Complete(Registers(Code, User, UserTop), Registers(Routine, User, UserTop - 4), M68000Sequence.Instruction);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>TRAP</c> from user mode is a call on the supervisor stack, returning after it; the user stack's calls are
    ///  suspended while its handler runs, and active again after <c>RTE</c> pops it.
    /// </summary>
    [TestMethod]
    public void TrapCallsOnTheSupervisorStack()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x4E, 0x41);
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Routine + 2);

        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Handler, Supervisor, UserTop - 4, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        calls.ReturnTarget().Should().Be((Routine + 2, (int)(UserTop - 4)));
        calls.InInterrupt().Should().BeFalse("a trap is a call to the system");
        calls.IsSuspended(2).Should().BeTrue("the user stack is not in use");

        Set(memory, Handler, 0x4E, 0x73);

        calls.Complete(
            Registers(Handler, Supervisor, UserTop - 4, SystemTop - 6),
            Registers(Routine + 2, User, UserTop - 4, SystemTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be((Code + 2, (int)UserTop));
        calls.IsSuspended(1).Should().BeFalse();
    }

    /// <summary>
    ///  A line A word, as the Macintosh's system calls are, is a call returning after it: the 68000 stacks the word's
    ///  own address, which the handler moves on before it returns with <c>RTS</c>.
    /// </summary>
    [TestMethod]
    public void LineAWordsCallTheSystem()
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0xA9, 0x75);
        SetWord(memory, SystemTop - 6, Supervisor);
        SetLong(memory, SystemTop - 4, Code);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, Supervisor, UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.ReturnTarget().Should().Be((Code + 2, (int)SystemTop));
        calls.IsInterrupted(1).Should().BeFalse("it is a call");

        // The handler moves the address on, drops SR and returns.
        SetLong(memory, SystemTop - 4, Code + 2);
        Set(memory, Handler, 0x54, 0x4F, 0x4E, 0x75);
        calls.Complete(
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            Registers(Handler + 2, Supervisor, UserTop, SystemTop - 4),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        calls.Complete(
            Registers(Handler + 2, Supervisor, UserTop, SystemTop - 4),
            Registers(Code + 2, Supervisor, UserTop, SystemTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A routine that pulls its return address into a register and drops its arguments, as Pascal's do, returns with
    ///  <c>JMP (A0)</c>, to the call's return address or past data in line after it, or by any way there; a switch's
    ///  routine ends with a <c>JMP</c> to the case.
    /// </summary>
    /// <param name="jump">The instruction it returns with.</param>
    /// <param name="skipped">How far past the return address it goes.</param>
    [TestMethod]
    [DataRow(0x4ED0, 0, DisplayName = "JMP (A0)")]
    [DataRow(0x4ED0, 4, DisplayName = "JMP (A0), past data")]
    [DataRow(0x4ED0, 0x400, DisplayName = "JMP (A0), to a switch's case")]
    [DataRow(0x4EE8, 2, DisplayName = "JMP 2(A0)")]
    [DataRow(0x4ED1, 0, DisplayName = "JMP (A1), to the address")]
    public void PulledReturnAddressHoldsTheCall(int jump, int skipped)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        ulong call = calls.Innermost ?? 0;
        calls.Watch(call);
        SetWord(memory, Routine, 0x205F);
        calls.Complete(
            Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop), M68000Sequence.Instruction);

        // Its arguments, eight bytes, come off, and it calls a routine of its own, over where they were.
        SetWord(memory, Routine + 2, 0x504F);
        calls.Complete(
            Registers(Routine + 2, User, UserTop),
            Registers(Routine + 4, User, UserTop + 8),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1, "the address is in A0");
        calls.IsSuspended(1).Should().BeFalse();
        Set(memory, Routine + 4, 0x61, 0x10);
        SetLong(memory, UserTop + 4, Routine + 6);
        calls.Complete(
            Registers(Routine + 4, User, UserTop + 8),
            Registers(Routine + 0x16, User, UserTop + 4),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        Set(memory, Routine + 0x16, 0x4E, 0x75);
        calls.Complete(
            Registers(Routine + 0x16, User, UserTop + 4),
            Registers(Routine + 6, User, UserTop + 8),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        calls.Ending(call).Should().BeNull();

        SetWord(memory, Routine + 6, (ushort)jump);
        SetWord(memory, Routine + 8, (ushort)skipped);
        M68000Registers holding = Registers(Routine + 6, User, UserTop + 8);
        holding.A0 = Code + 2 + (uint)(jump == 0x4ED0 ? skipped : 0);
        holding.A1 = Code + 2;
        calls.Complete(
            holding, Registers(Code + 2 + (uint)skipped, User, UserTop + 8), M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
        calls.Ending(call).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A return address pushed again from the register, or stored where A7 points, is popped by <c>RTS</c>, here
    ///  moved past data in line, so that only the pop tells the return; another value from the register is not the
    ///  address.
    /// </summary>
    /// <param name="store">The instruction: <c>MOVE.L A0,-(A7)</c> or <c>MOVE.L A0,(A7)</c>.</param>
    /// <param name="moved">How it moves A7.</param>
    [TestMethod]
    [DataRow(0x2F08, -4)]
    [DataRow(0x2E88, 0)]
    public void ReturnAddressGoesBackOnTheStack(int store, int moved)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetWord(memory, Routine, 0x205F);
        calls.Complete(
            Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop), M68000Sequence.Instruction);

        // Another value, pushed and dropped.
        SetWord(memory, Routine + 2, 0x2F08);
        M68000Registers other = Registers(Routine + 2, User, UserTop);
        other.A0 = 0x1234;
        calls.Complete(other, Registers(Routine + 4, User, UserTop - 4), M68000Sequence.Instruction);
        SetWord(memory, Routine + 4, 0x584F);
        calls.Complete(
            Registers(Routine + 4, User, UserTop - 4),
            Registers(Routine + 6, User, UserTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        SetWord(memory, Routine + 6, 0x504F);
        calls.Complete(
            Registers(Routine + 6, User, UserTop),
            Registers(Routine + 8, User, UserTop + 8),
            M68000Sequence.Instruction);

        uint pointer = (uint)(UserTop + 8 + moved);
        SetWord(memory, Routine + 8, (ushort)store);
        SetLong(memory, pointer, Code + 6);
        M68000Registers address = Registers(Routine + 8, User, UserTop + 8);
        address.A0 = Code + 6;
        calls.Complete(address, Registers(Routine + 10, User, pointer), M68000Sequence.Instruction);
        calls.Depth().Should().Be(1);

        SetWord(memory, Routine + 10, 0x4E75);
        calls.Complete(
            Registers(Routine + 10, User, pointer), Registers(Code + 6, User, pointer + 4), M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A return address moved up the stack over the arguments is popped there.
    /// </summary>
    /// <param name="move">
    ///  The instruction: <c>MOVE.L (A7)+,(A7)</c>, <c>MOVE.L (A7)+,4(A7)</c> or <c>MOVE.L (A7),8(A7)</c>, the last as
    ///  the Macintosh's _StuffHex has it.
    /// </param>
    /// <param name="displacement">Its displacement.</param>
    /// <param name="pulled">What it pulls.</param>
    [TestMethod]
    [DataRow(0x2E9F, 0, 4)]
    [DataRow(0x2F5F, 4, 4)]
    [DataRow(0x2F57, 8, 0)]
    public void ReturnAddressMovesUpTheStack(int move, int displacement, int pulled)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetWord(memory, Routine, (ushort)move);
        SetWord(memory, Routine + 2, (ushort)displacement);
        uint after = UserTop - 4 + (uint)pulled;
        uint slot = after + (uint)displacement;
        SetLong(memory, slot, Code + 2);
        calls.Complete(
            Registers(Routine, User, UserTop - 4), Registers(Routine + 4, User, after), M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);

        // ADDA.W #n,A7 drops the arguments below it.
        SetWord(memory, Routine + 4, 0xDEFC);
        SetWord(memory, Routine + 6, (ushort)(slot - after));
        calls.Complete(
            Registers(Routine + 4, User, after), Registers(Routine + 8, User, slot), M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);

        SetWord(memory, Routine + 8, 0x4E75);
        calls.Complete(
            Registers(Routine + 8, User, slot), Registers(Code + 2, User, slot + 4), M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A <c>MOVEM</c> that pulls the arguments and the return address holds the call in the address's register, the
    ///  first or a later one of its list, and a push of that register, moved past data in line, puts it back.
    /// </summary>
    /// <param name="list">The list: <c>D0-D2</c>, or <c>D1/A0</c>.</param>
    /// <param name="skipped">The longs it pulls before the address.</param>
    /// <param name="push">What pushes the address: <c>MOVE.L D0,-(A7)</c> or <c>MOVE.L A0,-(A7)</c>.</param>
    [TestMethod]
    [DataRow(0x0007, 0, 0x2F00)]
    [DataRow(0x0102, 1, 0x2F08)]
    public void MultiplePullHoldsTheCall(int list, int skipped, int push)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        ulong call = calls.Innermost ?? 0;
        calls.Watch(call);
        uint top = UserTop - 4 - (uint)(4 * skipped);
        uint pulled = top + (uint)(4 * int.PopCount(list));
        SetWord(memory, Routine, 0x4CDF);
        SetWord(memory, Routine + 2, (ushort)list);
        calls.Complete(
            Registers(Routine, User, top), Registers(Routine + 4, User, pulled), M68000Sequence.Instruction);

        calls.Depth().Should().Be(1, "the address is in a register");

        // The System's _GetNextEvent takes everything off this way, and puts the address back for its RTS.
        SetWord(memory, Routine + 4, (ushort)push);
        SetLong(memory, pulled - 4, Code + 6);
        M68000Registers holding = Registers(Routine + 4, User, pulled);
        holding.D0 = holding.A0 = Code + 6;
        calls.Complete(holding, Registers(Routine + 6, User, pulled - 4), M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        SetWord(memory, Routine + 6, 0x4E75);
        calls.Complete(
            Registers(Routine + 6, User, pulled - 4), Registers(Code + 6, User, pulled), M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
        calls.Ending(call).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A routine that has written a result over its return address returns with <c>JMP (A0)</c> to where it went, the
    ///  result on top of the stack; the jump with the address still there is not a return.
    /// </summary>
    /// <param name="written">Whether the result is over the address.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ResultOverTheReturnAddressReturns(bool written)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        ulong call = calls.Innermost ?? 0;
        calls.Watch(call);
        if (written) { SetLong(memory, UserTop - 4, 0x1234); }
        SetWord(memory, Routine, 0x4ED0);
        calls.Complete(
            Registers(Routine, User, UserTop - 4), Registers(Code + 2, User, UserTop - 4), M68000Sequence.Instruction);

        calls.Depth().Should().Be(written ? 0 : 1);
        calls.Ending(call).Should().Be(written ? FrameEnding.Returned : null);
    }

    /// <summary>
    ///  A loop that pushes the address of the data after a <c>BSR</c> and pulls it into a register never returns to it:
    ///  each pass's call takes the place of the last one's.
    /// </summary>
    [TestMethod]
    public void HeldCallIsLostWhenItIsMadeAgain()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x61, 0x10);
        SetLong(memory, UserTop - 8, Routine + 2);
        SetWord(memory, Routine + 0x12, 0x205F);
        for (int pass = 0; pass < 3; pass++)
        {
            calls.Complete(
                Registers(Routine, User, UserTop - 4),
                Registers(Routine + 0x12, User, UserTop - 8),
                M68000Sequence.Instruction);

            ulong call = calls.Innermost ?? 0;
            calls.Watch(call);
            calls.Complete(
                Registers(Routine + 0x12, User, UserTop - 8),
                Registers(Routine + 0x14, User, UserTop - 4),
                M68000Sequence.Instruction);

            calls.Depth().Should().Be(2);
            calls.Ending(call).Should().BeNull();
        }
    }

    /// <summary>
    ///  A <c>BSR</c> over data pushes the data's address for a routine called just past it, which takes the address off
    ///  as its argument, by a pull or not, while its own return address is in a register: that ends the <c>BSR</c>'s
    ///  frame, and not the routine's.
    /// </summary>
    /// <param name="take">
    ///  What takes it off: <c>MOVEA.L (A7)+,A0</c>, <c>ADDQ.W #4,A7</c> or <c>LEA 4(A7),A7</c>.
    /// </param>
    [TestMethod]
    [DataRow(0x205F)]
    [DataRow(0x584F)]
    [DataRow(0x4FEF)]
    public void ArgumentPushedByCallEndsAlone(int take)
    {
        // The BSR at Code goes to the code just past ten bytes of data, which calls the routine.
        const uint Past = Code + 12;
        WideTestMemory memory = new();
        Set(memory, Code, 0x61, 0x0A);
        SetLong(memory, UserTop - 4, Code + 2);
        M68000CallStack calls = Calls(memory);
        calls.Complete(Registers(Code, User, UserTop), Registers(Past, User, UserTop - 4), M68000Sequence.Instruction);
        ulong data = calls.Innermost ?? 0;
        SetWord(memory, Past, 0x4E90);
        SetLong(memory, UserTop - 8, Past + 2);
        calls.Complete(
            Registers(Past, User, UserTop - 4), Registers(Routine, User, UserTop - 8), M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        ulong call = calls.Innermost ?? 0;
        SetWord(memory, Routine, 0x225F);
        calls.Complete(
            Registers(Routine, User, UserTop - 8),
            Registers(Routine + 2, User, UserTop - 4),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        SetWord(memory, Routine + 2, (ushort)take);
        SetWord(memory, Routine + 4, 4);
        uint next = Routine + (take == 0x4FEF ? 6u : 4u);
        calls.Complete(
            Registers(Routine + 2, User, UserTop - 4),
            Registers(next, User, UserTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        calls.Innermost.Should().Be(call).And.NotBe(data);

        calls.Watch(call);
        SetWord(memory, next, 0x4ED1);
        calls.Complete(
            Registers(next, User, UserTop), Registers(Past + 2, User, UserTop), M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
        calls.Ending(call).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A call held in a register is lost with the call that made it, as when a program leaves by loading A7 and the
    ///  next one uses the stack.
    /// </summary>
    [TestMethod]
    public void HeldCallIsLostWithItsCaller()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x61, 0x10);
        SetLong(memory, UserTop - 8, Routine + 2);
        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Routine + 0x12, User, UserTop - 8),
            M68000Sequence.Instruction);

        SetWord(memory, Routine + 0x12, 0x205F);
        calls.Complete(
            Registers(Routine + 0x12, User, UserTop - 8),
            Registers(Routine + 0x14, User, UserTop - 4),
            M68000Sequence.Instruction);

        // MOVEA.L A6,A7 leaves the caller suspended, until a call from elsewhere takes its place.
        SetWord(memory, Routine + 0x14, 0x2E4E);
        calls.Complete(
            Registers(Routine + 0x14, User, UserTop - 4),
            Registers(Routine + 0x16, User, UserTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        Set(memory, Routine + 0x16, 0x61, 0x10);
        SetLong(memory, UserTop - 4, Routine + 0x18);
        calls.Complete(
            Registers(Routine + 0x16, User, UserTop),
            Registers(Routine + 0x28, User, UserTop - 4),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
    }

    /// <summary>
    ///  A routine that holds its return address in a register, and pulls the address of data that its own <c>BSR</c>
    ///  pushed into another, returns through its own, or puts it back for <c>RTS</c>.
    /// </summary>
    /// <param name="pushes">Whether it pushes the address, past data in line, and returns with <c>RTS</c>.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void HeldRoutineReturnsPastAHeldCall(bool pushes)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        ulong call = calls.Innermost ?? 0;
        calls.Watch(call);
        SetWord(memory, Routine, 0x225F);
        calls.Complete(
            Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop), M68000Sequence.Instruction);

        Set(memory, Routine + 2, 0x61, 0x04);
        SetLong(memory, UserTop - 4, Routine + 4);
        calls.Complete(
            Registers(Routine + 2, User, UserTop),
            Registers(Routine + 8, User, UserTop - 4),
            M68000Sequence.Instruction);

        SetWord(memory, Routine + 8, 0x205F);
        calls.Complete(
            Registers(Routine + 8, User, UserTop - 4),
            Registers(Routine + 10, User, UserTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        M68000Registers holding = Registers(Routine + 10, User, UserTop);
        holding.A0 = Routine + 4;
        holding.A1 = Code + 2;
        if (pushes)
        {
            holding.A1 = Code + 6;
            SetWord(memory, Routine + 10, 0x2F09);
            SetLong(memory, UserTop - 4, Code + 6);
            calls.Complete(holding, Registers(Routine + 12, User, UserTop - 4), M68000Sequence.Instruction);
            calls.Depth().Should().Be(1);
            SetWord(memory, Routine + 12, 0x4E75);
            calls.Complete(
                Registers(Routine + 12, User, UserTop - 4),
                Registers(Code + 6, User, UserTop),
                M68000Sequence.Instruction);
        }
        else
        {
            SetWord(memory, Routine + 10, 0x4ED1);
            calls.Complete(holding, Registers(Code + 2, User, UserTop), M68000Sequence.Instruction);
        }

        calls.Depth().Should().Be(0);
        calls.Ending(call).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A trap's handler that holds the return address in a register, and leaves supervisor mode, returns with
    ///  <c>JMP (A0)</c> on the user stack.
    /// </summary>
    [TestMethod]
    public void HeldTrapReturnsInUserMode()
    {
        WideTestMemory memory = new();
        SetWord(memory, Code, 0x4E41);
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Code + 2);
        M68000CallStack calls = Calls(memory);
        calls.Complete(
            Registers(Code, User, UserTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        ulong call = calls.Innermost ?? 0;
        calls.Watch(call);
        calls.Complete(
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            Registers(Handler + 2, Supervisor, UserTop, SystemTop - 4),
            M68000Sequence.Instruction);

        SetWord(memory, Handler + 2, 0x205F);
        calls.Complete(
            Registers(Handler + 2, Supervisor, UserTop, SystemTop - 4),
            Registers(Handler + 4, Supervisor, UserTop, SystemTop),
            M68000Sequence.Instruction);

        calls.Ending(call).Should().BeNull();
        SetWord(memory, Handler + 4, 0x4ED0);
        calls.Complete(
            Registers(Handler + 4, User, UserTop, SystemTop),
            Registers(Code + 2, User, UserTop, SystemTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
        calls.Ending(call).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A pull of a result that the routine wrote over its return address is not of the address, and ends the call.
    /// </summary>
    [TestMethod]
    public void PulledResultHoldsNothing()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetLong(memory, UserTop - 4, 0x1234);
        SetWord(memory, Code + 2, 0x261F);
        calls.Complete(
            Registers(Code + 2, User, UserTop - 4), Registers(Code + 4, User, UserTop), M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A routine that pulls its own return address is running, so a call it made that is still held is lost.
    /// </summary>
    [TestMethod]
    public void PullLosesTheHeldCallsItMade()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        ulong call = calls.Innermost ?? 0;
        Set(memory, Routine, 0x61, 0x10);
        SetLong(memory, UserTop - 8, Routine + 2);
        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Routine + 0x12, User, UserTop - 8),
            M68000Sequence.Instruction);

        SetWord(memory, Routine + 0x12, 0x205F);
        calls.Complete(
            Registers(Routine + 0x12, User, UserTop - 8),
            Registers(Routine + 0x14, User, UserTop - 4),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        SetWord(memory, Routine + 0x14, 0x225F);
        calls.Complete(
            Registers(Routine + 0x14, User, UserTop - 4),
            Registers(Routine + 0x16, User, UserTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        calls.Innermost.Should().Be(call);
    }

    /// <summary>
    ///  A call whose address is in a register is lost once the call that made it returns.
    /// </summary>
    [TestMethod]
    public void HeldCallEndsWithItsCaller()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x61, 0x10);
        SetLong(memory, UserTop - 8, Routine + 2);
        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Routine + 0x12, User, UserTop - 8),
            M68000Sequence.Instruction);

        ulong inner = calls.Innermost ?? 0;
        calls.Watch(inner);
        SetWord(memory, Routine + 0x12, 0x205F);
        calls.Complete(
            Registers(Routine + 0x12, User, UserTop - 8),
            Registers(Routine + 0x14, User, UserTop - 4),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);

        SetWord(memory, Routine + 0x14, 0x4E75);
        calls.Complete(
            Registers(Routine + 0x14, User, UserTop - 4),
            Registers(Code + 2, User, UserTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
        calls.Ending(inner).Should().Be(FrameEnding.Lost);
    }

    /// <summary>
    ///  An interrupt's or a trace's sequence pushes an interrupt's frame, returning to the instruction it comes before.
    /// </summary>
    /// <param name="sequence">The sequence.</param>
    [TestMethod]
    [DataRow(M68000Sequence.Interrupt)]
    [DataRow(M68000Sequence.Trace)]
    public void InterruptsPushAnInterruptFrame(M68000Sequence sequence)
    {
        WideTestMemory memory = new();
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Code);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, User, UserTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            sequence);

        calls.ReturnTarget().Should().Be((Code, (int)UserTop));
        calls.InInterrupt().Should().BeTrue();
        calls.IsInterrupted(1).Should().BeTrue();
        (calls.IsInterrupted(0), calls.IsInterrupted(2)).Should().Be((false, false), "there are no such callers");
    }

    /// <summary>
    ///  An address or bus error pushes fourteen bytes, with the stacked PC ten above SSP.
    /// </summary>
    [TestMethod]
    public void FaultsStackTheirProgramCounterTenUp()
    {
        WideTestMemory memory = new();
        SetLong(memory, SystemTop - 4, Code + 6);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, Supervisor, UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 14),
            M68000Sequence.Fault);

        calls.ReturnTarget().Should().Be((Code + 6, (int)SystemTop));
    }

    /// <summary>
    ///  An instruction that takes an exception, such as an illegal opcode, interrupts itself on the supervisor stack.
    /// </summary>
    [TestMethod]
    public void ExceptionsInstructionsTakeInterruptThem()
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0x4A, 0xFC);
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Code);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, User, UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.ReturnTarget().Should().Be((Code, (int)UserTop));
        calls.InInterrupt().Should().BeTrue();
    }

    /// <summary>
    ///  <c>CHK</c> sets flags and a division by zero clears C before they trap, so the stacked SR's flags differ from
    ///  the instruction's; they interrupt it all the same, returning after it.
    /// </summary>
    /// <param name="bytes">The instruction.</param>
    /// <param name="flags">The flags before the instruction.</param>
    /// <param name="stacked">The flags the instruction stacks.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x41, 0x81 }, 0x0000, 0x0008)]
    [DataRow(new byte[] { 0x80, 0xFC, 0x00, 0x00 }, 0x0001, 0x0000)]
    public void TrapsThatSetFlagsInterruptTheInstruction(byte[] bytes, int flags, int stacked)
    {
        WideTestMemory memory = new();
        Set(memory, Code, bytes);
        uint after = Code + (uint)bytes.Length;
        SetWord(memory, SystemTop - 6, (ushort)(User | stacked));
        SetLong(memory, SystemTop - 4, after);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, (ushort)(User | flags), UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.ReturnTarget().Should().Be((after, (int)UserTop));
        calls.InInterrupt().Should().BeTrue();
    }

    /// <summary>
    ///  <c>MOVEM</c> from memory with A7 in its list loads A7, which ends no call, unless it reads from
    ///  <c>(A7)+</c>, which leaves A7 past what it read; a rise that is no load pops the call,
    ///  as words do; a long pull of the address into another register holds it.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    /// <param name="list">The register list word: bit 15 is A7.</param>
    /// <param name="depth">The calls left.</param>
    [TestMethod]
    [DataRow(0x4CD0, 0x8000, 1)]
    [DataRow(0x4CDF, 0x8000, 0)]
    [DataRow(0x4C9F, 0x00FF, 0)]
    public void MovemIntoA7LoadsIt(int opcode, int list, int depth)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetWord(memory, Routine, (ushort)opcode);
        SetWord(memory, Routine + 2, (ushort)list);
        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Routine + 4, User, UserTop + 0x40),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(depth);
    }

    /// <summary>
    ///  A push of six bytes in supervisor mode that are not SR and a PC, as <c>MOVEM.W</c> of three registers makes,
    ///  is no exception, even when the first word has SR's system byte.
    /// </summary>
    /// <param name="first">The first word pushed.</param>
    [TestMethod]
    [DataRow(0x1234)]
    [DataRow(0x2712)]
    public void SixBytesThatAreNotStatusAreNoException(int first)
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0x48, 0xA7, 0xE0, 0x00);
        SetWord(memory, SystemTop - 6, (ushort)first);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, Supervisor, UserTop, SystemTop),
            Registers(Code + 4, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>MOVEA.L</c>, <c>MOVEA.W</c>, <c>LEA</c>, <c>MOVE USP</c>, <c>EXG</c> and <c>UNLK</c> to A7 load it, which
    ///  ends no call: a frame then off the stack is suspended.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    [TestMethod]
    [DataRow(0x2E48)]
    [DataRow(0x3E48)]
    [DataRow(0x4FF9)]
    [DataRow(0x4FD0)]
    [DataRow(0x4E6F)]
    [DataRow(0xCF48)]
    [DataRow(0xC18F)]
    [DataRow(0x4E5F)]
    public void LoadsOfTheStackPointerSuspendTheCalls(int opcode)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetWord(memory, Routine, (ushort)opcode);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop + 0x100), M68000Sequence.Instruction);
        calls.Depth().Should().Be(1);
        calls.IsSuspended(1).Should().BeTrue();
    }

    /// <summary>
    ///  <c>ADDQ</c> that drops a return address off the stack ends its call, as a pull does.
    /// </summary>
    [TestMethod]
    public void AddqPastTheReturnAddressEndsTheCall()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x58, 0x8F);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop), M68000Sequence.Instruction);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A reset forgets every call.
    /// </summary>
    [TestMethod]
    public void ResetForgetsTheCalls()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(0xFE_00F6, Supervisor, 0, 0x480), M68000Sequence.Reset);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>CallAt</c> gives each call's target and length: a register's target as 0, and <c>TRAP</c>'s vector address.
    /// </summary>
    /// <param name="bytes">The instruction.</param>
    /// <param name="target">Its target.</param>
    /// <param name="length">Its length.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x61, 0x10 }, 0x02_1012u, 2)]
    [DataRow(new byte[] { 0x61, 0xFE }, 0x02_1000u, 2)]
    [DataRow(new byte[] { 0x61, 0x00, 0x30, 0x00 }, 0x02_4002u, 4)]
    [DataRow(new byte[] { 0x4E, 0x90 }, 0u, 2)]
    [DataRow(new byte[] { 0x4E, 0xB0, 0x10, 0x00 }, 0u, 4)]
    [DataRow(new byte[] { 0x4E, 0xB8, 0x80, 0x00 }, 0xFF_8000u, 4)]
    [DataRow(new byte[] { 0x4E, 0xB9, 0x00, 0xFE, 0x01, 0x00 }, 0xFE_0100u, 6)]
    [DataRow(new byte[] { 0x4E, 0xBA, 0xFF, 0xFE }, 0x02_1000u, 4)]
    [DataRow(new byte[] { 0x4E, 0x4F }, 0xBCu, 2)]
    public void CallAtGivesTargetsAndLengths(byte[] bytes, uint target, int length)
    {
        WideTestMemory memory = new();
        Set(memory, Code, bytes);
        M68000CallStack.CallAt(memory, Code).Should().Be((target, length));
    }

    /// <summary>
    ///  <c>CallAt</c> finds no call in other instructions, such as <c>BRA</c> and <c>JMP</c>.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    [TestMethod]
    [DataRow(0x6010)]
    [DataRow(0x4ED0)]
    [DataRow(0x4E75)]
    public void CallAtFindsNoCallInOthers(int opcode)
    {
        WideTestMemory memory = new();
        SetWord(memory, Code, (ushort)opcode);
        M68000CallStack.CallAt(memory, Code).Should().BeNull();
    }

    // A stack whose user code at Code has called Routine with BSR.B, returning to Code + 2.
    private static M68000CallStack Called(WideTestMemory memory)
    {
        Set(memory, Code, 0x61, 0x10);
        SetLong(memory, UserTop - 4, Code + 2);
        M68000CallStack calls = Calls(memory);
        calls.Complete(Registers(Code, User, UserTop), Registers(Routine, User, UserTop - 4), M68000Sequence.Instruction);
        calls.Depth().Should().Be(1);
        return calls;
    }

    private static M68000CallStack Calls(WideTestMemory memory) => new((address, _) => memory.Bytes[address]);

    private static M68000Registers Registers(uint pc, ushort status, uint user, uint system = SystemTop) => new()
    {
        ProgramCounter = pc,
        StatusRegister = status,
        UserStackPointer = user,
        SupervisorStackPointer = system
    };

    private static void Set(WideTestMemory memory, uint address, params byte[] bytes) =>
        bytes.CopyTo(memory.Bytes, (int)address);

    private static void SetWord(WideTestMemory memory, uint address, ushort value) =>
        Set(memory, address, (byte)(value >> 8), (byte)value);

    private static void SetLong(WideTestMemory memory, uint address, uint value)
    {
        SetWord(memory, address, (ushort)(value >> 16));
        SetWord(memory, address + 2, (ushort)value);
    }
}
