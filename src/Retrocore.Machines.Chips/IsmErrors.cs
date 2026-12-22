// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ISM's error register: what went wrong first since it was last read.
/// </summary>
[Flags]
public enum IsmErrors : byte
{
    /// <summary>
    ///  Nothing.
    /// </summary>
    None = 0,

    /// <summary>
    ///  The processor did not keep up: a byte came with the FIFO full, or was wanted with it empty.
    /// </summary>
    Underrun = 0x01,

    /// <summary>
    ///  A mark was read from the data register.
    /// </summary>
    MarkFromData = 0x02,

    /// <summary>
    ///  The processor went too fast: it read with the FIFO empty, or wrote with it full.
    /// </summary>
    Overrun = 0x04,

    /// <summary>
    ///  The pulses are too uneven to correct.
    /// </summary>
    Correction = 0x08,

    /// <summary>
    ///  A pulse came too soon after the last.
    /// </summary>
    TooNarrow = 0x10,

    /// <summary>
    ///  A pulse came too long after the last.
    /// </summary>
    TooWide = 0x20,

    /// <summary>
    ///  Three pulses in a row were in doubt.
    /// </summary>
    Unresolved = 0x40
}
