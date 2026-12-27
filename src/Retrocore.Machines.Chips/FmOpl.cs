// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What Yamaha's chips of two-slot channels, the OPL family's, have in common.
/// </summary>
/// <remarks>
///  <para>
///   The noise and the rhythm sounds' angles are from Aaron Giles's ymfm (BSD-3-Clause), which THIRD-PARTY-NOTICES
///   lists.
///  </para>
/// </remarks>
internal static class FmOpl
{
    /// <summary>
    ///  Gets twice each MULTI's multiple.
    /// </summary>
    public static ReadOnlySpan<byte> Multiples => [1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30];

    // The attenuation at octave 7 for 3 dB an octave, by the frequency number's top 4 bits, in steps of 0.375 dB.
    private static ReadOnlySpan<byte> KeyScale => [0, 24, 32, 37, 40, 43, 45, 47, 48, 50, 51, 52, 53, 54, 55, 56];

    /// <summary>
    ///  Gets how far a key scale of 3 dB an octave lowers a note.
    /// </summary>
    /// <param name="octave">The octave.</param>
    /// <param name="frequency">The frequency number's top 4 bits.</param>
    /// <returns>The attenuation in steps of 0.375 dB.</returns>
    public static int KeyScaleLevel(int octave, int frequency) =>
        Math.Max(KeyScale[frequency] - ((7 - octave) * 8), 0);

    /// <summary>
    ///  Moves the noise, a 23-bit shift register, by a step.
    /// </summary>
    /// <param name="noise">The register, which must not be 0.</param>
    /// <returns>The register after the step. Its bit 0 is the noise.</returns>
    public static int NextNoise(int noise) =>
        ((noise << 1) | (((noise >> 22) ^ (noise >> 8) ^ (noise >> 7) ^ noise) & 1)) & 0x7FFFFF;

    /// <summary>
    ///  Gets the bit that the hi-hat's and the cymbal's phases make together, which gives both sounds their pitch.
    /// </summary>
    /// <param name="hat">The hi-hat's angle.</param>
    /// <param name="cymbal">The cymbal's angle.</param>
    /// <returns>The bit.</returns>
    public static int MetalBit(int hat, int cymbal) =>
        (((hat >> 2) ^ (hat >> 7)) | (hat >> 3) | ((cymbal >> 5) ^ (cymbal >> 3))) & 1;

    /// <summary>
    ///  Gets the angle at which the hi-hat is heard.
    /// </summary>
    /// <param name="metal">The bit from <see cref="MetalBit"/>.</param>
    /// <param name="noise">The noise's bit.</param>
    /// <returns>The angle.</returns>
    public static int HiHatAngle(int metal, int noise) => (metal << 9) | (0xD0 >> (2 * (noise ^ metal)));

    /// <summary>
    ///  Gets the angle at which the snare drum is heard.
    /// </summary>
    /// <param name="hat">The hi-hat's angle.</param>
    /// <param name="noise">The noise's bit.</param>
    /// <returns>The angle.</returns>
    public static int SnareAngle(int hat, int noise) => (0x100 << ((hat >> 8) & 1)) ^ (noise << 8);

    /// <summary>
    ///  Gets the angle at which the cymbal is heard.
    /// </summary>
    /// <param name="metal">The bit from <see cref="MetalBit"/>.</param>
    /// <returns>The angle.</returns>
    public static int CymbalAngle(int metal) => (metal << 9) | 0x100;
}
