// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Pio8155
{
    /// <summary>
    ///  An 8155's captured state, from <see cref="CaptureState"/>: its RAM, command and ports, its timer, and what
    ///  drives its ports from outside.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads. The callbacks the machine sets are its wiring, and are
    ///   not captured.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  A copy of the 256 bytes of RAM.
        /// </summary>
        internal readonly byte[] Ram;

        /// <summary>
        ///  The command register.
        /// </summary>
        internal readonly byte Command;

        /// <summary>
        ///  Port A's output latch.
        /// </summary>
        internal readonly byte PortA;

        /// <summary>
        ///  Port B's output latch.
        /// </summary>
        internal readonly byte PortB;

        /// <summary>
        ///  The timer's count's low byte as written.
        /// </summary>
        internal readonly byte CountLow;

        /// <summary>
        ///  The timer's count's high byte and mode as written.
        /// </summary>
        internal readonly byte CountHigh;

        /// <summary>
        ///  The count the timer runs with.
        /// </summary>
        internal readonly int RunCount;

        /// <summary>
        ///  The mode the timer runs in.
        /// </summary>
        internal readonly int RunMode;

        /// <summary>
        ///  How far the timer has left to count.
        /// </summary>
        internal readonly int Remaining;

        /// <summary>
        ///  Whether the timer runs.
        /// </summary>
        internal readonly bool Running;

        /// <summary>
        ///  Whether the timer reloads at its terminal count.
        /// </summary>
        internal readonly bool Reload;

        /// <summary>
        ///  Whether the timer stops after its terminal count.
        /// </summary>
        internal readonly bool StopAfterTerminal;

        /// <summary>
        ///  Whether the timer has reached its terminal count.
        /// </summary>
        internal readonly bool TerminalCount;

        /// <summary>
        ///  Whether the timer's output pulses.
        /// </summary>
        internal readonly bool Pulse;

        /// <summary>
        ///  The timer's output.
        /// </summary>
        internal readonly bool Output;

        /// <summary>
        ///  What drives port C from outside.
        /// </summary>
        internal readonly byte PortCInput;

        /// <summary>
        ///  What drives port A from outside.
        /// </summary>
        internal readonly byte PortAInput;

        /// <summary>
        ///  What drives port B from outside.
        /// </summary>
        internal readonly byte PortBInput;

        /// <summary>
        ///  Captures a chip's state.
        /// </summary>
        /// <param name="chip">The chip.</param>
        internal Snapshot(Pio8155 chip)
        {
            Ram = [.. chip._ram];
            Command = chip._command;
            PortA = chip._portA;
            PortB = chip._portB;
            CountLow = chip._countLow;
            CountHigh = chip._countHigh;
            RunCount = chip._runCount;
            RunMode = chip._runMode;
            Remaining = chip._remaining;
            Running = chip._running;
            Reload = chip._reload;
            StopAfterTerminal = chip._stopAfterTerminal;
            TerminalCount = chip._terminalCount;
            Pulse = chip._pulse;
            Output = chip._output;
            PortCInput = chip.PortCInput;
            PortAInput = chip.PortAInput;
            PortBInput = chip.PortBInput;
        }
    }
}
