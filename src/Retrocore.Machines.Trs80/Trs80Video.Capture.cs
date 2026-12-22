// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Video
{
    /// <summary>
    ///  Captures the video's state: where the beam is, its memory, and what it has scanned for the frame.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() => new(
        new State
        {
            CycleInFrame = CycleInFrame,
            Frames = Frames,
            WideCharacters = WideCharacters
        },
        _ram.ToArray(),
        _scanned.ToArray(),
        _scannedWide.ToArray(),
        _snow.ToArray());

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        State state = snapshot.State;
        CycleInFrame = state.CycleInFrame;
        _scanLine = CycleInFrame / Trs80Timing.CyclesPerLine;
        _cycleInLine = CycleInFrame % Trs80Timing.CyclesPerLine;
        Frames = state.Frames;
        WideCharacters = state.WideCharacters;
        snapshot.Ram.CopyTo(_ram, 0);
        snapshot.Scanned.CopyTo(_scanned, 0);
        snapshot.ScannedWide.CopyTo(_scannedWide, 0);
        snapshot.SnowBytes.CopyTo(_snow, 0);
    }
}
