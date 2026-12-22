// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

internal sealed partial class DiskIIDrive
{
    /// <summary>
    ///  Captures the drive's head and timing.
    /// </summary>
    /// <returns>The state.</returns>
    internal State CaptureState() => new()
    {
        Fraction = _fraction,
        Random = _random,
        HeadWindow = _headWindow,
        WriteFlux = _writeFlux,
        Writing = _writing,
        IwmClocks = _iwmClocks,
        QuarterTrack = QuarterTrack,
        BitPosition = BitPosition,
        Rotor = Rotor
    };

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, over the same disk.
    /// </summary>
    /// <param name="state">The state.</param>
    internal void RestoreState(in State state)
    {
        _fraction = state.Fraction;
        _random = state.Random;
        _headWindow = state.HeadWindow;
        _writeFlux = state.WriteFlux;
        _writing = state.Writing;
        _iwmClocks = state.IwmClocks;
        QuarterTrack = state.QuarterTrack;
        BitPosition = state.BitPosition;
        Rotor = state.Rotor;
    }
}
