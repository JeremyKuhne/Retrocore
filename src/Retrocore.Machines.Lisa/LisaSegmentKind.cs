// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  What a Lisa MMU segment's control bits, bits 8-11 of its limit register, make it.
/// </summary>
internal enum LisaSegmentKind : byte
{
    /// <summary>
    ///  Not present, or a code the manual leaves undefined: every access ends in a bus error.
    /// </summary>
    Invalid,

    /// <summary>
    ///  Read-only main memory used from the top down (code 4).
    /// </summary>
    ReadOnlyStack,

    /// <summary>
    ///  Read-only main memory (code 5).
    /// </summary>
    ReadOnly,

    /// <summary>
    ///  Read/write main memory used from the top down (code 6).
    /// </summary>
    ReadWriteStack,

    /// <summary>
    ///  Read/write main memory (code 7).
    /// </summary>
    ReadWrite,

    /// <summary>
    ///  I/O space (code 9).
    /// </summary>
    Io,

    /// <summary>
    ///  Special I/O space (code 15).
    /// </summary>
    SpecialIo
}
