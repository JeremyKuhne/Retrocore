// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  One test of a SingleStepTests 8086 or 8088 file: an instruction, or a few, captured from a real processor.
/// </summary>
/// <param name="Name">The test's number in its file, and the instruction.</param>
/// <param name="Initial">The state before the instruction.</param>
/// <param name="Final">The state after it.</param>
/// <param name="Clocks">The pins in each clock.</param>
internal sealed record I8086SingleStepTest(
    string Name,
    I8086SingleStepState Initial,
    I8086SingleStepState Final,
    IReadOnlyList<I8086SingleStepClock> Clocks);
