// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Uart6402
{
    /// <summary>
    ///  Captures the UART's state.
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
        if (!snapshot.Valid)
        {
            throw new ArgumentException("A state from CaptureState is required.", nameof(snapshot));
        }

        Control = snapshot.Control;
        ReceiveData = snapshot.ReceiveData;
        HasData = snapshot.HasData;
        _overrun = snapshot.Overrun;
        _framingError = snapshot.FramingError;
        _parityError = snapshot.ParityError;
        _transmitBuffer = snapshot.TransmitBuffer;
        _transmitFull = snapshot.TransmitFull;
        _shiftData = snapshot.ShiftData;
        _shiftRemaining = snapshot.ShiftRemaining;
    }
}
