// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Checks shared call tracking for a stack with more than one return-address width.
/// </summary>
[TestClass]
public sealed class CallFramesTests
{
    private static bool AlwaysIntact(in CallFrame _) => true;

    /// <summary>
    ///  Pulling the low two bytes of a three-byte return address does not pop its frame.
    /// </summary>
    [TestMethod]
    public void FarReturnFrameSurvivesUntilItsBankByteIsPulled()
    {
        CallFrames frames = new(pageStack: false, pointsAtLastByte: false, intact: AlwaysIntact);
        DebugFrame caller = new() { ProgramCounter = 0x128000, StackPointer = 0x0102 };
        ulong identity = frames.Next;
        frames.Push(caller, 0x128004, stack: 0, slot: 0x0100, interrupt: false, returnBytes: 3, stackedReturn: 0x128003);
        frames.Watch(identity);

        frames.Moved(0x00FF, 0x0101, stack: 0, load: false);
        frames.Innermost.Should().Be(identity);
        frames.Ending(identity).Should().BeNull();

        frames.Moved(0x0101, 0x0102, stack: 0, load: false);
        frames.Innermost.Should().BeNull();
        frames.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  The physical pull span starts at S or S+1 according to the processor's stack-pointer convention.
    /// </summary>
    /// <param name="pointsAtLastByte">Whether S points at the last byte pushed.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PhysicalPullsFollowTheStackPointerConvention(bool pointsAtLastByte)
    {
        CallFrames frames = new(pageStack: false, pointsAtLastByte, intact: AlwaysIntact);
        ulong identity = frames.Next;
        frames.Push(caller: default, 0x8003, stack: 0, slot: 0x2000, interrupt: false);
        frames.Watch(identity);

        int before = pointsAtLastByte ? 0x2000 : 0x1FFF;
        frames.MovedBy(before, before + 1, movement: 1, stack: 0, wrapsPage: false, pushesFrame: false);
        frames.Ending(identity).Should().BeNull();
        frames.MovedBy(before + 1, before + 2, movement: 1, stack: 0, wrapsPage: false, pushesFrame: false);
        frames.Ending(identity).Should().Be(FrameEnding.Returned);
    }

    /// <summary>
    ///  Only writing a released return byte makes a later call's reuse of that slot displace the older frame.
    /// </summary>
    /// <param name="writesReleasedByte">Whether the data push writes the low return byte.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void PhysicalPushRestoresOnlyTheReturnBytesItWrites(bool writesReleasedByte)
    {
        CallFrames frames = new(pageStack: false, pointsAtLastByte: false, intact: AlwaysIntact) { AccessiblePage = 1 };
        ulong far = frames.Next;
        frames.Push(caller: default, 0x128004, stack: 0, slot: 0x01FF, interrupt: false, returnBytes: 3,
            stackedReturn: 0x128003, returnsLinearly: true);

        frames.Watch(far);
        frames.MovedBy(0x01FE, 0x01FF, movement: 1, stack: 0, wrapsPage: true, pushesFrame: false);
        if (writesReleasedByte)
        {
            frames.MovedBy(0x01FF, 0x01FE, movement: -1, stack: 0, wrapsPage: true, pushesFrame: false);
        }
        else
        {
            frames.MovedBy(0x01FF, 0x0100, movement: 1, stack: 0, wrapsPage: true, pushesFrame: false);
            // A linear push writes $0100 and $00FF, then normalizes S to the same $01FE.
            frames.MovedBy(0x0100, 0x01FE, movement: -2, stack: 0, wrapsPage: false, pushesFrame: false);
        }

        frames.Ending(far).Should().BeNull();
        frames.Loaded(0x01FE, 0x01FF, stack: 0, accessiblePage: 1);
        frames.MovedBy(0x01FF, 0x01FD, movement: -2, stack: 0, wrapsPage: true, pushesFrame: true);
        frames.Push(caller: default, 0x9003, stack: 0, slot: 0x01FE, interrupt: false);

        frames.Ending(far).Should().Be(writesReleasedByte ? FrameEnding.Lost : (FrameEnding?)null);
        frames.All.Should().HaveCount(writesReleasedByte ? 1 : 2);
    }

    /// <summary>
    ///  Near and far slots displace one another only if their saved bytes overlap.
    /// </summary>
    /// <param name="farFirst">Whether the existing frame uses the larger return slot.</param>
    /// <param name="overlap">Whether the far slot wraps into the near slot.</param>
    [TestMethod]
    [DataRow(true, true)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(false, false)]
    public void ReturnSlotsUseBothWidthsWhenCheckingForReplacement(bool farFirst, bool overlap)
    {
        CallFrames frames = new(pageStack: false, pointsAtLastByte: false, intact: AlwaysIntact);
        int farSlot = overlap ? 0xFFFE : 0xFFFD;
        ulong first = frames.Next;
        Push(farFirst);
        frames.Watch(first);
        Push(!farFirst);

        frames.TrackedSince(first + 1).Should().BeTrue();
        frames.All.Should().HaveCount(overlap ? 1 : 2);
        frames.Ending(first).Should().Be(overlap ? FrameEnding.Lost : (FrameEnding?)null);

        void Push(bool far)
        {
            if (far)
            {
                frames.Push(caller: default, 0x128004, stack: 0, farSlot, interrupt: false, returnBytes: 3, stackedReturn: 0x128003);
            }
            else
            {
                frames.Push(caller: default, 0x128003, stack: 0, slot: 0, interrupt: false);
            }
        }
    }

    /// <summary>
    ///  Restricting the stack to a page suspends a return slot that cannot be pulled in that mode.
    /// </summary>
    [TestMethod]
    public void LimitingTheStackToAPageSuspendsButDoesNotEndAFarFrame()
    {
        CallFrames frames = new(pageStack: false, pointsAtLastByte: false, intact: AlwaysIntact);
        DebugFrame caller = new() { StackPointer = 0x0200 };
        ulong identity = frames.Next;
        frames.Push(caller, 0x128004, stack: 0, slot: 0x01FE, interrupt: false, returnBytes: 3, stackedReturn: 0x128003);
        frames.Watch(identity);

        frames.AccessiblePage = 1;
        frames.Moved(0x01FD, 0x01FD, stack: 0, load: true);
        frames.IsSuspended(frames.All[0], 0x01FD, stack: 0).Should().BeTrue();
        frames.Ending(identity).Should().BeNull();

        frames.AccessiblePage = null;
        frames.IsSuspended(frames.All[0], 0x01FD, stack: 0).Should().BeFalse();
    }
}
