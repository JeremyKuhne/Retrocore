// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class WesternDigitalFloppyDiskController
{
    /// <summary>
    ///  The controller's state, the sector its command found, and its transfer buffers.
    /// </summary>
    /// <param name="State">The registers, command and drive signals.</param>
    /// <param name="FoundSector">The sector the command found, or null.</param>
    /// <param name="FoundOn">The disk the sector was found on, or null.</param>
    /// <param name="Buffer">The transfer buffer.</param>
    /// <param name="TrackBytes">The bytes a Write Track has taken, or null when none is running.</param>
    internal readonly record struct Snapshot(
        State State,
        FloppySector? FoundSector,
        FloppyDisk? FoundOn,
        byte[] Buffer,
        byte[]? TrackBytes);
}
