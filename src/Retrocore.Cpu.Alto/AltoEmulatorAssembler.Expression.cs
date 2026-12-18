// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoEmulatorAssembler
{
    /// <summary>
    ///  An expression's value.
    /// </summary>
    /// <param name="Value">The value, 16 bits.</param>
    /// <param name="Relative">
    ///  Whether it was written from <c>.</c>, which makes an address relative to the instruction.
    /// </param>
    private readonly record struct Expression(ushort Value, bool Relative);
}
