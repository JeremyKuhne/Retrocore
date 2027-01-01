// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

public sealed partial class RolandReverb
{
    /// <summary>
    ///  What makes a room.
    /// </summary>
    /// <param name="AllPasses">The delays of the all-pass filters, in the order a sound goes through them.</param>
    /// <param name="Combs">The combs, the shortest first.</param>
    /// <param name="Start">The samples between the all-pass filters and the combs.</param>
    /// <param name="InputPole">What the input's low-pass filter keeps of its last sample.</param>
    /// <param name="CombPole">What a comb's low-pass filter keeps of its last sample.</param>
    /// <param name="Levels">How loud the room is at each level setting, in 4,096ths.</param>
    private sealed record Room(int[] AllPasses, Comb[] Combs, int Start, float InputPole, float CombPole, float[] Levels);
}
