// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What a decimal addition or subtraction does to the condition codes.
/// </summary>
/// <param name="Result">The result's two digits, which N and Z come from.</param>
/// <param name="Carry">The decimal carry or borrow, 0 or 1.</param>
/// <param name="Overflow">V, in the result's top bit.</param>
internal readonly record struct M68030DecimalFlags(uint Result, uint Carry, uint Overflow);
