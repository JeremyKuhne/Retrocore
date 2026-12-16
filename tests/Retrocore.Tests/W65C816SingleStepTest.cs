// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  One W65C816 SingleStepTests instruction case.
/// </summary>
/// <param name="Name">The human-readable case name.</param>
/// <param name="Initial">The state before the instruction.</param>
/// <param name="Final">The state after the instruction.</param>
/// <param name="Cycles">The processor's cycle-by-cycle bus output.</param>
internal sealed record W65C816SingleStepTest(
    string Name,
    W65C816SingleStepState Initial,
    W65C816SingleStepState Final,
    List<W65C816Cycle> Cycles);
