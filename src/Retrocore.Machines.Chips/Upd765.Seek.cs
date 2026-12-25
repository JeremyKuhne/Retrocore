// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765
{
    /// <summary>
    ///  A unit's seek or recalibrate.
    /// </summary>
    private sealed class Seek
    {
        /// <summary>
        ///  Gets or sets the cylinder the controller takes the heads to be on.
        /// </summary>
        internal byte Present { get; set; }

        /// <summary>
        ///  Gets the cylinder to go to.
        /// </summary>
        internal byte Target { get; private set; }

        /// <summary>
        ///  Gets the head the command named.
        /// </summary>
        internal int Head { get; private set; }

        /// <summary>
        ///  Gets whether the heads go to track 0 by its sensor.
        /// </summary>
        internal bool IsRecalibrate { get; private set; }

        /// <summary>
        ///  Gets or sets the steps taken.
        /// </summary>
        internal int Steps { get; set; }

        /// <summary>
        ///  Gets or sets when the next step or the end is due.
        /// </summary>
        internal long Due { get; set; } = long.MaxValue;

        /// <summary>
        ///  Gets the status it ended with.
        /// </summary>
        internal byte Status { get; private set; }

        /// <summary>
        ///  Gets whether it is under way.
        /// </summary>
        internal bool IsMoving => Due != long.MaxValue;

        /// <summary>
        ///  Gets whether it has ended and the program has not read its status.
        /// </summary>
        internal bool IsEnded { get; private set; }

        /// <summary>
        ///  Starts one.
        /// </summary>
        /// <param name="time">When to look at the heads first.</param>
        /// <param name="target">The cylinder.</param>
        /// <param name="head">The head.</param>
        /// <param name="recalibrate">Whether to go by the track 0 sensor.</param>
        internal void Start(long time, byte target, int head, bool recalibrate)
        {
            if (recalibrate) { Present = 0; }
            Target = target;
            Head = head;
            IsRecalibrate = recalibrate;
            Steps = 0;
            Due = time;
            IsEnded = false;
        }

        /// <summary>
        ///  Ends it.
        /// </summary>
        /// <param name="status">The status register 0 that says how.</param>
        internal void End(byte status)
        {
            Due = long.MaxValue;
            Status = status;
            IsEnded = true;
        }

        /// <summary>
        ///  Forgets it.
        /// </summary>
        internal void Clear()
        {
            Due = long.MaxValue;
            IsEnded = false;
        }
    }
}
