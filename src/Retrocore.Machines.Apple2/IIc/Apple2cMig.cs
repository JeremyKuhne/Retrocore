// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The Apple IIc Plus's multidrive interface glue, the MIG: 2 KB of RAM for its 3.5-inch disks' firmware, and the lines
///  that share the IWM among its own 3.5-inch drive and those outside.
/// </summary>
/// <remarks>
///  <para>
///   It answers at <c>$CC00</c>-<c>$CFFF</c>, over the second bank of the ROM alone: its reset pin follows the ROM's
///   address line 14 as well as the machine's reset [2 sheet 5], so the first bank puts its latches and its page back.
///  </para>
///  <para>
///   The RAM shows a page of 32 bytes at <c>$CE00</c>, and again at <c>$CE20</c>, where an access goes on to the next page
///   [3 "Assumptions"]. Apple's documents name the other lines [1 table 11-15] but not their addresses, which are read here
///   from how the ROM uses them:
///  </para>
///  <para>
///   It has no address line 8 [1 table 11-15], so <c>$CD00</c> is <c>$CC00</c> again to it, and <c>$CF00</c> is <c>$CE00</c>.
///   A write to <c>$CC40</c> resets the IWM, one to <c>$CC80</c> gives the IWM's second drive to the drive inside, and one
///   to <c>$CCC0</c> gives it back to the connector. Reads there are the ROM's, which has code and tables in that page.
///   A write to <c>$CE40</c> selects the 3.5-inch drives on the connector and one to <c>$CE60</c> the others, while a
///   <em>read</em> of either clears or sets the 3.5-inch drives' SEL line. An access to <c>$CEA0</c> goes back to the
///   first page.
///  </para>
///  <para>
///   References: [1] <em>Apple IIc Technical Reference Manual</em>, second edition (Apple, 1989). [2] The IIc Plus's
///   schematic, figure 11-58 of the same. [3] <em>IIc Plus Preliminary Reference</em> (Apple, November 1988).
///  </para>
/// </remarks>
[Stateful]
internal sealed partial class Apple2cMig
{
    /// <summary>
    ///  The size of the RAM.
    /// </summary>
    internal const int RamSize = 0x800;

    private const int PageSize = 0x20;

    // The address lines that say which of its places an address is, all but the lowest five and line 8.
    private const int Lines = 0xFEE0;

    private readonly Action _resetIwm;
    private readonly Action<bool, bool, bool> _selectDrives;
    private readonly byte[] _ram = new byte[RamSize];
    private int _page;
    private bool _isInternal;
    private bool _is35;
    private bool _select;

    /// <summary>
    ///  Creates the chip.
    /// </summary>
    /// <param name="resetIwm">Resets the IWM.</param>
    /// <param name="select">
    ///  Follows the drive lines: whether the IWM's second drive is the one inside, whether the connector's drives are
    ///  3.5-inch ones, and SEL.
    /// </param>
    internal Apple2cMig(Action resetIwm, Action<bool, bool, bool> select)
    {
        _resetIwm = resetIwm;
        _selectDrives = select;
    }

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    internal ReadOnlySpan<byte> Ram => _ram;

    /// <summary>
    ///  Gets whether an address is one that it answers.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Answers(ushort address) => address is >= 0xCC00 and < 0xD000;

    /// <summary>
    ///  Reads an address, without what the read does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="rom">The ROM's byte there.</param>
    /// <returns>The RAM's byte, or the ROM's elsewhere.</returns>
    internal byte Peek(ushort address, byte rom) => IsRam(address) ? _ram[Offset(address)] : rom;

    /// <summary>
    ///  Reads an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="rom">The ROM's byte there.</param>
    /// <returns>The RAM's byte, or the ROM's elsewhere.</returns>
    internal byte Read(ushort address, byte rom)
    {
        byte value = Peek(address, rom);
        switch (address & Lines)
        {
            case 0xCE40 or 0xCE60:
                Select(_isInternal, _is35, (address & PageSize) != 0);
                break;
            default:
                Turn(address);
                break;
        }

        return value;
    }

    /// <summary>
    ///  Writes an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value)
    {
        if (IsRam(address)) { _ram[Offset(address)] = value; }
        switch (address & Lines)
        {
            case 0xCC40:
                _resetIwm();
                break;
            case 0xCC80 or 0xCCC0:
                Select((address & 0x40) == 0, _is35, _select);
                break;
            case 0xCE40 or 0xCE60:
                Select(_isInternal, (address & PageSize) == 0, _select);
                break;
            default:
                Turn(address);
                break;
        }
    }

    /// <summary>
    ///  Puts the lines and the page back, as a reset or the ROM's first bank does. The RAM stays.
    /// </summary>
    internal void Reset()
    {
        _page = 0;
        Select(isInternal: false, is35: false, isSelect: false);
    }

    private static bool IsRam(ushort address) => (address & Lines) is 0xCE00 or 0xCE20;

    private int Offset(ushort address) => _page | (address & (PageSize - 1));

    private void Turn(ushort address)
    {
        switch (address & Lines)
        {
            case 0xCE20:
                _page = (_page + PageSize) & (RamSize - 1);
                break;
            case 0xCEA0:
                _page = 0;
                break;
        }
    }

    private void Select(bool isInternal, bool is35, bool isSelect)
    {
        if (isInternal == _isInternal && is35 == _is35 && isSelect == _select) { return; }
        _isInternal = isInternal;
        _is35 = is35;
        _select = isSelect;
        _selectDrives(isInternal, is35, isSelect);
    }
}
