// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The HD6309 indexed modes with <c>W</c> as the index register.
/// </summary>
internal enum HD6309WMode : byte
{
    /// <summary>
    ///  The postbyte indexes with another register.
    /// </summary>
    None,

    /// <summary>
    ///  <c>,W</c>.
    /// </summary>
    Plain,

    /// <summary>
    ///  <c>n,W</c> with a 16-bit offset.
    /// </summary>
    Offset,

    /// <summary>
    ///  <c>,W++</c>.
    /// </summary>
    Increment,

    /// <summary>
    ///  <c>,--W</c>.
    /// </summary>
    Decrement
}
