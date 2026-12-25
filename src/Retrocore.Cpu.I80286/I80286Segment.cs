// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The segment registers, as instructions number them.
/// </summary>
public enum I80286Segment : byte
{
    /// <summary>
    ///  ES, the extra segment.
    /// </summary>
    Extra,

    /// <summary>
    ///  CS, the code segment.
    /// </summary>
    Code,

    /// <summary>
    ///  SS, the stack segment.
    /// </summary>
    Stack,

    /// <summary>
    ///  DS, the data segment.
    /// </summary>
    Data
}
