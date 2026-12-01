// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Pio8155
{
    /// <summary>
    ///  Captures the chip's state.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Snapshot CaptureState() => new(this);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, without calling the machine's callbacks: the machine restores
    ///  what they drove with its own state.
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
        _command = snapshot.Command;
        _portA = snapshot.PortA;
        _portB = snapshot.PortB;
        _countLow = snapshot.CountLow;
        _countHigh = snapshot.CountHigh;
        _runCount = snapshot.RunCount;
        _runMode = snapshot.RunMode;
        _remaining = snapshot.Remaining;
        _running = snapshot.Running;
        _reload = snapshot.Reload;
        _stopAfterTerminal = snapshot.StopAfterTerminal;
        _terminalCount = snapshot.TerminalCount;
        _pulse = snapshot.Pulse;
        _output = snapshot.Output;
        PortCInput = snapshot.PortCInput;
        PortAInput = snapshot.PortAInput;
        PortBInput = snapshot.PortBInput;
    }
}
