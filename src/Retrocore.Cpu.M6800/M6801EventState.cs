// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The deadline and unsettled SCI state for a chip using serial input notifications.
/// </summary>
internal sealed class M6801EventState
{
    /// <summary>
    ///  Clocks until the next event, or zero to reconsider the deadline on the next clock.
    /// </summary>
    internal int Quiet;

    /// <summary>
    ///  Counter at the last settled receiver sample or clock configuration change.
    /// </summary>
    internal ushort SettledCounter;

    /// <summary>
    ///  Current level of P23.
    /// </summary>
    internal bool SerialInput;

    /// <summary>
    ///  Level of P23 used for the samples deferred since the settled counter.
    /// </summary>
    internal bool SettledSerialInput;

    /// <summary>
    ///  Records a new input level and invalidates the receiver deadline.
    /// </summary>
    /// <param name="level">The new level.</param>
    internal void SerialInputChanged(bool level)
    {
        SerialInput = level;
        Quiet = 0;
    }
}
