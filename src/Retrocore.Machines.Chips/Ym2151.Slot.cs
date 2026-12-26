// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ym2151
{
    /// <summary>
    ///  One of the 32 slots: a sine wave's phase and its envelope.
    /// </summary>
    private struct Slot
    {
        /// <summary>
        ///  The place in the wave, 20 bits, of which the top 10 pick the sine.
        /// </summary>
        public int Phase;

        /// <summary>
        ///  How far the envelope is below full level, 0 to <see cref="Silent"/>, in steps of 0.09375 dB.
        /// </summary>
        public int Envelope;

        /// <summary>
        ///  What the envelope is doing.
        /// </summary>
        public EnvelopePhase State;

        /// <summary>
        ///  Whether the program holds the key down.
        /// </summary>
        public bool Key;

        /// <summary>
        ///  Whether the key was down at the last sample.
        /// </summary>
        public bool Keyed;
    }
}
