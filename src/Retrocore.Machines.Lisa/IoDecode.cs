// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  What answers an address in the Lisa's I/O space.
/// </summary>
internal enum IoDecode : byte
{
    /// <summary>
    ///  Nothing yet: the cycle ends in a bus error.
    /// </summary>
    None,

    /// <summary>
    ///  An expansion slot, empty: reads <c>$FFFF</c>.
    /// </summary>
    Slot,

    /// <summary>
    ///  The floppy disk controller's shared RAM, <c>$C000</c>-<c>$C7FF</c>, a byte at each odd address.
    /// </summary>
    FloppyRam,

    /// <summary>
    ///  The I/O board's keyboard VIA, <c>$DC00</c>-<c>$DFFF</c>, its registers at odd addresses two apart from
    ///  <c>$DD81</c>, repeating every 32 bytes.
    /// </summary>
    KeyboardVia,

    /// <summary>
    ///  The I/O board's parallel port VIA, <c>$D800</c>-<c>$DBFF</c>, its registers at odd addresses eight apart from
    ///  <c>$D901</c>, repeating every 128 bytes.
    /// </summary>
    ParallelVia,

    /// <summary>
    ///  The I/O board's serial controller, <c>$D000</c>-<c>$D3FF</c>, its ports at odd addresses that repeat every
    ///  eight bytes: channel B's control and data at <c>$D241</c> and <c>$D245</c>, channel A's at <c>$D243</c> and
    ///  <c>$D247</c>.
    /// </summary>
    Scc,

    /// <summary>
    ///  The processor board's control latches, <c>$E000</c>-<c>$E7FF</c>.
    /// </summary>
    Latches,

    /// <summary>
    ///  The video address latch, <c>$E800</c>-<c>$EFFF</c>.
    /// </summary>
    VideoLatch,

    /// <summary>
    ///  The memory error address latch, <c>$F000</c>-<c>$F7FF</c>.
    /// </summary>
    ErrorLatch,

    /// <summary>
    ///  The status register, <c>$F800</c>-<c>$FFFF</c>.
    /// </summary>
    Status
}
