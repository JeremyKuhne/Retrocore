// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The floating-point coprocessor's formats for real numbers in memory.
/// </summary>
internal enum M68030RealFormat : byte
{
    /// <summary>
    ///  32 bits, <c>.S</c>.
    /// </summary>
    Single,

    /// <summary>
    ///  64 bits, <c>.D</c>.
    /// </summary>
    Double,

    /// <summary>
    ///  80 bits in 96, <c>.X</c>.
    /// </summary>
    Extended,

    /// <summary>
    ///  17 decimal digits and an exponent of three in 96 bits, <c>.P</c>.
    /// </summary>
    Packed
}
