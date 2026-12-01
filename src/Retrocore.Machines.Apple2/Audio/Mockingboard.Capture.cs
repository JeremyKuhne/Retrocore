// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Mockingboard
{
    /// <summary>
    ///  Captures the card's state as it stands, from its fields rather than through the members that read the chips,
    ///  which would bring their lazy timing to the clock's count.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Snapshot CaptureState() => new(this);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <exception cref="ArgumentException">The snapshot is not one <see cref="CaptureState"/> made.</exception>
    public void RestoreState(in Snapshot snapshot)
    {
        if (!snapshot.Captured)
        {
            throw new ArgumentException("A state from CaptureState is required.", nameof(snapshot));
        }

        _clock.Restore(snapshot.ClockCycles, snapshot.ClockNextEvent);
        _leftVia.RestoreState(snapshot.LeftVia);
        _rightVia.RestoreState(snapshot.RightVia);
        _interruptRequested = snapshot.InterruptRequested;
        _leftAy.RestoreState(snapshot.LeftAy);
        _rightAy.RestoreState(snapshot.RightAy);
        _leftControl = snapshot.LeftControl;
        _rightControl = snapshot.RightControl;
        _ayCycle = snapshot.AyCycle;
        _aysAtClock = snapshot.AysAtClock;
        _outputRead = snapshot.OutputRead;
    }
}
