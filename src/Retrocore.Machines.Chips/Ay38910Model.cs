// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Which sound generator an <see cref="Ay38910"/> is.
/// </summary>
public enum Ay38910Model
{
    /// <summary>
    ///  General Instrument's AY-3-8910, whose envelope has 16 levels of 3 dB.
    /// </summary>
    Ay38910,

    /// <summary>
    ///  Yamaha's YM2149, whose envelope has 32 levels of 1.5 dB in the same time.
    /// </summary>
    Ym2149
}
