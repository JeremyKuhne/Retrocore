// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The VGA's memory: four planes of 64K, and the parts of the sequencer and the graphics controller that stand between
///  them and the processor.
/// </summary>
/// <remarks>
///  <para>
///   From the registers' descriptions in "Video Subsystem (Type 1)", in IBM's <i>Personal System/2 Hardware Interface
///   Technical Reference</i> (May 1988). A plane's bytes are 8 bits of the 32 at each address, plane 0's the lowest.
///  </para>
///  <para>
///   IBM doesn't say which address in the planes a byte has when address bits 0 and 1 choose its plane (chain 4).
///   Video Seven's <i>V7 VGA Technical Reference Manual</i> says that bits 2 to 15 stay where they are and that
///   "certain bits" take the place of bits 0 and 1. Here they are bits 14 and 15, because the CRT controller has
///   those in the same place in the doubleword mode that shows such a picture.
///  </para>
///  <para>
///   When only bit 0 chooses (odd/even), IBM says that a higher bit takes its place. Here that is bit 16 in the 128K
///   window, and otherwise the miscellaneous output register's page bit, inverted, as on the Enhanced Graphics Adapter.
///   The other manuals disagree about that bit: Video Seven's gives it the same sense but says that the graphics
///   controller's odd/even bit turns it off, and IBM's for the PS/2 Model 80 has a 1 choose the high page. The BIOS
///   sets the page bit and the odd/even bit in its text modes, whose characters are at the even addresses.
///  </para>
///  <para>
///   Every register reads back. A bit that the documents have no use for reads 0, and a register that they don't have
///   <c>FFh</c>.
///  </para>
/// </remarks>
public sealed class VgaMemory
{
    /// <summary>
    ///  The size of a plane in bytes.
    /// </summary>
    public const int PlaneSize = 0x10000;

    // The sequencer's memory mode register.
    private const int ExtendedMemory = 0x02;
    private const int Sequential = 0x04;
    private const int ChainFour = 0x08;

    // The graphics controller's mode register.
    private const int CompareRead = 0x08;
    private const int OddEven = 0x10;

    private readonly uint[] _cells = new uint[PlaneSize];
    private readonly byte[] _sequencer = new byte[5];
    private readonly byte[] _graphics = new byte[9];
    private uint _latches;

    /// <summary>
    ///  Gets the sequencer's registers: reset, clocking mode, map mask, character map select and memory mode.
    /// </summary>
    public ReadOnlySpan<byte> Sequencer => _sequencer;

    /// <summary>
    ///  Gets the graphics controller's registers: set/reset, enable set/reset, color compare, data rotate, read map
    ///  select, mode, miscellaneous, color don't care and bit mask.
    /// </summary>
    public ReadOnlySpan<byte> Graphics => _graphics;

    /// <summary>
    ///  Gets or sets the miscellaneous output register's page bit, which chooses the odd or the even addresses of the
    ///  planes, by a 0 or a 1, for the modes that chain an odd one to an even one.
    /// </summary>
    internal bool IsLowPage { get; set; }

    // The bits that the registers have.
    private static ReadOnlySpan<byte> SequencerBits => [0x03, 0x3D, 0x0F, 0x3F, 0x0E];

    private static ReadOnlySpan<byte> GraphicsBits => [0x0F, 0x0F, 0x0F, 0x1F, 0x03, 0x7B, 0x0F, 0x0F, 0xFF];

    // Without the extended memory bit each plane is an Enhanced Graphics Adapter's 16K.
    private int Mask => (_sequencer[4] & ExtendedMemory) != 0 ? PlaneSize - 1 : 0x3FFF;

