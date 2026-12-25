// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The state of the bus in a clock (80286 Hardware Reference Manual, figure 3-13).
/// </summary>
public enum I80286BusState : byte
{
    /// <summary>
    ///  Ti, no bus cycle.
    /// </summary>
    Idle,

    /// <summary>
    ///  Ts, which sends the status and address.
    /// </summary>
    SendStatus,

    /// <summary>
    ///  Tc, which moves the data. It repeats for each wait state.
    /// </summary>
    PerformCommand,

    /// <summary>
    ///  Th, in which another device has the bus.
    /// </summary>
    Hold
}
