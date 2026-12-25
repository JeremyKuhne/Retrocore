// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  What the pins of a captured 8086 or 8088 showed in one clock.
/// </summary>
/// <param name="Signals">The input lines. This clock sees READY, and the next one the others.</param>
/// <param name="IsLocked">Whether LOCK is asserted.</param>
/// <param name="Address">The physical address the latches hold.</param>
/// <param name="Segment">The segment register S4 and S3 report from T2 to T4.</param>
/// <param name="BusCycle">The kind of bus cycle, from S2 to S0.</param>
/// <param name="BusState">The clock's place in the bus cycle.</param>
/// <param name="QueueOperation">What QS1 and QS0 say the clock before did with the queue.</param>
/// <param name="QueueByte">The byte that clock took, if it took one.</param>
internal readonly record struct I8086SingleStepClock(
    I8086Signals Signals,
    bool IsLocked,
    uint Address,
    I8086Segment Segment,
    I8086BusCycle BusCycle,
    I8086BusState BusState,
    I8086QueueOperation QueueOperation,
    byte QueueByte);
