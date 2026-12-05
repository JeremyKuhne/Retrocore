// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The far end of a serial line: characters go out at the line's rate, only when the receiver can take them,
///  counted in the caller's time units.
/// </summary>
[TestClass]
public class SerialSenderTests
{
    /// <summary>
    ///  Queued characters reach the receiver a character time apart.
    /// </summary>
    [TestMethod]
    public void CharactersGoOutOneCharacterTimeApart()
    {
        RecordingSerialLine line = new() { CyclesPerCharacter = 3 };
        SerialSender sender = new(line);
        sender.Send("ABC"u8);
        Assert.AreEqual(3, sender.Pending);

        List<int> times = [];
        for (int cycle = 0; cycle < 12; cycle++)
        {
            int before = line.Received.Count;
            sender.Advance(1);
            if (line.Received.Count != before) { times.Add(cycle); }
        }

        // Each character goes as the last one's three cycles end.
        CollectionAssert.AreEqual(new[] { 0, 3, 6 }, times);
        CollectionAssert.AreEqual("ABC"u8.ToArray(), line.Received);
        Assert.AreEqual(0, sender.Pending);
    }

    /// <summary>
    ///  A character waits until the receiver can take it.
    /// </summary>
    [TestMethod]
    public void ACharacterWaitsForTheReceiver()
    {
        RecordingSerialLine line = new() { CyclesPerCharacter = 1, CanReceive = false };
        SerialSender sender = new(line);
        sender.Send((byte)'X');
        for (int cycle = 0; cycle < 10; cycle++) { sender.Advance(1); }
        Assert.AreEqual(0, line.Received.Count);
        Assert.AreEqual(1, sender.Pending);

        line.CanReceive = true;
        sender.Advance(1);
        CollectionAssert.AreEqual(new byte[] { (byte)'X' }, line.Received);
    }

    /// <summary>
    ///  Time the line spends idle past the end of a character's time does not count toward the next character: after
    ///  a pause, two characters still go a character time apart.
    /// </summary>
    [TestMethod]
    public void IdleTimePastACharacterIsNotCounted()
    {
        RecordingSerialLine line = new() { CyclesPerCharacter = 4 };
        SerialSender sender = new(line);
        sender.Send((byte)'A');
        for (int cycle = 0; cycle < 20; cycle++) { sender.Advance(1); }

        sender.Send("BC"u8);
        sender.Advance(1);
        Assert.AreEqual(2, line.Received.Count);
        for (int cycle = 1; cycle < 4; cycle++) { sender.Advance(1); }
        Assert.AreEqual(2, line.Received.Count);
        sender.Advance(1);
        Assert.AreEqual(3, line.Received.Count);
    }

    /// <summary>
    ///  Time spent waiting, past the end of a character's time, for a receiver that cannot take the next does not
    ///  count toward the one after: once it takes one, the one after still waits a character time.
    /// </summary>
    [TestMethod]
    public void WaitingForTheReceiverIsNotCounted()
    {
        RecordingSerialLine line = new() { CyclesPerCharacter = 4 };
        SerialSender sender = new(line);
        sender.Send("ABC"u8);
        sender.Advance(1);
        line.CanReceive = false;
        for (int cycle = 1; cycle < 20; cycle++) { sender.Advance(1); }
        Assert.AreEqual(1, line.Received.Count);

        line.CanReceive = true;
        sender.Advance(1);
        Assert.AreEqual(2, line.Received.Count);
        for (int cycle = 1; cycle < 4; cycle++) { sender.Advance(1); }
        Assert.AreEqual(2, line.Received.Count);
        sender.Advance(1);
        Assert.AreEqual(3, line.Received.Count);
    }

    /// <summary>
    ///  The character time is counted in the caller's units.
    /// </summary>
    [TestMethod]
    public void TimeIsCountedInTheCallersUnits()
    {
        RecordingSerialLine line = new() { CyclesPerCharacter = 2 };
        SerialSender sender = new(line, unitsPerCycle: 4);
        sender.Send("AB"u8);

        // Two cycles of four units: A goes at 0, and B is due at 8, so it goes at the first step from then, 9.
        sender.Advance(3);
        sender.Advance(3);
        sender.Advance(3);
        Assert.AreEqual(1, line.Received.Count);
        sender.Advance(3);
        Assert.AreEqual(2, line.Received.Count);

        // The unit B went late is carried, so C is due at 16, not 17.
        sender.Send((byte)'C');
        sender.Advance(3);
        sender.Advance(1);
        Assert.AreEqual(2, line.Received.Count);
        sender.Advance(1);
        Assert.AreEqual(3, line.Received.Count);

        // Steps of 2 against a character time of 3 send at 0, 4, 6 and 10: due at 0, 3, 6 and 9, each at the first
        // step from then, so the gaps alternate and the rate holds.
        RecordingSerialLine odd = new() { CyclesPerCharacter = 3 };
        SerialSender steps = new(odd);
        steps.Send("ABCD"u8);
        List<int> times = [];
        for (int time = 0; time < 12; time += 2)
        {
            int before = odd.Received.Count;
            steps.Advance(2);
            if (odd.Received.Count != before) { times.Add(time); }
        }

        CollectionAssert.AreEqual(new[] { 0, 4, 6, 10 }, times);
    }

    /// <summary>
    ///  Clearing forgets what is queued; the character on the line finishes its time.
    /// </summary>
    [TestMethod]
    public void ClearForgetsWhatIsQueued()
    {
        RecordingSerialLine line = new() { CyclesPerCharacter = 5 };
        SerialSender sender = new(line);
        sender.Send("HELLO"u8);
        sender.Advance(1);
        sender.Clear();
        Assert.AreEqual(0, sender.Pending);

        // The H's five cycles still pass before the next character, sent after the clear, goes.
        sender.Send((byte)'!');
        for (int cycle = 1; cycle < 5; cycle++) { sender.Advance(1); }
        CollectionAssert.AreEqual(new byte[] { (byte)'H' }, line.Received);
        sender.Advance(1);
        CollectionAssert.AreEqual(new byte[] { (byte)'H', (byte)'!' }, line.Received);
    }
}
