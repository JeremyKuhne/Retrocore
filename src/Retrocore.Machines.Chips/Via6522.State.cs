// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Via6522
{
    /// <summary>
    ///  A VIA's captured state, from <see cref="CaptureState"/>: its registers, pins, timers and shift register, and
    ///  how far its lazy timing has run.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads. A VIA on a machine's <see cref="CycleClock"/> does not
    ///   hold that clock's count, which the machine captures once for all its chips; a VIA with a clock of its own
    ///   holds it.
    ///  </para>
    /// </remarks>
    public struct State
    {
        /// <summary>
        ///  The output register B.
        /// </summary>
        internal byte Orb;

        /// <summary>
        ///  The output register A.
        /// </summary>
        internal byte Ora;

        /// <summary>
        ///  The data direction register B.
        /// </summary>
        internal byte Ddrb;

        /// <summary>
        ///  The data direction register A.
        /// </summary>
        internal byte Ddra;

        /// <summary>
        ///  The auxiliary control register.
        /// </summary>
        internal byte Acr;

        /// <summary>
        ///  The peripheral control register.
        /// </summary>
        internal byte Pcr;

        /// <summary>
        ///  The interrupt flags.
        /// </summary>
        internal byte Ifr;

        /// <summary>
        ///  The interrupts enabled.
        /// </summary>
        internal byte Ier;

        /// <summary>
        ///  What drives port A from outside.
        /// </summary>
        internal byte PortAInput;

        /// <summary>
        ///  What drives port B from outside.
        /// </summary>
        internal byte PortBInput;

        /// <summary>
        ///  Port A as last latched.
        /// </summary>
        internal byte LatchedA;

        /// <summary>
        ///  Port B as last latched.
        /// </summary>
        internal byte LatchedB;

        /// <summary>
        ///  Timer 1's latch.
        /// </summary>
        internal ushort T1Latch;

        /// <summary>
        ///  Timer 1's counter.
        /// </summary>
        internal ushort T1Counter;

        /// <summary>
        ///  Timer 2's latch.
        /// </summary>
        internal ushort T2Latch;

        /// <summary>
        ///  Timer 2's counter.
        /// </summary>
        internal ushort T2Counter;

        /// <summary>
        ///  Whether timer 1 has underflowed, and takes the latch in the next cycle.
        /// </summary>
        internal bool T1Reload;

        /// <summary>
        ///  Whether timer 1's last underflow set its flag.
        /// </summary>
        internal bool T1Flagged;

        /// <summary>
        ///  Whether timer 2's low byte, clocking the shift register, takes the latch in the next cycle.
        /// </summary>
        internal bool T2Reload;

        /// <summary>
        ///  Whether the auxiliary control register had timer 2 count PB6's pulses, not cycles, in the last cycle. Timer 2
        ///  counts cycles by it, so a cycle behind the register, but pulses by the register itself.
        /// </summary>
        internal bool T2CountsPulses;

        /// <summary>
        ///  Whether timer 1's underflow will set its flag.
        /// </summary>
        internal bool T1Armed;

        /// <summary>
        ///  Whether timer 2's underflow will set its flag.
        /// </summary>
        internal bool T2Armed;

        /// <summary>
        ///  Whether timer 1 is in the cycle after a load.
        /// </summary>
        internal bool T1Delay;

        /// <summary>
        ///  Whether timer 2 is in the cycle after a load.
        /// </summary>
        internal bool T2Delay;

        /// <summary>
        ///  Timer 1's PB7 output.
        /// </summary>
        internal bool TimerB7;

        /// <summary>
        ///  The CA1 pin.
        /// </summary>
        internal bool Ca1;

        /// <summary>
        ///  The CA2 pin.
        /// </summary>
        internal bool Ca2;

        /// <summary>
        ///  The CB1 pin.
        /// </summary>
        internal bool Cb1;

        /// <summary>
        ///  The CB2 pin.
        /// </summary>
        internal bool Cb2;

        /// <summary>
        ///  CA2's output level.
        /// </summary>
        internal bool Ca2Output;

        /// <summary>
        ///  CB2's output level.
        /// </summary>
        internal bool Cb2Output;

        /// <summary>
        ///  Whether CA2 is pulsing.
        /// </summary>
        internal bool Ca2Pulse;

        /// <summary>
        ///  Whether CB2 is pulsing.
        /// </summary>
        internal bool Cb2Pulse;

        /// <summary>
        ///  The shift register.
        /// </summary>
        internal byte Shift;

        /// <summary>
        ///  The bits shifted so far.
        /// </summary>
        internal int ShiftBits;

        /// <summary>
        ///  The cycles since the shift register's transfer started, or, a bit for each cycle, timer 2's underflows.
        /// </summary>
        internal int ShiftClock;

        /// <summary>
        ///  Whether the shift register is shifting.
        /// </summary>
        internal bool ShiftActive;

        /// <summary>
        ///  The serial clock level.
        /// </summary>
        internal bool SerialClock;

        /// <summary>
        ///  The count of output changes, which a restore takes back with the rest.
        /// </summary>
        internal uint OutputVersion;

        /// <summary>
        ///  The clock count the VIA has run to.
        /// </summary>
        internal long Cycle;

        /// <summary>
        ///  The clock count of its next event.
        /// </summary>
        internal long NextEvent;

        /// <summary>
        ///  Its own clock's count, if it keeps one.
        /// </summary>
        internal long ClockCycles;

        /// <summary>
        ///  Its own clock's next event, if it keeps one.
        /// </summary>
        internal long ClockNextEvent;

        /// <summary>
        ///  Whether the VIA keeps a clock of its own.
        /// </summary>
        internal bool OwnsClock;

        /// <summary>
        ///  Whether <see cref="CaptureState"/> made the state.
        /// </summary>
        internal bool Captured;
    }
}
