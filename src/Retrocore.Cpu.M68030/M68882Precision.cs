// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The precision that the floating-point coprocessor rounds to, in FPCR's values.
/// </summary>
internal enum M68882Precision : byte
{
    /// <summary>
    ///  A 64-bit mantissa and a 15-bit exponent.
    /// </summary>
    Extended,

    /// <summary>
    ///  A 24-bit mantissa and an 8-bit exponent.
    /// </summary>
    Single,

    /// <summary>
    ///  A 53-bit mantissa and an 11-bit exponent.
    /// </summary>
    Double,

    /// <summary>
    ///  Reserved. It rounds as <see cref="Extended"/>.
    /// </summary>
    Reserved,

    /// <summary>
    ///  A 24-bit mantissa and a 15-bit exponent, which FSGLMUL and FSGLDIV round to. FPCR has no value for it.
    /// </summary>
    SingleMantissa
}
