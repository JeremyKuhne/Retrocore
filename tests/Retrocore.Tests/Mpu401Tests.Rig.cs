// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

public partial class Mpu401Tests
{
    /// <summary>
    ///  A unit with a host that waits as the manual's routines do.
    /// </summary>
    private sealed class Rig
    {
        /// <summary>
        ///  Makes a unit.
        /// </summary>
        /// <param name="tracksClocks">Whether what was sent has MIDI's clocks in it.</param>
        internal Rig(bool tracksClocks = false) => Unit = new(ClockRate.FromHertz(Second))
        {
            Transmitted = value =>
            {
                if (tracksClocks || value != 0xF8) { Sent.Add(value); }
            }
        };

        /// <summary>
        ///  Gets the unit.
        /// </summary>
        internal Mpu401 Unit { get; }

        /// <summary>
        ///  Gets what MIDI OUT sent.
        /// </summary>
        internal List<byte> Sent { get; } = [];

        /// <summary>
        ///  Sends a command, reads its acknowledge and sends its data.
        /// </summary>
        /// <param name="command">The command.</param>
        /// <param name="data">The data.</param>
        internal void Command(byte command, params ReadOnlySpan<byte> data)
        {
            WaitToWrite();
            Unit.WriteCommand(command);
            Read().Should().Be(Acknowledge);
            Data(data);
        }

        /// <summary>
        ///  Sends data.
        /// </summary>
        /// <param name="data">The data.</param>
        internal void Data(params ReadOnlySpan<byte> data)
        {
            foreach (byte value in data)
            {
                WaitToWrite();
                Unit.WriteData(value);
            }

            WaitToWrite();
        }

        /// <summary>
        ///  Waits for a byte and reads it.
        /// </summary>
        /// <returns>The byte.</returns>
        internal byte Read()
        {
            for (int time = 0; time < 1000; time++)
            {
                if ((Unit.Status & 0x80) == 0) { return Unit.ReadData(); }
                Unit.Advance(1);
            }

            throw new AssertFailedException("The unit sent nothing.");
        }

        /// <summary>
        ///  Reads what comes in the next millisecond.
        /// </summary>
        /// <returns>The bytes.</returns>
        internal byte[] ReadAll()
        {
            List<byte> bytes = [];
            for (int time = 0; time < 1000; time++)
            {
                if (Unit.Interrupt) { bytes.Add(Unit.ReadData()); }
                Unit.Advance(1);
            }

            return [.. bytes];
        }

        /// <summary>
        ///  Gives MIDI IN bytes.
        /// </summary>
        /// <param name="data">The bytes.</param>
        internal void Receive(params ReadOnlySpan<byte> data)
        {
            foreach (byte value in data) { Unit.Receive(value); }
            Unit.Advance(100);
        }

        private void WaitToWrite()
        {
            for (int time = 0; (Unit.Status & 0x40) != 0; time++)
            {
                if (time == 100_000) { throw new AssertFailedException("The unit takes nothing."); }
                Unit.Advance(1);
            }
        }
    }
}
