// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class DiskIIController
{
    /// <summary>
    ///  Captures the card's state: the sequencer, latches and switches, the motor and the countdown that stops it a
    ///  second after it is switched off, and each drive's head and timing.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Snapshot CaptureState() => new(this);

    /// <summary>
    ///  Gets whether the card has the firmware in it that it had when a state was captured, or has none in it still.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <returns>Whether the card's firmware is unchanged.</returns>
    public bool HasFirmwareOf(in Snapshot snapshot) => ReferenceEquals(_firmware, snapshot.Firmware);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, over the same disks and firmware.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <exception cref="ArgumentException">The snapshot is not from a card with as many drives.</exception>
    public void RestoreState(in Snapshot snapshot)
    {
        if (snapshot.Drives?.Length != _drives.Length)
        {
            throw new ArgumentException(
                "A state captured from a card with as many drives is required.", nameof(snapshot));
        }

        _selected = snapshot.Selected;
        _magnets = snapshot.Magnets;
        _state = snapshot.State;
        _latch = snapshot.Latch;
        _input = snapshot.Input;
        _pulse = snapshot.Pulse;
        _motorOff = snapshot.MotorOff;
        _motor = snapshot.Motor;
        _q6 = snapshot.Q6;
        _q7 = snapshot.Q7;
        _halfCycle = snapshot.HalfCycle;

        // Whether the stopped controller would stay as it is is worked out again on its next clock.
        _idleStable = _halfStable = false;
        for (int drive = 0; drive < _drives.Length; drive++)
        {
            _drives[drive].RestoreState(snapshot.Drives[drive]);
        }
    }
}
