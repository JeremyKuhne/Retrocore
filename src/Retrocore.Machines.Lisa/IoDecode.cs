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
