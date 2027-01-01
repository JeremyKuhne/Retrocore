// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mpu401
{
    /// <summary>
    ///  One of the eight tracks: what it plays next, and when.
    /// </summary>
    private sealed class Track
    {
        /// <summary>
        ///  Gets or sets the divisions of the clock until then.
        /// </summary>
        internal int Counter { get; set; }

        /// <summary>
        ///  Gets or sets the message, or null.
        /// </summary>
        internal byte[]? Message { get; set; }

        /// <summary>
        ///  Gets or sets the mark, or 0.
        /// </summary>
        internal byte Mark { get; set; }

        /// <summary>
        ///  Gets or sets the status that a message without one takes, or 0.
        /// </summary>
        internal byte InputStatus { get; set; }

        /// <summary>
        ///  Forgets what comes next.
        /// </summary>
        internal void Clear()
        {
            Counter = 0;
            Message = null;
            Mark = 0;
        }
    }
}
