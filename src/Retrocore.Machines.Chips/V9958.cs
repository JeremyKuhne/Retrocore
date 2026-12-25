// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Yamaha's V9958, the MSX2+'s and turbo R's video display processor: a <see cref="V9938"/> with YJK
///  colors, 19,268 of them, in GRAPHIC 7, scrolling across, and commands in every screen mode.
/// </summary>
/// <remarks>
///  <para>
///   Three registers have what is new. Register 25 has bits for two pages of scrolling (0), a mask over the picture's
///   left eight dots (1), the processor's wait (2), YJK colors (3), palette colors among them (4), and commands in
///   every mode (6). Register 26 scrolls the picture to the left by eight dots at a time, and 27 to the right by one.
///   All are 0 after a reset, which makes it a V9938. Status register 1 has its identification number, 2.
///  </para>
///  <para>
///   Not modeled, besides what the V9938 doesn't: register 25's bit 5, which makes a pin another output, and the wait,
///   which holds the processor while its last access to video memory goes on. A program that turns the wait on loses no
///   access here, as none ever is, but it runs a little faster than on the chip.
///  </para>
///  <para>
///   Written from ASCII's MSX turbo R Technical Handbook, chapter 4: Yamaha's V9958 specification, as ASCII edited
///   it, and articles from MSX Magazine, which have the counts of the colors. That the text modes don't scroll follows
///   MAME 0.289's <c>v9938.cpp</c>, as the V9938 does where its books say nothing.
///  </para>
/// </remarks>
public sealed class V9958 : V9938
{
    /// <summary>
    ///  Creates a chip as <see cref="V9938.Reset"/> leaves it.
    /// </summary>
    /// <param name="palMonitor">Whether the frame is a PAL monitor's 294 lines rather than an NTSC one's 243.</param>
    /// <param name="clocksPerCpuCycle">The master clocks in a cycle of the processor the chip serves.</param>
    public V9958(bool palMonitor = false, int clocksPerCpuCycle = 6)
        : base(isV9958: true, palMonitor, clocksPerCpuCycle)
    {
    }
}
