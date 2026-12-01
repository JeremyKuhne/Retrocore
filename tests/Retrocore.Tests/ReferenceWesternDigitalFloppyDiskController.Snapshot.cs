// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

internal sealed partial class ReferenceWesternDigitalFloppyDiskController
{
    /// <summary>
    ///  The controller's state, the sector its command found, and its transfer buffers. A machine keeps it whole and
    ///  gives it back to <see cref="RestoreState"/>; only the controller reads what it holds.
    /// </summary>
    public readonly record struct Snapshot
    {
        /// <summary>
        ///  Initializes a new instance of the <see cref="Snapshot"/> struct.
        /// </summary>
        /// <param name="state">The registers, command and drive signals.</param>
        /// <param name="foundSector">The sector the command found, or null.</param>
        /// <param name="foundOn">The disk the sector was found on, or null.</param>
        /// <param name="buffer">The transfer buffer.</param>
        /// <param name="trackBytes">The bytes a Write Track has taken, or null when none is running.</param>
        internal Snapshot(
            State state,
            FloppySector? foundSector,
            FloppyDisk? foundOn,
            byte[] buffer,
            byte[]? trackBytes)
        {
            State = state;
            FoundSector = foundSector;
            FoundOn = foundOn;
            Buffer = buffer;
            TrackBytes = trackBytes;
        }

        /// <summary>
        ///  Gets the registers, command and drive signals.
        /// </summary>
        internal State State { get; }

        /// <summary>
        ///  Gets the sector the command found, or null.
        /// </summary>
        internal FloppySector? FoundSector { get; }

        /// <summary>
        ///  Gets the disk the sector was found on, or null.
        /// </summary>
        internal FloppyDisk? FoundOn { get; }

        /// <summary>
        ///  Gets the transfer buffer.
        /// </summary>
        internal byte[] Buffer { get; }

        /// <summary>
        ///  Gets the bytes a Write Track has taken, or null when none is running.
        /// </summary>
        internal byte[]? TrackBytes { get; }
    }
}
