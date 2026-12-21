// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Tms5220
{
    /// <summary>
    ///  The energy (RMS) of each energy code, from the coding table of the <i>TMS5220 Voice Synthesis Processor Data
    ///  Manual</i>; code 15 is the stop code, whose frame interpolates to zero, so it is 0 here in place of the printed
    ///  7789 (TI's patent 4,209,836 Table VI decodes it to 0).
    /// </summary>
    private static ReadOnlySpan<short> EnergyTable =>
    [
        0, 52, 87, 123, 174, 246, 348, 491, 694, 981, 1385, 1957, 2764, 3904, 5514, 0
    ];

    /// <summary>
    ///  The pitch period in samples of each pitch code, from the same coding table; code 0 is unvoiced.
    /// </summary>
    private static ReadOnlySpan<byte> PitchTable =>
    [
        0, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29,
        30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 44, 46, 48,
        50, 52, 53, 56, 58, 60, 62, 65, 68, 70, 72, 76, 78, 80, 84, 86,
        91, 94, 98, 101, 105, 109, 114, 118, 122, 127, 132, 137, 142, 148, 153, 159
    ];

    /// <summary>
    ///  K1's values in 512ths, the coding table's decimals rounded.
    /// </summary>
    private static ReadOnlySpan<short> K1Table =>
    [
        -501, -498, -497, -495, -493, -491, -488, -482, -478, -474, -469, -464, -459, -452, -445, -437,
        -412, -379, -338, -287, -227, -157, -81, 0, 81, 157, 227, 287, 338, 379, 412, 437
    ];

    /// <summary>
    ///  K2's values in 512ths; the last is printed as 0.98830, which breaks the run (the model keeps it).
    /// </summary>
    private static ReadOnlySpan<short> K2Table =>
    [
        -328, -302, -274, -243, -210, -175, -137, -98, -58, -17, 24, 65, 105, 144, 181, 216,
        249, 279, 307, 332, 354, 375, 393, 409, 423, 435, 446, 455, 463, 470, 476, 506
    ];

    /// <summary>
    ///  K3 to K10's values in 512ths, sixteen for each of K3 to K7 and eight for each of K8 to K10.
    /// </summary>
    private static ReadOnlySpan<short> K3To10Table =>
    [
        -440, -386, -332, -279, -225, -171, -117, -63, -9, 45, 99, 153, 207, 261, 315, 369,
        -328, -272, -217, -161, -105, -50, 6, 61, 117, 173, 228, 284, 339, 395, 450, 506,
        -328, -281, -235, -188, -142, -96, -49, -3, 44, 90, 137, 183, 229, 276, 322, 369,
        -256, -212, -167, -123, -79, -34, 10, 55, 99, 143, 188, 232, 276, 321, 365, 410,
        -307, -259, -212, -164, -116, -68, -20, 27, 75, 123, 171, 218, 266, 314, 362, 410,
        -256, -161, -66, 29, 124, 219, 315, 410,
        -256, -176, -95, -15, 66, 146, 227, 307,
        -205, -132, -59, 15, 88, 161, 234, 307
    ];

    /// <summary>
    ///  The chirp, the voiced excitation, as signed bytes from address 0; addresses past the end give zero.
    /// </summary>
    private static ReadOnlySpan<byte> ChirpTable =>
    [
        0x00, 0x2A, 0xD4, 0x32, 0xB2, 0x12, 0x25, 0x14, 0x02, 0xE1, 0xC5, 0x02, 0x5F, 0x5A, 0x05, 0x0F,
        0x26, 0xFC, 0xA5, 0xA5, 0xD6, 0xDD, 0xDC, 0xFC, 0x25, 0x2B, 0x22, 0x21, 0x0F, 0xFF, 0xF8, 0xEE,
        0xED, 0xEF, 0xF7, 0xF6, 0xFA, 0x00, 0x03, 0x02, 0x01
    ];

    /// <summary>
    ///  The bits in each K coefficient's code, K1 first.
    /// </summary>
    private static ReadOnlySpan<byte> KBits => [5, 5, 4, 4, 4, 4, 4, 3, 3, 3];

    /// <summary>
    ///  The shift that divides the step to the target at each interpolation count, IC0 first: IC1 to IC3 take an
    ///  eighth of the distance, IC4 and IC5 a quarter, IC6 and IC7 a half, and IC0 all of it.
    /// </summary>
    private static ReadOnlySpan<byte> InterpolationShifts => [0, 3, 3, 3, 2, 2, 1, 1];

    private static int Coefficient(int k, int code)
    {
        if (k == 0)
        {
            return K1Table[code];
        }

        if (k == 1)
        {
            return K2Table[code];
        }

        int index = k < 7 ? 16 * (k - 2) + code : (16 * 5) + (8 * (k - 7)) + code;
        return K3To10Table[index];
    }
}
