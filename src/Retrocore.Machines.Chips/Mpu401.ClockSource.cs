// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mpu401
{
    /// <summary>
    ///  What runs the unit's clock, in the order of commands <c>80h</c> to <c>82h</c>.
    /// </summary>
    private enum ClockSource
    {
        /// <summary>
        ///  The unit's own tempo.
        /// </summary>
        Internal,

        /// <summary>
        ///  The tone on a tape, which nothing here plays.
        /// </summary>
        Tape,

        /// <summary>
        ///  The clocks that MIDI IN gets.
        /// </summary>
        Midi
    }
}
