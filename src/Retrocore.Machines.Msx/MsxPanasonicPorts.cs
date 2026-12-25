// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  Panasonic's own ports in the FS-A1WX, <c>$40</c> to <c>$4F</c>: one of the makers' devices that share those ports, of
///  which the number written at <c>$40</c> selects one. Panasonic's is 8.
/// </summary>
/// <remarks>
///  <para>
///   The gate array has them, and no document in hand describes them, so this follows the ROMs' own use and MAME's
///   <c>msx_matsushita.cpp</c> (BSD-3-Clause, Wilbert Pol). While the device is selected:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>$40</c> reads its number with every bit turned over, <c>$F7</c>.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$41</c>, read: bit 7 is the switch at the front that starts the built-in programs, 0 for on. Written: bit 0
///     is 0 to run the Z80 at 5.37 MHz, which isn't modeled: it stays at 3.58.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>$43</c> and <c>$44</c> make a character's dots into colors: two colors written at <c>$43</c>, the first in the
///     low half, and eight dots at <c>$44</c>. Each read of <c>$43</c> gives the next two dots', bit 7's in the high
///     half, where a 1 is the first color.
///    </description>
///   </item>
///  </list>
///  <para>
///   The other registers read <c>$FF</c>. MAME has a small RAM at <c>$47</c> to <c>$49</c>, of which the schematic shows
///   nothing. The Kanji driver looks at these ports for another device, <c>$F7</c>, a ROM of smaller characters, which
///   the FS-A1WX hasn't.
///  </para>
/// </remarks>
public sealed class MsxPanasonicPorts
{
    private const byte Number = 8;

    private byte _colors;
    private byte _dots;

    /// <summary>
    ///  Gets or sets whether the front switch is on, so that a start goes to the built-in programs and not to BASIC.
    /// </summary>
    public bool ProgramSwitch { get; set; }

    /// <summary>
    ///  Gets whether the number last written at <c>$40</c> is this device's.
    /// </summary>
    public bool IsSelected { get; private set; }

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port, of which the low four bits count.</param>
    /// <returns>The byte.</returns>
    public byte Read(int port)
    {
        if (!IsSelected) { return 0xFF; }
        switch (port & 0x0F)
        {
            case 0:
                return unchecked((byte)~Number);
            case 1:
                return (byte)(ProgramSwitch ? 0x7F : 0xFF);
            case 3:
                byte pair = (byte)((Color(0x80) << 4) | Color(0x40));
                _dots = (byte)((_dots << 2) | (_dots >> 6));
                return pair;
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port, of which the low four bits count.</param>
    /// <param name="value">The byte.</param>
    public void Write(int port, byte value)
    {
        int register = port & 0x0F;
        if (register == 0) { IsSelected = value == Number; }
        if (!IsSelected) { return; }
        if (register == 3) { _colors = value; }
        if (register == 4) { _dots = value; }
    }

    /// <summary>
    ///  Deselects the device, as a reset does.
    /// </summary>
    internal void Reset() => IsSelected = false;

    private int Color(int dot) => (_dots & dot) != 0 ? _colors & 0x0F : _colors >> 4;
}
