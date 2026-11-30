// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Bus
{
    /// <summary>
    ///  Captures the bus's state: its RAM, the Expansion Interface's clock, and each chip's state.
    /// </summary>
    /// <returns>The snapshot.</returns>
    /// <remarks>
    ///  <para>
    ///   The ROM is fixed and the printer's output stays sent, so neither is captured.
    ///  </para>
    /// </remarks>
    internal Snapshot CaptureState() => new(
        new State { Tick = _tick, Clock = _clock },
        _ram.ToArray(),
        Video.CaptureState(),
        Keyboard.CaptureState(),
        Cassette.CaptureState(),
        Disks.CaptureState());

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        _tick = snapshot.State.Tick;
        _clock = snapshot.State.Clock;
        snapshot.Ram.CopyTo(_ram, 0);
        Video.RestoreState(snapshot.Video);
        Keyboard.RestoreState(snapshot.Keyboard);
        Cassette.RestoreState(snapshot.Cassette);
        Disks.RestoreState(snapshot.Disks);
    }
}
