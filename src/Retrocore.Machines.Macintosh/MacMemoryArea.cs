// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  What answers a Macintosh address (see <see cref="MacBus.Area"/>).
/// </summary>
public enum MacMemoryArea : byte
{
    /// <summary>
    ///  Nothing: the cycle ends as any other, and a read finds an undriven bus.
    /// </summary>
    None,

    /// <summary>
    ///  Main memory.
    /// </summary>
    Ram,

    /// <summary>
    ///  The ROM.
    /// </summary>
    Rom,

    /// <summary>
    ///  The serial controller, on the high byte of the bus.
    /// </summary>
    Scc,

    /// <summary>
    ///  The disk controller, on the low byte of the bus.
    /// </summary>
    Iwm,

    /// <summary>
    ///  The VIA, on the high byte of the bus.
    /// </summary>
    Via,

    /// <summary>
    ///  The clock phase bit the ROM checks as it starts.
    /// </summary>
    Phase,

    /// <summary>
    ///  The Macintosh Plus's and SE's SCSI controller, on the high byte of the bus.
    /// </summary>
    Scsi
}
