// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ym2151
{
    /// <summary>
    ///  What a slot's envelope is doing.
    /// </summary>
    private enum EnvelopePhase
    {
        /// <summary>
        ///  Fading after the key went up, or silent.
        /// </summary>
        Release,

        /// <summary>
        ///  Rising to full level.
        /// </summary>
        Attack,

        /// <summary>
        ///  Falling to the first decay level.
        /// </summary>
        FirstDecay,

        /// <summary>
        ///  Falling from the first decay level until the key goes up.
        /// </summary>
        SecondDecay
    }
}
