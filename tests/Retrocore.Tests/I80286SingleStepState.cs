// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  A captured 80286's state before or after a test.
/// </summary>
/// <param name="Registers">The registers. In a final state, those the test left alone have their first values.</param>
/// <param name="Memory">The bytes of memory the test cares about.</param>
internal sealed record I80286SingleStepState(
    I80286Registers Registers,
    IReadOnlyList<(uint Address, byte Value)> Memory);
