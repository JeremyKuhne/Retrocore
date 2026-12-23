// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class WesternDigitalFloppyDiskController
{
    /// <summary>
    ///  The controller's registers, command and drive signals.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  Each drive's head cylinder.
        /// </summary>
        public DriveCylinders Cylinders;

        /// <summary>
        ///  The index pulse a machine without wired sensors supplies.
        /// </summary>
        public bool ExternalIndex;

        /// <summary>
        ///  The track 0 line a board with its sensor outside supplies.
        /// </summary>
        public bool TrackZeroLine;

        /// <summary>
        ///  Whether the machine holds the motor on.
        /// </summary>
        public bool MotorHeld;

        /// <summary>
        ///  The selected drive, or -1.
        /// </summary>
        public int Selected;

        /// <summary>
        ///  A bit for each drive whose door has opened since it was last selected.
        /// </summary>
        public int DoorsOpened;

        /// <summary>
        ///  The cycles the motor stays on.
        /// </summary>
        public int MotorCycles;

        /// <summary>
        ///  The index pulses until a WD1772 stops the motors, while none come.
        /// </summary>
        public int MotorPulses;

        /// <summary>
        ///  Whether a WD1772's spin-up sequence has completed since it started the motors.
        /// </summary>
        public bool SpunUp;

        /// <summary>
        ///  Whether a WD1772's immediate interrupt holds INTRQ.
        /// </summary>
        public bool InterruptLatched;

        /// <summary>
        ///  The disk's rotation, in cycles from the index.
        /// </summary>
        public long Rotation;

        /// <summary>
        ///  The status register.
        /// </summary>
        public byte Status;

        /// <summary>
        ///  The command register.
        /// </summary>
        public byte Command;

        /// <summary>
        ///  Whether the status reads as a Type I command's.
        /// </summary>
        public bool TypeOne;

        /// <summary>
        ///  Whether double density is selected.
        /// </summary>
        public bool DoubleDensity;

        /// <summary>
        ///  Whether a data request is pending.
        /// </summary>
        public bool Request;

        /// <summary>
        ///  The command's phase.
        /// </summary>
        public Phase Phase;

        /// <summary>
        ///  The cycles left in the phase's wait.
        /// </summary>
        public int Wait;

        /// <summary>
        ///  The index pulses counted in the phase.
        /// </summary>
        public int IndexPulses;

        /// <summary>
        ///  Whether the index was seen last cycle.
        /// </summary>
        public bool WasIndex;

        /// <summary>
        ///  The next byte of the transfer buffer.
        /// </summary>
        public int Position;

        /// <summary>
        ///  The steps a seek has left.
        /// </summary>
        public int Steps;

        /// <summary>
        ///  The direction of the last step.
        /// </summary>
        public int Direction;

        /// <summary>
        ///  The track register.
        /// </summary>
        public byte Track;

        /// <summary>
        ///  The sector register.
        /// </summary>
        public byte Sector;

        /// <summary>
        ///  The data register.
        /// </summary>
        public byte Data;

        /// <summary>
        ///  The interrupt request line.
        /// </summary>
        public bool InterruptRequest;

        /// <summary>
        ///  The side selected.
        /// </summary>
        public int Side;

        /// <summary>
        ///  The generator of what weakly recorded data reads as.
        /// </summary>
        public uint Noise;
    }
}
