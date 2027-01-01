// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

public sealed partial class La32
{
    /// <summary>
    ///  What the chip keeps of a partial.
    /// </summary>
    private struct Partial
    {
        /// <summary>
        ///  The amplitude.
        /// </summary>
        public Ramp Amplitude;

        /// <summary>
        ///  The filter.
        /// </summary>
        public Ramp Filter;

        /// <summary>
        ///  Whether it has a pitch.
        /// </summary>
        public bool Running;

        /// <summary>
        ///  Whether its sample has come to its end.
        /// </summary>
        public bool Ended;

        /// <summary>
        ///  Register <c>100h</c>'s first byte.
        /// </summary>
        public byte Control;

        /// <summary>
        ///  Register <c>100h</c>'s second byte: the resonance, or the sample's length.
        /// </summary>
        public byte Shape;

        /// <summary>
        ///  The filter's base, or the sample's place.
        /// </summary>
        public byte Base;

        /// <summary>
        ///  The part of a period that the wave is high.
        /// </summary>
        public float High;

        /// <summary>
        ///  Where the wave is in its period, which takes all 32 bits.
        /// </summary>
        public uint Phase;

        /// <summary>
        ///  How far the wave goes in a sample's time.
        /// </summary>
        public uint Step;

        /// <summary>
        ///  Where the sample from the ROM is, with 32 bits below the point.
        /// </summary>
        public ulong Position;

        /// <summary>
        ///  How far the sample from the ROM goes in a sample's time.
        /// </summary>
        public ulong SampleStep;
    }
}
