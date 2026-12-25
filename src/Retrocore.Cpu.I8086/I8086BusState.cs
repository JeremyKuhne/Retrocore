// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  The state of the bus in a clock.
/// </summary>
public enum I8086BusState : byte
{
    /// <summary>
    ///  Ti, no bus cycle.
    /// </summary>
    Idle,

    /// <summary>
    ///  T1, which drives the address.
    /// </summary>
    T1,

    /// <summary>
    ///  T2, which turns the bus around for a read or drives a write's data.
    /// </summary>
    T2,

    /// <summary>
    ///  T3, in which READY is sampled, and the bus is asked for the data if it is high.
    /// </summary>
    T3,

    /// <summary>
    ///  Tw, a wait state, which samples READY again.
    /// </summary>
    Wait,

    /// <summary>
    ///  T4, which ends the cycle.
    /// </summary>
    T4
}
