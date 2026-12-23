// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  GPL's calls, as its subroutine stack in the scratchpad shows them.
/// </summary>
[TestClass]
public sealed class GplCallStackTests
{
    private const byte Return = 0x00;
    private const byte Branch = 0x05;
    private const byte Call = 0x06;
    private const byte Fetch = 0x88;
    private const byte Decrement = 0x96;
    private const byte Parse = 0x0E;
    private const byte Continue = 0x10;
    private const byte BranchOnSet = 0x60;
    private const byte Store8 = 0xBC;
    private const byte SwitchGrom = 0xF8;
    private const byte ReturnGrom = 0x13;
    private const int Empty = 0x837E;

    private readonly byte[] _memory = new byte[0x10000];
    private readonly GplCallStack _calls;

    /// <summary>
    ///  Creates the stack over memory of its own.
    /// </summary>
    public GplCallStackTests() => _calls = new(address => _memory[address]);

    /// <summary>
    ///  A CALL makes a frame of its caller, a FETCH moves where it returns to, and RTN ends it as returned.
    /// </summary>
    [TestMethod]
    public void CallsReturn()
    {
        Store(Empty + 2, 0x2003);
        _calls.Complete(At(0x2000, Empty), At(0x3000, Empty + 2), Call);
        _calls.Depth().Should().Be(1);
        _calls.ReturnTarget().Should().Be((0x2003u, Empty));
        _calls.Frames(At(0x3000, Empty + 2)).Select(frame => frame.ProgramCounter).Should().Equal(0x3000, 0x2000);
        ulong identity = _calls.Innermost ?? 0;
        _calls.Watch(identity);

        Store(Empty + 2, 0x2004);
        _calls.Complete(At(0x3000, Empty + 2), At(0x3002, Empty + 2), Fetch);
        _calls.Depth().Should().Be(1);
        _calls.ReturnTarget().Should().Be((0x2004u, Empty));
        _calls.Ending(identity).Should().BeNull();

        _calls.Complete(At(0x3002, Empty + 2), At(0x2004, Empty), Return);
        _calls.Depth().Should().Be(0);
        _calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A subroutine that drops its return address, to return to its caller's caller, is suspended by the drop and lost
    ///  by the return.
    /// </summary>
    [TestMethod]
    public void DroppedCallsAreLost()
    {
        ulong inner = CallTwice();
        _calls.Complete(At(0x4000, Empty + 4), At(0x4002, Empty + 2), Decrement);
        _calls.Ending(inner).Should().BeNull();
        _calls.IsSuspended(1).Should().BeTrue();
        _calls.IsSuspended(2).Should().BeFalse();
        _calls.Complete(At(0x4002, Empty + 2), At(0x2003, Empty), Return);
        _calls.Ending(inner).Should().Be(FrameEnding.Lost);
        _calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A stack pointer that is saved, lowered and put back leaves the calls as they were; a call made while it is
    ///  lowered, or a change of a return address, loses those above.
    /// </summary>
    [TestMethod]
    public void AStackPointerCanComeBack()
    {
        ulong inner = CallTwice();
        _calls.Complete(At(0x4000, Empty + 4), At(0x4003, Empty), Store8);
        _calls.Depth().Should().Be(2);
        _calls.IsSuspended(2).Should().BeTrue();
        _calls.Complete(At(0x4003, Empty), At(0x4005, Empty), BranchOnSet);
        _calls.Complete(At(0x4005, Empty), At(0x4008, Empty + 4), Store8);
        _calls.IsSuspended(1).Should().BeFalse();
        _calls.Ending(inner).Should().BeNull();
        _calls.Complete(At(0x4008, Empty + 4), At(0x3003, Empty + 2), Return);
        _calls.Ending(inner).Should().Be(FrameEnding.Returned);

        inner = CallTwice();
        _calls.Complete(At(0x4000, Empty + 4), At(0x4003, Empty), Store8);
        Store(Empty + 2, 0x4006);
        _calls.Complete(At(0x4003, Empty), At(0x5000, Empty + 2), Call);
        _calls.Ending(inner).Should().Be(FrameEnding.Lost);
        _calls.Depth().Should().Be(1);
    }

    /// <summary>
    ///  PARSE is a call once the console ROM runs GPL for it, and comes back past its operand by a CONT.
    /// </summary>
    [TestMethod]
    public void ParseIsACall()
    {
        Store(Empty + 2, 0xA001);
        _calls.Complete(At(0x2000, Empty), At(0x4042, Empty + 2), Parse);
        _calls.Depth().Should().Be(1);
        _calls.ReturnTarget().Should().Be((0x2002u, Empty));
        ulong identity = _calls.Innermost ?? 0;
        _calls.Watch(identity);
        _calls.Complete(At(0x4050, Empty + 2), At(0x2002, Empty), Continue);
        _calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  SWGR stores the address after it and the set of GROMs it leaves, which RTGR takes off together.
    /// </summary>
    [TestMethod]
    public void SwitchingGromsIsACall()
    {
        Store(Empty + 2, 0x6004);
        Store(Empty + 4, 0x9800);
        _calls.Complete(At(0x6000, Empty), At(0x7000, Empty + 4), SwitchGrom);
        _calls.Depth().Should().Be(1);
        _calls.ReturnTarget().Should().Be((0x6004u, Empty));
        ulong identity = _calls.Innermost ?? 0;
        _calls.Watch(identity);
        _calls.Complete(At(0x7000, Empty + 4), At(0x6004, Empty), ReturnGrom);
        _calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  Something else on the stack, such as an address to go to by RTN, is no call; and a reset forgets them all.
    /// </summary>
    [TestMethod]
    public void OnlyReturnAddressesAreCalls()
    {
        Store(Empty + 2, 0x6010);
        _calls.Complete(At(0x2000, Empty), At(0x2003, Empty + 2), Branch);
        _calls.Depth().Should().Be(0);
        Store(Empty + 4, 0x2005);
        _calls.Complete(At(0x2003, Empty + 2), At(0x2004, Empty + 4), Store8);
        _calls.Depth().Should().Be(0, "GPL only raised the stack pointer to an old word");
        Store(Empty + 4, 0x2006);
        _calls.Complete(At(0x2003, Empty + 2), At(0x3000, Empty + 4), Call);
        _calls.Depth().Should().Be(1);
        _calls.Reset();
        _calls.Depth().Should().Be(0);
        _calls.ReturnTarget().Should().BeNull();
    }

    // A call from $2000 to $3000 and one from there to $4000, the inner one watched.
    private ulong CallTwice()
    {
        _calls.Reset();
        Store(Empty + 2, 0x2003);
        _calls.Complete(At(0x2000, Empty), At(0x3000, Empty + 2), Call);
        Store(Empty + 4, 0x3003);
        _calls.Complete(At(0x3000, Empty + 2), At(0x4000, Empty + 4), Call);
        ulong inner = _calls.Innermost ?? throw new AssertFailedException("No call.");
        _calls.Watch(inner);
        return inner;
    }

    private void Store(int address, int value)
    {
        _memory[address] = (byte)(value >> 8);
        _memory[address + 1] = (byte)value;
    }

    private static DebugFrame At(uint address, int stack) => new() { ProgramCounter = address, StackPointer = stack };
}