    /// <summary>
    ///  Reads a byte of a plane.
    /// </summary>
    /// <param name="plane">The plane, 0 to 3.</param>
    /// <param name="address">The address in the plane.</param>
    /// <returns>The byte.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such plane or address.</exception>
    public byte Peek(int plane, int address)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)plane, 3u, nameof(plane));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)address, (uint)PlaneSize - 1, nameof(address));
        return (byte)(_cells[address] >> (plane * 8));
    }

    /// <summary>
    ///  Reads the four planes for the picture.
    /// </summary>
    /// <param name="address">The address, 16 bits.</param>
    /// <returns>The planes' bytes, plane 0's the lowest.</returns>
    internal uint Fetch(int address) => _cells[address & Mask];

    /// <summary>
    ///  Reads a character's shape, which is in plane 2: 32 bytes to a character, and a font in each 8K.
    /// </summary>
    /// <param name="attribute">The character's attribute, whose bit 3 picks one of the two fonts in use.</param>
    /// <param name="character">The character's code.</param>
    /// <param name="line">The line in the character.</param>
    /// <returns>The byte.</returns>
    internal byte FetchFont(int attribute, int character, int line)
    {
        // Two bits choose a font at the start of a 16K, and a third one the font in its second half. The register works
        // only with the extended memory bit.
        int font = 0;
        if ((_sequencer[4] & ExtendedMemory) != 0)
        {
            int select = _sequencer[3];
            font = (attribute & 8) != 0
                ? ((select & 0x0C) << 12) | ((select & 0x20) << 8)
                : ((select & 0x03) << 14) | ((select & 0x10) << 9);
        }

        return (byte)(_cells[font | (character << 5) | line] >> 16);
    }

    /// <summary>
    ///  Reads a register of the sequencer.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <returns>The byte.</returns>
    internal byte ReadSequencer(int index) => (uint)index < (uint)_sequencer.Length ? _sequencer[index] : (byte)0xFF;

    /// <summary>
    ///  Writes a register of the sequencer.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <param name="value">The byte.</param>
    internal void WriteSequencer(int index, byte value)
    {
        if ((uint)index >= (uint)_sequencer.Length) { return; }

        // The asynchronous reset clears the character map select register as it starts.
        if (index == 0 && (_sequencer[0] & ~value & 1) != 0) { _sequencer[3] = 0; }
        _sequencer[index] = (byte)(value & SequencerBits[index]);
    }

    /// <summary>
    ///  Reads a register of the graphics controller.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <returns>The byte.</returns>
    internal byte ReadGraphics(int index) => (uint)index < (uint)_graphics.Length ? _graphics[index] : (byte)0xFF;

    /// <summary>
    ///  Writes a register of the graphics controller.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <param name="value">The byte.</param>
    internal void WriteGraphics(int index, byte value)
    {
        if ((uint)index >= (uint)_graphics.Length) { return; }
        _graphics[index] = (byte)(value & GraphicsBits[index]);
    }

    /// <summary>
    ///  Gets whether an address is in the window that the miscellaneous register opens for the processor.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsMapped(uint address) => ((_graphics[6] >> 2) & 3) switch
    {
        0 => (address & 0xE0000) == 0xA0000,
        1 => (address & 0xF0000) == 0xA0000,
        2 => (address & 0xF8000) == 0xB0000,
        _ => (address & 0xF8000) == 0xB8000
    };

    /// <summary>
    ///  Reads a byte for the processor, which fills the latches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Read(uint address)
    {
        _latches = _cells[CellAddress(address)];
        return Select(address, _latches);
    }

    /// <summary>
    ///  Reads a byte as the processor would, with no side effect.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Peek(uint address) => Select(address, _cells[CellAddress(address)]);

    /// <summary>
    ///  Writes a byte for the processor.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Write(uint address, byte value)
    {
        int planes = _sequencer[2];
        if ((_sequencer[4] & ChainFour) != 0)
        {
            planes &= 1 << (int)(address & 3);
        }
        else if ((_sequencer[4] & Sequential) == 0)
        {
            planes &= (address & 1) != 0 ? 0b1010 : 0b0101;
        }

        uint mask = PlaneArithmetic.Spread(planes);
        ref uint cell = ref _cells[CellAddress(address)];
        cell = (cell & ~mask) | (Combine(value) & mask);
    }

    private byte Select(uint address, uint cell)
    {
        if ((_graphics[5] & CompareRead) != 0)
        {
            return PlaneArithmetic.Compare(cell, _graphics[2], _graphics[7]);
        }

        int plane = _graphics[4];
        if ((_sequencer[4] & ChainFour) != 0)
        {
            plane = (int)(address & 3);
        }
        else if ((_graphics[5] & OddEven) != 0)
        {
            plane = (plane & 2) | (int)(address & 1);
        }

        return (byte)(cell >> (plane * 8));
    }

    private uint Combine(byte value)
    {
        int rotate = _graphics[3];
        byte mask = _graphics[8];
        switch (_graphics[5] & 3)
        {
            case 0:
                uint data = PlaneArithmetic.SetOrRotate(value, rotate, _graphics[0], _graphics[1]);
                return PlaneArithmetic.Combine(data, _latches, rotate, mask);

            case 1:
                return _latches;

            case 2:
                return PlaneArithmetic.Combine(PlaneArithmetic.Spread(value), _latches, rotate, mask);

            default:
                // The processor's byte is one more bit mask, and the set/reset register the data of every plane.
                mask &= byte.RotateRight(value, rotate & 7);
                return PlaneArithmetic.Combine(PlaneArithmetic.Spread(_graphics[0]), _latches, rotate, mask);
        }
    }

    // The processor's address in the planes. The bits that choose a plane leave their places to others.
    private int CellAddress(uint address)
    {
        int window = (_graphics[6] >> 2) & 3;
        int cell = (int)(window < 2 ? address & 0xFFFF : address & 0x7FFF);
        if ((_sequencer[4] & ChainFour) != 0)
        {
            cell = (cell & ~3) | (cell >> 14);
        }
        else if ((_graphics[6] & 2) != 0)
        {
            bool isOdd = window == 0 ? (address & 0x10000) != 0 : !IsLowPage;
            cell = (cell & ~1) | (isOdd ? 1 : 0);
        }

        return cell & Mask;
    }
}
