// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Cassette
{
    /// <summary>
    ///  The cassette interface's signals and its place on the tape.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  Whether the motor relay is closed.
        /// </summary>
        public bool MotorOn;

        /// <summary>
        ///  Whether the tape is recording.
        /// </summary>
        public bool Recording;

        /// <summary>
        ///  Whether a pulse is latched for the CPU to read.
        /// </summary>
        public bool Latch;

        /// <summary>
        ///  The level last written to the cassette port.
        /// </summary>
        public int OutputLevel;

        /// <summary>
        ///  The cycles since power-on.
        /// </summary>
        public long Time;

        /// <summary>
        ///  The byte under the head.
        /// </summary>
        public int Byte;

        /// <summary>
        ///  The bit under the head.
        /// </summary>
        public int Bit;

        /// <summary>
        ///  The cycle the current cell started, or -1 between cells.
        /// </summary>
        public long CellStart;

        /// <summary>
        ///  Whether the current cell's data pulse is still to come.
        /// </summary>
        public bool DataPending;

        /// <summary>
        ///  The cycle of the recording's last clock pulse, or -1.
        /// </summary>
        public long LastClock;

        /// <summary>
        ///  Whether the recording's current cell has had its data pulse.
        /// </summary>
        public bool CellHasData;
    }
}
