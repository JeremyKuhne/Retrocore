// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Rtc1990
{
    /// <summary>
    ///  A clock's captured state, from <see cref="CaptureState"/>: its command and shift register, its timing pulse,
    ///  and the time it keeps.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads. The time is the machine's, from the capture, not the host's
    ///   at the restore.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  The command in effect.
        /// </summary>
        internal readonly int Command;

        /// <summary>
        ///  The command shifted in, waiting for the strobe.
        /// </summary>
        internal readonly int PendingCommand;

        /// <summary>
        ///  The strobe line.
        /// </summary>
        internal readonly bool Strobe;

        /// <summary>
        ///  The shift clock line.
        /// </summary>
        internal readonly bool Clock;

        /// <summary>
        ///  The shift register.
        /// </summary>
        internal readonly ulong Shift;

        /// <summary>
        ///  The timing pulse's half period, in cycles.
        /// </summary>
        internal readonly int TpHalfPeriod;

        /// <summary>
        ///  The cycles into the timing pulse's half period.
        /// </summary>
        internal readonly int TpCount;

        /// <summary>
        ///  The cycles into the second.
        /// </summary>
        internal readonly int SecondCount;

        /// <summary>
        ///  The second.
        /// </summary>
        internal readonly int Second;

        /// <summary>
        ///  The minute.
        /// </summary>
        internal readonly int Minute;

        /// <summary>
        ///  The hour.
        /// </summary>
        internal readonly int Hour;

        /// <summary>
        ///  The day of the month.
        /// </summary>
        internal readonly int Day;

        /// <summary>
        ///  The day of the week.
        /// </summary>
        internal readonly int Weekday;

        /// <summary>
        ///  The month.
        /// </summary>
        internal readonly int Month;

        /// <summary>
        ///  The timing pulse's level.
        /// </summary>
        internal readonly bool TimingPulse;

        /// <summary>
        ///  Whether <see cref="CaptureState"/> made the snapshot.
        /// </summary>
        internal readonly bool Captured;

        /// <summary>
        ///  Captures a clock's state.
        /// </summary>
        /// <param name="chip">The clock.</param>
        internal Snapshot(Rtc1990 chip)
        {
            Command = chip._command;
            PendingCommand = chip._pendingCommand;
            Strobe = chip._strobe;
            Clock = chip._clock;
            Shift = chip._shift;
            TpHalfPeriod = chip._tpHalfPeriod;
            TpCount = chip._tpCount;
            SecondCount = chip._secondCount;
            Second = chip._second;
            Minute = chip._minute;
            Hour = chip._hour;
            Day = chip._day;
            Weekday = chip._weekday;
            Month = chip._month;
            TimingPulse = chip.TimingPulse;
            Captured = true;
        }
    }
}
