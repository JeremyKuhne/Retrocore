// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's end of the connection to a Hard Disk 20, as the driver in the Plus's ROM has it, on the drives'
///  lines instead of the IWM's registers.
/// </summary>
/// <param name="drives">The drives, with the hard disk on the external drive port.</param>
internal sealed class MacHardDisk20Host(MacDrives drives)
{
    private const int Cell = 16;
    private const int GroupBytes = 7;
    private const int WireGroupBytes = 8;

    /// <summary>
    ///  Sets the phases, with the external drive port enabled.
    /// </summary>
    /// <param name="line">What phases 0 to 2 say.</param>
    internal void Go(MacHardDisk20Line line) => drives.SetLines((int)line, drive: 2);

    /// <summary>
    ///  Sends a message, whole groups of seven bytes with the sum after them.
    /// </summary>
    /// <param name="message">The message without its sum.</param>
    /// <param name="answerGroups">How many groups the answer may have.</param>
    /// <param name="holdAfter">How many groups go before a pause, or 0 for none.</param>
    /// <param name="error">What to add to the sum, to make it wrong.</param>
    internal void Send(byte[] message, int answerGroups, int holdAfter = 0, int error = 0)
    {
        byte[] bytes = [.. message, (byte)(error - message.Sum(value => value))];
        (bytes.Length % GroupBytes).Should().Be(0);
        Go(MacHardDisk20Line.Idle);
        drives.Sense.Should().BeTrue("it has nothing to say");
        Go(MacHardDisk20Line.Host);
        drives.Sense.Should().BeFalse("it is ready");
        Go(MacHardDisk20Line.Data);
        int groups = bytes.Length / GroupBytes;
        Put([0xAA, (byte)(groups | 0x80), (byte)(answerGroups | 0x80)]);
        for (int group = 0; group < groups; group++)
        {
            byte[] seven = [.. bytes.Skip(group * GroupBytes).Take(GroupBytes)];
            int low = 0x80;
            for (int index = 0; index < GroupBytes; index++) { low |= (seven[index] & 1) << index; }
            byte[] wire = [(byte)low, .. seven.Select(value => (byte)(0x80 | (value >> 1)))];
            if (group + 1 != holdAfter)
            {
                Put(wire);
                continue;
            }

            // The Macintosh stops after some of the group, but the group goes out, and bytes that aren't meant.
            Put(wire[..3]);
            Go(MacHardDisk20Line.Hold);
            drives.Sense.Should().BeFalse("the group isn't over");
            Put(wire[3..]);
            Put([0xFF, 0xFF]);
            drives.Sense.Should().BeTrue("it has the group");
            Go(MacHardDisk20Line.Data);
            Put([0xAA]);
        }

        Put([0, 0]);
        Go(MacHardDisk20Line.Host);
        drives.Sense.Should().BeTrue("it has the message");
        Go(MacHardDisk20Line.Idle);
    }

    /// <summary>
    ///  Receives an answer.
    /// </summary>
    /// <param name="groups">How many groups it has.</param>
    /// <param name="holdAfter">How many groups come before a pause, or 0 for none.</param>
    /// <returns>Its bytes, without the sum, which is right.</returns>
    internal byte[] Receive(int groups, int holdAfter = 0)
    {
        for (int tries = 0; drives.Sense; tries++)
        {
            tries.Should().BeLessThan(1000, "it answers");
            drives.Wait(clocks: 1000);
        }

        List<byte> wire = [];
        Go(MacHardDisk20Line.Host);
        Go(MacHardDisk20Line.Data);
        Get(1).Should().Equal(0xAA);
        if (holdAfter != 0)
        {
            wire.AddRange(Get(((holdAfter - 1) * WireGroupBytes) + 3));
            Go(MacHardDisk20Line.Hold);
            drives.Sense.Should().BeFalse("the group isn't over");
            wire.AddRange(Get(WireGroupBytes - 3));
            for (int cell = 0; cell < 100; cell++) { HasPulse().Should().BeFalse("it stops at the group's end"); }
            drives.Sense.Should().BeTrue("it has stopped");
            Go(MacHardDisk20Line.Data);
            Get(1).Should().Equal(0xAA);
        }

        wire.AddRange(Get((groups * WireGroupBytes) - wire.Count));
        for (int cell = 0; cell < 100; cell++) { HasPulse().Should().BeFalse("that was all"); }
        Go(MacHardDisk20Line.Host);
        drives.Sense.Should().BeTrue("that was all");
        Go(MacHardDisk20Line.Idle);

        byte[] bytes =
        [
            .. wire.Chunk(WireGroupBytes).SelectMany(group => Enumerable.Range(0, GroupBytes)
                .Select(index => (byte)((group[index] << 1) | (group[GroupBytes] >> index & 1))))
        ];

        (bytes.Sum(value => value) & 0xFF).Should().Be(0, "that is what the last byte is for");
        return bytes[..^1];
    }

    // Gets bytes, each of which starts with a 1.
    private byte[] Get(int count)
    {
        byte[] bytes = new byte[count];
        for (int index = 0; index < count; index++)
        {
            for (int cells = 0; !HasPulse(); cells++) { cells.Should().BeLessThan(100, "it sends"); }
            int value = 1;
            for (int bit = 0; bit < 7; bit++) { value = (value << 1) | (HasPulse() ? 1 : 0); }
            bytes[index] = (byte)value;
        }

        return bytes;
    }

    // Whether there is a pulse in the next cell.
    private bool HasPulse()
    {
        bool pulse = false;
        for (int passed = 0; passed < Cell && !pulse;) { passed += drives.Read(Cell - passed, out pulse); }
        return pulse;
    }

    private void Put(byte[] wire)
    {
        foreach (byte value in wire)
        {
            for (int bit = 7; bit >= 0; bit--) { drives.Write(Cell, transition: (value >> bit & 1) != 0); }
        }
    }
}
