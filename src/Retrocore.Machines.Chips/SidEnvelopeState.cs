// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What a SID voice's envelope is doing.
/// </summary>
public enum SidEnvelopeState
{
    /// <summary>
    ///  Counting up to 255 at the attack rate, after GATE rises.
    /// </summary>
    Attack,

    /// <summary>
    ///  Counting down to the sustain level at the decay rate, then holding there while GATE stays set.
    /// </summary>
    Decay,

    /// <summary>
    ///  Counting down to 0 at the release rate, after GATE falls.
    /// </summary>
    Release
}
