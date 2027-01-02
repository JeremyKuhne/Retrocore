// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What FMOVE stores, and what it does to the coprocessor once it is stored.
/// </summary>
/// <param name="First">The first longword, or a byte or a word in the low bits.</param>
/// <param name="Second">The second longword, of a double, extended or packed number.</param>
/// <param name="Third">The third longword, of an extended or packed number.</param>
/// <param name="Exceptions">What went wrong.</param>
/// <param name="Exceptional">The number that a handler gets.</param>
internal readonly record struct M68882Result(
    uint First,
    uint Second,
    uint Third,
    M68882Exceptions Exceptions,
    M68882Extended Exceptional);
