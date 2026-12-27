// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ym3812
{
    /// <summary>
    ///  What a slot's envelope is doing.
    /// </summary>
    private enum EnvelopePhase
    {
        /// <summary>
        ///  Fading after the key went up. Also silent.
        /// </summary>
        Release,

        /// <summary>
        ///  Rising to full level.
        /// </summary>
        Attack,

        /// <summary>
        ///  Falling to the sustain level.
        /// </summary>
        Decay,

        /// <summary>
        ///  Held at the sustain level, or fading from it for a diminishing sound.
        /// </summary>
        Sustain
    }
}
