// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The SHADOW, the STacy's LCD controller: it takes the monochrome picture's words beside the Shifter, keeps them in a
///  memory of its own and shows them on the 640 by 400 panel, which its register at <c>$FF827E</c> turns off.
/// </summary>
/// <remarks>
///  <para>
///   The STacy's bits are 1, which turns the display off, and 2, which turns the backlight off [1]. Atari's document of
///   the ST Book, which has the same chip, gives them as its SHFT output and an output to the power supply, with bit 0
///   to turn the chip itself off, which is taken to be so here too, and 3 as its LAMP output, 4, 5 and 7 as others [2].
///   The STacy's schematic takes SHFT, LAMP, the power supply's and four general outputs to a connector [3], and does
///   not say what bits 3 to 7 reach: here they do nothing. A panel that is off or has no backlight is taken to show
///   black.
///  </para>
///  <para>
///   The chip has neither data strobe, only its select, the address and the 68000's R/W [3]. Its register is taken to
///   be the word's low half, so a byte written to either address sets it, as the 68000 puts it on both halves of the
///   bus. The documents disagree on whether it can be read: it can in [1], and only be written in [2]. Here it reads as
///   it was written, on both halves, so that an instruction that changes one bit keeps the others.
///  </para>
///  <para>
///   References: [1] <em>The Atari Compendium</em> (Scott Sanders, 1992), appendix B; [2] <em>STBook Hardware
///   Specification</em> (Atari, 10 September 1992), sections 3.3 and 8.0; [3] the STacy's schematic C103419 (Atari, 19
///   January 1989), sheets 3 and 4.
///  </para>
/// </remarks>
public sealed class StLcdController
{
    private const byte ChipOff = 0x01;
    private const byte DisplayOff = 0x02;
    private const byte BacklightOff = 0x04;

    /// <summary>
    ///  Creates the controller, with its panel on.
    /// </summary>
    internal StLcdController()
    {
    }

    /// <summary>
    ///  Gets the register, <c>$FF827E</c>.
    /// </summary>
    public byte Control { get; internal set; }

    /// <summary>
    ///  Gets whether the panel shows the picture, which any of the register's low three bits prevents.
    /// </summary>
    public bool IsShowing => (Control & (ChipOff | DisplayOff | BacklightOff)) == 0;

    /// <summary>
    ///  Turns the panel on, as the reset line does.
    /// </summary>
    internal void Reset() => Control = 0;
}
