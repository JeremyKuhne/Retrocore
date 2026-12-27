// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What a <see cref="Z80Dma"/> does with the bus.
/// </summary>
internal enum Z80DmaPhase
{
    /// <summary>
    ///  Watches RDY.
    /// </summary>
    Idle,

    /// <summary>
    ///  RDY was active, so BUSREQ goes low in the next clock.
    /// </summary>
    Ready,

    /// <summary>
    ///  Waits for BUSACK, and for three clocks from it.
    /// </summary>
    Requesting,

    /// <summary>
    ///  In the source's cycle.
    /// </summary>
    Reading,

    /// <summary>
    ///  In the destination's cycle.
    /// </summary>
    Writing,

    /// <summary>
    ///  Holds the bus in continuous mode while RDY is inactive.
    /// </summary>
    Suspended,

    /// <summary>
    ///  Done with the bus: BUSREQ goes high in the next clock.
    /// </summary>
    Finished,

    /// <summary>
    ///  Waits for the CPU to take the bus back.
    /// </summary>
    Releasing
}
