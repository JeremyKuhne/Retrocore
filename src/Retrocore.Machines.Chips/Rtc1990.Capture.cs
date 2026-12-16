// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Rtc1990
{
    /// <summary>
    ///  Captures the clock's state.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Snapshot CaptureState() => new(this);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, without calling the machine's callback: the machine restores
    ///  what the timing pulse drove with its own state.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <exception cref="ArgumentException">The snapshot is not one <see cref="CaptureState"/> made.</exception>
    public void RestoreState(in Snapshot snapshot)
    {
        if (!snapshot.Captured)
        {
            throw new ArgumentException("A state from CaptureState is required.", nameof(snapshot));
        }

        _command = snapshot.Command;
        _pendingCommand = snapshot.PendingCommand;
        _strobe = snapshot.Strobe;
        _clock = snapshot.Clock;
        _shift = snapshot.Shift;
        _tpHalfPeriod = snapshot.TpHalfPeriod;
        _tpCount = snapshot.TpCount;
        _secondCount = snapshot.SecondCount;
        _second = snapshot.Second;
        _minute = snapshot.Minute;
        _hour = snapshot.Hour;
        _day = snapshot.Day;
        _weekday = snapshot.Weekday;
        _month = snapshot.Month;
        TimingPulse = snapshot.TimingPulse;
    }
}
