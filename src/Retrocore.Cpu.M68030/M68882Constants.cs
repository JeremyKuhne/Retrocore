// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The floating-point coprocessor's constants, to 128 bits with the lowest set for the ones that aren't exact.
/// </summary>
/// <remarks>
///  <para>
///   The ones in its ROM are in the MC68881/MC68882 User's Manual's table for FMOVECR (4-71).
///  </para>
/// </remarks>
internal static class M68882Constants
{
    private const int FirstPower = 0x32;

    /// <summary>
    ///  Pi.
    /// </summary>
    internal static readonly M68882Wide Pi = new(IsNegative: false, 1, new(0xC90FDAA22168C234, 0xC4C6628B80DC1CD1));

    /// <summary>
    ///  Half of pi.
    /// </summary>
    internal static readonly M68882Wide HalfPi = Pi.Scale(-1);

    /// <summary>
    ///  The natural logarithm of 2.
    /// </summary>
    internal static readonly M68882Wide Ln2 = new(IsNegative: false, -1, new(0xB17217F7D1CF79AB, 0xC9E3B39803F2F6AF));

    /// <summary>
    ///  The natural logarithm of 10.
    /// </summary>
    internal static readonly M68882Wide Ln10 = new(IsNegative: false, 1, new(0x935D8DDDAAA8AC16, 0xEA56D62B82D30A29));

    /// <summary>
    ///  The logarithm of e to base 2.
    /// </summary>
    internal static readonly M68882Wide Log2E = new(IsNegative: false, 0, new(0xB8AA3B295C17F0BB, 0xBE87FED0691D3E89));

    /// <summary>
    ///  The logarithm of 10 to base 2.
    /// </summary>
    internal static readonly M68882Wide Log2Of10 = new(IsNegative: false, 1, new(0xD49A784BCD1B8AFE, 0x492BF6FF4DAFDB4D));

    /// <summary>
    ///  The logarithm of e to base 10.
    /// </summary>
    internal static readonly M68882Wide Log10E = new(IsNegative: false, -2, new(0xDE5BD8A937287195, 0x355BAAAFAD33DC33));

    private static readonly M68882Wide s_log10Of2 =
        new(IsNegative: false, -2, new(0x9A209A84FBCFF798, 0x8F8959AC0B7C9179));

    private static readonly M68882Wide s_e = new(IsNegative: false, 1, new(0xADF85458A2BB4A9A, 0xAFDC5620273D3CF1));

    // 1, and 10 to the powers of two from 1 to 4096.
    private static readonly M68882Wide[] s_powers =
    [
        new(IsNegative: false, 0, new(0x8000000000000000, 0)),
        new(IsNegative: false, 3, new(0xA000000000000000, 0)),
        new(IsNegative: false, 6, new(0xC800000000000000, 0)),
        new(IsNegative: false, 13, new(0x9C40000000000000, 0)),
        new(IsNegative: false, 26, new(0xBEBC200000000000, 0)),
        new(IsNegative: false, 53, new(0x8E1BC9BF04000000, 0)),
        new(IsNegative: false, 106, new(0x9DC5ADA82B70B59D, 0xF020000000000000)),
        new(IsNegative: false, 212, new(0xC2781F49FFCFA6D5, 0x3CBF6B71C76B25FB)),
        new(IsNegative: false, 425, new(0x93BA47C980E98CDF, 0xC66F336C36B10137)),
        new(IsNegative: false, 850, new(0xAA7EEBFB9DF9DE8D, 0xDDBB901B98FEEAB7)),
        new(IsNegative: false, 1700, new(0xE319A0AEA60E91C6, 0xCC655C54BC5058F9)),
        new(IsNegative: false, 3401, new(0xC976758681750C17, 0x650D3D28F18B50CF)),
        new(IsNegative: false, 6803, new(0x9E8B3B5DC53D5DE4, 0xA74D28CE329ACE53)),
        new(IsNegative: false, 13606, new(0xC46052028A20979A, 0xC94C153F804A4A93))
    ];

    /// <summary>
    ///  Gets a number of the ROM.
    /// </summary>
    /// <param name="offset">Its offset.</param>
    /// <returns>The number, or 0 for an offset that Motorola reserves.</returns>
    internal static M68882Wide FromRom(int offset) => offset switch
    {
        0x00 => Pi,
        0x0B => s_log10Of2,
        0x0C => s_e,
        0x0D => Log2E,
        0x0E => Log10E,
        0x30 => Ln2,
        0x31 => Ln10,
        >= FirstPower and <= 0x3F => s_powers[offset - FirstPower],
        _ => default
    };
}
