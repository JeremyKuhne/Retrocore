// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  What a <see cref="MacHardDisk20"/> does.
/// </summary>
internal enum MacHardDisk20Phase
{
    /// <summary>
    ///  It waits for a message.
    /// </summary>
    Idle,

    /// <summary>
    ///  It takes a message.
    /// </summary>
    Receiving,

    /// <summary>
    ///  It has a message, and finds the block, or whatever takes time.
    /// </summary>
    Working,

    /// <summary>
    ///  It has an answer, or sends it.
    /// </summary>
    Answering,

    /// <summary>
    ///  The answer is out.
    /// </summary>
    Answered,

    /// <summary>
    ///  It has been reset, and tests itself: it looks busy.
    /// </summary>
    Testing
}
