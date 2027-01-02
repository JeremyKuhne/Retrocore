// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  Which way the floating-point coprocessor rounds, in FPCR's values.
/// </summary>
internal enum M68882Rounding : byte
{
    /// <summary>
    ///  To the nearest number, and to the even one of two that are equally near.
    /// </summary>
    Nearest,

    /// <summary>
    ///  Toward zero.
    /// </summary>
    Zero,

    /// <summary>
    ///  Toward minus infinity.
    /// </summary>
    Minus,

    /// <summary>
    ///  Toward plus infinity.
    /// </summary>
    Plus
}
