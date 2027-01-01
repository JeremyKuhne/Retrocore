// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

public sealed partial class RolandReverb
{
    /// <summary>
    ///  One of a room's combs.
    /// </summary>
    /// <param name="Delay">The samples after which its sound comes around again.</param>
    /// <param name="Left">The samples after which a sound that left the all-pass filters is heard on the left.</param>
    /// <param name="Right">The samples after which it is heard on the right.</param>
    /// <param name="Level">How loud it is beside the others.</param>
    /// <param name="Returns">How much of it comes around again at each time setting, in 32nds.</param>
    private readonly record struct Comb(int Delay, int Left, int Right, float Level, byte[] Returns);
}
