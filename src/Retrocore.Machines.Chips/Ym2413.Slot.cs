// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ym2413
{
    /// <summary>
    ///  One of the 18 slots: a sine wave's phase and its envelope.
    /// </summary>
    private struct Slot
    {
        /// <summary>
        ///  The place in the wave, 18 bits, of which the top 10 pick the sine.
        /// </summary>
        public int Phase;

        /// <summary>
        ///  How far the envelope is below full level, 0 to <see cref="Silent"/>, in steps of 0.375 dB.
        /// </summary>
        public int Envelope;

        /// <summary>
        ///  What the envelope is doing.
        /// </summary>
        public EnvelopePhase State;

        /// <summary>
        ///  Whether the key was down at the last sample.
        /// </summary>
        public bool Keyed;

        /// <summary>
        ///  The last two outputs, which a modulator feeds back into itself.
        /// </summary>
        public int Last, BeforeLast;

        /// <summary>
        ///  Gets the place in the wave as the 10 bits that pick the sine.
        /// </summary>
        public readonly int Angle => Phase >> 8;

        /// <summary>
        ///  Keeps an output for feedback.
        /// </summary>
        /// <param name="output">The output.</param>
        /// <returns>The output.</returns>
        public int Keep(int output)
        {
            BeforeLast = Last;
            Last = output;
            return output;
        }
    }
}
