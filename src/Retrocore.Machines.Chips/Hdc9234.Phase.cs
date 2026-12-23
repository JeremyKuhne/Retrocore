// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Hdc9234
{
    /// <summary>
    ///  What the running command waits for.
    /// </summary>
    private enum Phase
    {
        /// <summary>
        ///  No command is running.
        /// </summary>
        Idle,

        /// <summary>
        ///  The end of a command that has nothing left to do.
        /// </summary>
        Finishing,

        /// <summary>
        ///  A drive to have settled, for a poll.
        /// </summary>
        Polling,

        /// <summary>
        ///  The next step of a restore.
        /// </summary>
        Restoring,

        /// <summary>
        ///  The next step of a seek.
        /// </summary>
        Stepping,

        /// <summary>
        ///  The heads to settle, before the command ends.
        /// </summary>
        Settling,

        /// <summary>
        ///  The heads to settle, before the first ID field is looked for.
        /// </summary>
        FindingId,

        /// <summary>
        ///  The first ID field to pass, which tells where the heads are.
        /// </summary>
        ReadingId,

        /// <summary>
        ///  The heads to settle, before the desired sector is looked for.
        /// </summary>
        FindingSector,

        /// <summary>
        ///  The desired sector's ID field to pass.
        /// </summary>
        Verifying,

        /// <summary>
        ///  The end of the data field a read reads.
        /// </summary>
        Transferring,

        /// <summary>
        ///  The end of the data field a write writes.
        /// </summary>
        Writing,

        /// <summary>
        ///  The end of the revolution a read track reads.
        /// </summary>
        ReadingTrack,

        /// <summary>
        ///  The end of the revolution a format writes.
        /// </summary>
        Formatting
    }
}
