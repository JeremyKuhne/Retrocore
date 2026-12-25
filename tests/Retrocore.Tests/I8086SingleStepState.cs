// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  A captured 8086's or 8088's state before or after a test.
/// </summary>
/// <param name="Registers">The registers. In a final state, those the test left alone have their first values.</param>
/// <param name="Memory">The bytes of memory the test cares about.</param>
/// <param name="Queue">The bytes in the instruction queue.</param>
internal sealed record I8086SingleStepState(
    I8086Registers Registers,
    IReadOnlyList<(uint Address, byte Value)> Memory,
    byte[] Queue);
