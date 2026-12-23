// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Cassette
{
    /// <summary>
    ///  The deck's captured state, from <see cref="CaptureState"/>. The tape is the drive's medium, which is not
    ///  captured: the snapshot holds a reference to it, and the machine's restore refuses once the drive's tape has
    ///  changed. Playing a tape on the deck directly, or recording onto another tape, rather than through the drive, is
    ///  not watched.
    /// </summary>
    /// <param name="Tape">The tape in the deck.</param>
    /// <param name="SinceChange">The cycles since the level last changed.</param>
    /// <param name="UntilChange">The cycles until the level next changes.</param>
    /// <param name="Position">The half cycle the head is at.</param>
    /// <param name="Output">The level being recorded.</param>
    /// <param name="Level">The level being played.</param>
    /// <param name="Recorded">Whether anything has been recorded.</param>
    /// <param name="Mode">What the deck is doing.</param>
    /// <param name="Motor">Whether the motor runs.</param>
    internal readonly record struct Snapshot(
        Trs80Model100Tape? Tape,
        long SinceChange,
        long UntilChange,
        int Position,
        bool Output,
        bool Level,
        bool Recorded,
        TapeMode Mode,
        bool Motor);
}
