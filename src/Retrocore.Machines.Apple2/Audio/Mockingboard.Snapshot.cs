// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Apple2;

public sealed partial class Mockingboard
{
    /// <summary>
    ///  A Mockingboard's captured state, from <see cref="CaptureState"/>: its clock, its VIAs and sound chips, and how
    ///  far its lazy timing has run.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  The card clock's count.
        /// </summary>
        internal readonly long ClockCycles;

        /// <summary>
        ///  The card clock's next event.
        /// </summary>
        internal readonly long ClockNextEvent;

        /// <summary>
        ///  The left VIA's state.
        /// </summary>
        internal readonly Via6522.State LeftVia;

        /// <summary>
        ///  The right VIA's state.
        /// </summary>
        internal readonly Via6522.State RightVia;

        /// <summary>
        ///  Whether the VIAs request an interrupt, as last looked at.
        /// </summary>
        internal readonly bool InterruptRequested;

        /// <summary>
        ///  The left sound chip's state.
        /// </summary>
        internal readonly Ay38910.Snapshot LeftAy;

        /// <summary>
        ///  The right sound chip's state.
        /// </summary>
        internal readonly Ay38910.Snapshot RightAy;

        /// <summary>
        ///  The left sound chip's last control lines.
        /// </summary>
        internal readonly int LeftControl;

        /// <summary>
        ///  The right sound chip's last control lines.
        /// </summary>
        internal readonly int RightControl;

        /// <summary>
        ///  The clock count the sound chips have run to.
        /// </summary>
        internal readonly long AyCycle;

        /// <summary>
        ///  Whether the sound chips have run to the clock's count.
        /// </summary>
        internal readonly bool AysAtClock;

        /// <summary>
        ///  Whether the output has been read since the last cycle.
        /// </summary>
        internal readonly bool OutputRead;

        /// <summary>
        ///  Whether <see cref="CaptureState"/> made the snapshot.
        /// </summary>
        internal readonly bool Captured;

        /// <summary>
        ///  Captures a card's state.
        /// </summary>
        /// <param name="board">The card.</param>
        internal Snapshot(Mockingboard board)
        {
            ClockCycles = board._clock.Cycles;
            ClockNextEvent = board._clock.NextEvent;
            LeftVia = board._leftVia.CaptureState();
            RightVia = board._rightVia.CaptureState();
            InterruptRequested = board._interruptRequested;
            LeftAy = board._leftAy.CaptureState();
            RightAy = board._rightAy.CaptureState();
            LeftControl = board._leftControl;
            RightControl = board._rightControl;
            AyCycle = board._ayCycle;
            AysAtClock = board._aysAtClock;
            OutputRead = board._outputRead;
            Captured = true;
        }
    }
}
