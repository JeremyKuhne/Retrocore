// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  What the pins of a captured 80286 showed in one clock.
/// </summary>
/// <param name="IsLocked">Whether LOCK is asserted.</param>
/// <param name="Address">The physical address the latches hold.</param>
/// <param name="BusCycle">The kind of bus cycle that begins, in a clock that begins one.</param>
/// <param name="IsStart">Whether the clock is a bus cycle's first, Ts.</param>
internal readonly record struct I80286SingleStepClock(
    bool IsLocked,
    uint Address,
    I80286BusCycle BusCycle,
    bool IsStart);
