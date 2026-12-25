// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  One test of a SingleStepTests 80286 file: an instruction and the <c>HLT</c> after it, captured from a real
///  processor.
/// </summary>
/// <param name="Number">The test's place in its file.</param>
/// <param name="Name">The instruction.</param>
/// <param name="Initial">The state before the instruction.</param>
/// <param name="Final">The state after the <c>HLT</c>.</param>
/// <param name="Clocks">The pins in each clock.</param>
internal sealed record I80286SingleStepTest(
    int Number,
    string Name,
    I80286SingleStepState Initial,
    I80286SingleStepState Final,
    IReadOnlyList<I80286SingleStepClock> Clocks);
