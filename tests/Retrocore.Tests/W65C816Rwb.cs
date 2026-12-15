// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The W65C816 read/write output recorded for a fixture cycle.
/// </summary>
internal enum W65C816Rwb : byte
{
    /// <summary>
    ///  The read/write output is not driven.
    /// </summary>
    NotDriven,

    /// <summary>
    ///  The processor signals a read.
    /// </summary>
    Read,

    /// <summary>
    ///  The processor signals a write.
    /// </summary>
    Write
}
