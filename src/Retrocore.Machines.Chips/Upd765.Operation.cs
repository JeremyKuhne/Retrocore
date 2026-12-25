// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765
{
    /// <summary>
    ///  The commands, by the low five bits of their first byte.
    /// </summary>
    private enum Operation
    {
        /// <summary>
        ///  Reads the sectors of a track in the order they pass.
        /// </summary>
        ReadTrack = 0x02,

        /// <summary>
        ///  Sets the step rate and the head load and unload times.
        /// </summary>
        Specify = 0x03,

        /// <summary>
        ///  Gives a drive's lines.
        /// </summary>
        SenseDrive = 0x04,

        /// <summary>
        ///  Writes sectors.
        /// </summary>
        WriteData = 0x05,

        /// <summary>
        ///  Reads sectors.
        /// </summary>
        ReadData = 0x06,

        /// <summary>
        ///  Moves a drive's heads to track 0.
        /// </summary>
        Recalibrate = 0x07,

        /// <summary>
        ///  Gives the cause of an interrupt.
        /// </summary>
        SenseInterrupt = 0x08,

        /// <summary>
        ///  Writes sectors with the deleted data mark.
        /// </summary>
        WriteDeleted = 0x09,

        /// <summary>
        ///  Gives the next ID field.
        /// </summary>
        ReadId = 0x0A,

        /// <summary>
        ///  Reads sectors with the deleted data mark.
        /// </summary>
        ReadDeleted = 0x0C,

        /// <summary>
        ///  Writes a track's ID and data fields.
        /// </summary>
        Format = 0x0D,

        /// <summary>
        ///  Moves a drive's heads to a cylinder.
        /// </summary>
        Seek = 0x0F,

        /// <summary>
        ///  Looks for a sector equal to the program's data.
        /// </summary>
        ScanEqual = 0x11,

        /// <summary>
        ///  Looks for a sector whose bytes are none of them more than the program's.
        /// </summary>
        ScanLowOrEqual = 0x19,

        /// <summary>
        ///  Looks for a sector whose bytes are none of them less than the program's.
        /// </summary>
        ScanHighOrEqual = 0x1D
    }
}
