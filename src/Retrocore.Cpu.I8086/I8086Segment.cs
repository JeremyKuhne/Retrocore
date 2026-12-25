// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  A segment register, numbered as instructions encode it.
/// </summary>
public enum I8086Segment : byte
{
    /// <summary>
    ///  ES, the extra segment.
    /// </summary>
    Extra = 0,

    /// <summary>
    ///  CS, the code segment.
    /// </summary>
    Code = 1,

    /// <summary>
    ///  SS, the stack segment.
    /// </summary>
    Stack = 2,

    /// <summary>
    ///  DS, the data segment.
    /// </summary>
    Data = 3
}
