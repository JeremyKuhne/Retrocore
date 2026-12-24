// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  What phases 0 to 2 say to a <see cref="MacHardDisk20"/>, phase 0 in bit 0.
/// </summary>
internal enum MacHardDisk20Line
{
    /// <summary>
    ///  The Macintosh holds the transmission.
    /// </summary>
    Hold = 0,

    /// <summary>
    ///  The bytes go.
    /// </summary>
    Data = 1,

    /// <summary>
    ///  Nothing is under way.
    /// </summary>
    Idle = 2,

    /// <summary>
    ///  The Macintosh wants to send, or is about to receive, or has done so.
    /// </summary>
    Host = 3,

    /// <summary>
    ///  The disk is to start over.
    /// </summary>
    Reset = 4,

    /// <summary>
    ///  Asks what is connected: a hard disk has 0 on SENSE.
    /// </summary>
    IsFloppyDrive = 5,

    /// <summary>
    ///  Asks what is connected: a hard disk has 1 on SENSE.
    /// </summary>
    HasTwoSides = 6,

    /// <summary>
    ///  Asks what is connected: a hard disk has 1 on SENSE, as no drive at all has.
    /// </summary>
    IsNoDrive = 7
}
