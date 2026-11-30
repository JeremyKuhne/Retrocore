// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class DiskIIController
{
    /// <summary>
    ///  A Disk II card's captured state, from <see cref="CaptureState"/>: its sequencer, latches and switches, the
    ///  motor and its spin-down, each drive's head and timing, and the firmware it had in.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> and <see cref="HasFirmwareOf"/> read. The disks are the
    ///   drives' media and are not captured.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  The selected drive.
        /// </summary>
        internal readonly int Selected;

        /// <summary>
        ///  The stepper's four phases.
        /// </summary>
        internal readonly byte Magnets;

        /// <summary>
        ///  The sequencer's state.
        /// </summary>
        internal readonly byte State;

        /// <summary>
        ///  The data latch.
        /// </summary>
        internal readonly byte Latch;

        /// <summary>
        ///  The data to write.
        /// </summary>
        internal readonly byte Input;

        /// <summary>
        ///  The read pulse being stretched.
        /// </summary>
        internal readonly int Pulse;

        /// <summary>
        ///  The cycles left before the motor stops, once switched off.
        /// </summary>
        internal readonly int MotorOff;

        /// <summary>
        ///  Whether the motor turns.
        /// </summary>
        internal readonly bool Motor;

        /// <summary>
        ///  The Q6 switch.
        /// </summary>
        internal readonly bool Q6;

        /// <summary>
        ///  The Q7 switch, write mode.
        /// </summary>
        internal readonly bool Q7;

        /// <summary>
        ///  Whether a half clock has run.
        /// </summary>
        internal readonly bool HalfCycle;

        /// <summary>
        ///  Each drive's head and timing.
        /// </summary>
        internal readonly DiskIIDrive.State[] Drives;

        /// <summary>
        ///  The firmware the card had in, if any.
        /// </summary>
        internal readonly DiskIIFirmware? Firmware;

        /// <summary>
        ///  Captures a card's state.
        /// </summary>
        /// <param name="card">The card.</param>
        internal Snapshot(DiskIIController card)
        {
            Selected = card._selected;
            Magnets = card._magnets;
            State = card._state;
            Latch = card._latch;
            Input = card._input;
            Pulse = card._pulse;
            MotorOff = card._motorOff;
            Motor = card._motor;
            Q6 = card._q6;
            Q7 = card._q7;
            HalfCycle = card._halfCycle;
            Drives = [.. card._drives.Select(drive => drive.CaptureState())];
            Firmware = card._firmware;
        }
    }
}
