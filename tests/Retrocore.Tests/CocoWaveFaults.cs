// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  How a recording <see cref="CocoWaveTapeTests"/> makes differs from a perfect one: its format, and the faults of a
///  real recorder and tape.
/// </summary>
internal sealed record CocoWaveFaults
{
    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    public int Rate { get; init; } = 44100;

    /// <summary>
    ///  Gets the bits a sample, 8 or 16.
    /// </summary>
    public int Bits { get; init; } = 16;

    /// <summary>
    ///  Gets the channels; with two, the tape is on the right.
    /// </summary>
    public int Channels { get; init; } = 1;

    /// <summary>
    ///  Gets how much longer the tape takes than it should: above 1 slow, below 1 fast.
    /// </summary>
    public double Stretch { get; init; } = 1;

    /// <summary>
    ///  Gets how far the speed wanders either way, as a fraction, a cycle every two seconds.
    /// </summary>
    public double Wander { get; init; }

    /// <summary>
    ///  Gets the DC offset, as a fraction of full scale.
    /// </summary>
    public double Offset { get; init; }

    /// <summary>
    ///  Gets the noise's peak, as a fraction of the signal's.
    /// </summary>
    public double Noise { get; init; }

    /// <summary>
    ///  Gets whether the signal is upside down.
    /// </summary>
    public bool Inverted { get; init; }

    /// <summary>
    ///  Gets the signal's peak, as a fraction of full scale.
    /// </summary>
    public double Volume { get; init; } = 0.6;
}
