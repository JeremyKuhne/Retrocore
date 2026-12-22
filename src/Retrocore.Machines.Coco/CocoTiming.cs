// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Color Computer's clocks, from its 14.31818 MHz crystal; another board's are its <see cref="CocoBoard"/>'s.
/// </summary>
/// <remarks>
///  <para>
///   Time is counted in units of eight crystal periods, one fast CPU cycle (1.79 MHz). A slow cycle (0.89 MHz),
///   the rate after reset, is two units. A scanline is 912 crystal periods, 228 VDG clocks: 114 units, or 57 slow
///   cycles. An NTSC field is 262 lines on the VDG and 263 on the GIME.
///  </para>
/// </remarks>
public static class CocoTiming
{
    /// <summary>
    ///  The crystal frequency in hertz.
    /// </summary>
    public const double CrystalHertz = 14_318_181.8;

    /// <summary>
    ///  The CPU clock at the slow rate, in hertz: the crystal over 16.
    /// </summary>
    public const double ClockHertz = CrystalHertz / 16;

    /// <summary>
    ///  The rate the machine's time units pass at, exactly an eighth of <see cref="CrystalHertz"/>: 143,181,818 every 80
    ///  seconds, which the SAM's and GIME's CPU speeds are whole numbers of. The NTSC crystal itself is 315/22 MHz, whose
    ///  eighth, 19,687,500 every 11 seconds, is 1.3 parts in a billion faster.
    /// </summary>
    public static readonly ClockRate TimeRate = new(143_181_818, 80);

    /// <summary>
    ///  Time units in a slow CPU cycle.
    /// </summary>
    public const int UnitsPerSlowCycle = 2;

    /// <summary>
    ///  Time units in a scanline.
    /// </summary>
    public const int UnitsPerLine = 114;

    /// <summary>
    ///  Slow CPU cycles in a scanline.
    /// </summary>
    public const int CyclesPerLine = UnitsPerLine / UnitsPerSlowCycle;

    /// <summary>
    ///  Scanlines in an NTSC field from the CoCo 1 and 2's MC6847.
    /// </summary>
    public const int LinesPerField = 262;

    /// <summary>
    ///  Slow CPU cycles in a CoCo 1 or 2 field, about 1/60 second.
    /// </summary>
    public const int CyclesPerFrame = CyclesPerLine * LinesPerField;

    /// <summary>
    ///  Scanlines in an NTSC field from the CoCo 3's GIME: one more than the MC6847's, in the bottom border before
    ///  field sync (MAME's <c>gime.cpp</c>).
    /// </summary>
    public const int Coco3LinesPerField = LinesPerField + 1;

    /// <summary>
    ///  Slow CPU cycles in a CoCo 3 field.
    /// </summary>
    public const int Coco3CyclesPerFrame = CyclesPerLine * Coco3LinesPerField;

    /// <summary>
    ///  Slow CPU cycles in a millisecond, rounded.
    /// </summary>
    public const int CyclesPerMillisecond = 895;
}
