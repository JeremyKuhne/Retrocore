// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ym2413
{
    /// <summary>
    ///  What a slot's envelope is doing.
    /// </summary>
    private enum EnvelopePhase
    {
        /// <summary>
        ///  After the key went up: fading, or held for a melody's modulator. Also silent.
        /// </summary>
        Release,

        /// <summary>
        ///  Fading what is left of the last note, before a new one starts.
        /// </summary>
        Damp,

        /// <summary>
        ///  Rising to full level.
        /// </summary>
        Attack,

        /// <summary>
        ///  Falling to the sustain level.
        /// </summary>
        Decay,

        /// <summary>
        ///  Held at the sustain level, or fading from it for a percussive tone.
        /// </summary>
        Sustain
    }
}
