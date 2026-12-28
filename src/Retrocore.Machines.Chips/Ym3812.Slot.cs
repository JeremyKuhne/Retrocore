// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ym3812
{
    /// <summary>
    ///  One of the 18 slots: a wave's phase and its envelope, with what its registers come to.
    /// </summary>
    private struct Slot
    {
        /// <summary>
        ///  The place in the wave, 20 bits, of which the top 10 are the angle.
        /// </summary>
        public int Phase;

        /// <summary>
        ///  How far the envelope is below full level, 0 to <see cref="Silent"/>, in steps of 0.1875 dB.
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
        ///  How far the phase moves in a sample, including the current vibrato.
        /// </summary>
        public int Step;

        /// <summary>
        ///  What the total level and the key scale take off, in the envelope's steps.
        /// </summary>
        public int Level;

        /// <summary>
        ///  Where the decay ends, in the envelope's steps.
        /// </summary>
        public int SustainLevel;

        /// <summary>
        ///  The four envelope speeds with key scaling, in steps per 32,768 samples.
        /// </summary>
        public int AttackSpeed, DecaySpeed, SustainSpeed, ReleaseSpeed;

        /// <summary>
        ///  The wave, 0 to 3.
        /// </summary>
        public byte Wave;

        /// <summary>
        ///  Whether the slot has tremolo and vibrato.
        /// </summary>
        public bool Tremolo, Vibrato;

        /// <summary>
        ///  Gets the place in the wave in 1024ths of a circle.
        /// </summary>
        public readonly int Angle => Phase >> 10;
    }
}
