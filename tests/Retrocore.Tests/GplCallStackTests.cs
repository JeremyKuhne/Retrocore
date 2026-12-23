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
        _calls.ReturnTarget().Should().Be((0x2003, Empty));
        _calls.Frames(At(0x3000, Empty + 2)).Select(frame => frame.ProgramCounter).Should().Equal(0x3000, 0x2000);
        ulong identity = _calls.Innermost ?? 0;
        _calls.Watch(identity);

        Store(Empty + 2, 0x2004);
        _calls.Complete(At(0x3000, Empty + 2), At(0x3002, Empty + 2), Fetch);
        _calls.Depth().Should().Be(1);
        _calls.ReturnTarget().Should().Be((0x2004, Empty));
        _calls.Ending(identity).Should().BeNull();

        _calls.Complete(At(0x3002, Empty + 2), At(0x2004, Empty), Return);
        _calls.Depth().Should().Be(0);
        _calls.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  A subroutine that drops its return address, to return to its caller's caller, is lost where it drops it.
    /// </summary>
    [TestMethod]
    public void DroppedCallsAreLost()
    {
        Store(Empty + 2, 0x2003);
        _calls.Complete(At(0x2000, Empty), At(0x3000, Empty + 2), Call);
        Store(Empty + 4, 0x3003);
        _calls.Complete(At(0x3000, Empty + 2), At(0x4000, Empty + 4), Call);
        ulong inner = _calls.Innermost ?? 0;
        _calls.Watch(inner);
        _calls.Complete(At(0x4000, Empty + 4), At(0x4002, Empty + 2), Decrement);
        _calls.Ending(inner).Should().Be(FrameEnding.Lost);
        _calls.Depth().Should().Be(1);
        _calls.Complete(At(0x4002, Empty + 2), At(0x2003, Empty), Return);
        _calls.Depth().Should().Be(0);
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
        Store(Empty + 4, 0x2006);
        _calls.Complete(At(0x2003, Empty + 2), At(0x3000, Empty + 4), Call);
        _calls.Depth().Should().Be(1);
        _calls.Reset();
        _calls.Depth().Should().Be(0);
        _calls.ReturnTarget().Should().BeNull();
    }

    private void Store(int address, int value)
    {
        _memory[address] = (byte)(value >> 8);
        _memory[address + 1] = (byte)value;
    }

    private static DebugFrame At(uint address, int stack) => new() { ProgramCounter = address, StackPointer = stack };
}
