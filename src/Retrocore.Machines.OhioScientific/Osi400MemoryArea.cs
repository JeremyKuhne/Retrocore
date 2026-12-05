// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.OhioScientific;

/// <summary>
///  The Model 400's decoded memory and I/O.
/// </summary>
public enum Osi400MemoryArea
{
    /// <summary>
    ///  No device answers.
    /// </summary>
    None,

    /// <summary>
    ///  The 1 KB of onboard RAM and its mirrors.
    /// </summary>
    Ram,

    /// <summary>
    ///  The 6850 serial interface.
    /// </summary>
    Acia,

    /// <summary>
    ///  The optional 6821 parallel interface.
    /// </summary>
    Pia,

    /// <summary>
    ///  The monitor PROM, including its upper mirror when there is no second PROM.
    /// </summary>
    Monitor,

    /// <summary>
    ///  The optional second PROM.
    /// </summary>
    UpperProm
}
