// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

internal sealed partial class DiskIIDrive
{
    /// <summary>
    ///  A drive's captured head and timing: where the head is over the disk, how far into the next bit cell, and its
    ///  noise and write state. The disk itself is the drive's medium, which is not captured.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  How far into the next bit cell the head is.
        /// </summary>
        internal ulong Fraction;

        /// <summary>
        ///  The noise generator's state.
        /// </summary>
        internal uint Random;

        /// <summary>
        ///  The last four bits read.
        /// </summary>
        internal int HeadWindow;

        /// <summary>
        ///  Whether a transition was written in this cell.
        /// </summary>
        internal bool WriteFlux;

        /// <summary>
        ///  Whether this cell is being written.
        /// </summary>
        internal bool Writing;

        /// <summary>
        ///  The clocks since the last transition an IWM wrote.
        /// </summary>
        internal int IwmClocks;

        /// <summary>
        ///  The quarter track the head is over.
        /// </summary>
        internal int QuarterTrack;

        /// <summary>
        ///  The bit the head is over.
        /// </summary>
        internal int BitPosition;

        /// <summary>
        ///  The stepper rotor's position.
        /// </summary>
        internal int Rotor;
    }
}
