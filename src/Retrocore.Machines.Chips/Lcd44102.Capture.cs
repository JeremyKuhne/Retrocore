// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Lcd44102
{
    /// <summary>
    ///  Captures the driver's state.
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
        if (snapshot.Ram is null)
        {
            throw new ArgumentException("A state from CaptureState is required.", nameof(snapshot));
        }

        snapshot.Ram.CopyTo(_ram, 0);
        _page = snapshot.Page;
        _column = snapshot.Column;
        _output = snapshot.Output;
        DisplayOn = snapshot.DisplayOn;
        CountUp = snapshot.CountUp;
        StartPage = snapshot.StartPage;
    }
}
