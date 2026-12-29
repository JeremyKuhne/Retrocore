// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  What a queue flush that has been asked for waits for.
/// </summary>
internal enum V30FlushWait : byte
{
    /// <summary>
    ///  No flush waits.
    /// </summary>
    None,

    /// <summary>
    ///  Its delay, and the prefetch in progress.
    /// </summary>
    Delay,

    /// <summary>
    ///  Only the prefetch in progress, if any.
    /// </summary>
    Fetch,

    /// <summary>
    ///  Prefetching to be suspended.
    /// </summary>
    Suspension
}
