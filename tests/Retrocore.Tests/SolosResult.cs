// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using static Retrocore.Cpu.I8080.I8080Flags;

namespace Retrocore.Tests;

/// <summary>
///  What a routine of SOLOS's returned, and how long it took.
/// </summary>
/// <param name="Registers">The registers when it returned.</param>
/// <param name="Cycles">The states it took.</param>
internal readonly record struct SolosResult(I8080Registers Registers, ulong Cycles)
{
    /// <summary>
    ///  Gets whether carry is set.
    /// </summary>
    internal bool Carry => (Registers.F & CY) != 0;

    /// <summary>
    ///  Gets whether zero is set.
    /// </summary>
    internal bool Zero => (Registers.F & Z) != 0;

    /// <summary>
    ///  Gets whether the sign is set.
    /// </summary>
    internal bool Negative => (Registers.F & S) != 0;
}
