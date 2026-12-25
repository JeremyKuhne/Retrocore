// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The Enhanced Graphics Adapter's memory: four planes of up to 64K, and the parts of the sequencer and the graphics
///  controllers that stand between them and the processor.
/// </summary>
/// <remarks>
///  <para>
///   A plane's bytes are 8 bits of the 32 at each address, plane 0's the lowest, so one operation works on all four at
///   once, as the two graphics controllers do.
///  </para>
///  <para>
///   IBM's description says that a 1 in the color don't care register makes a compare ignore the plane. Its BIOS reads
///   a character back from the screen in modes 0Dh to 10h with a compare, and has 0Fh there, or 5 or 0Ah where a byte
///   is in two planes alone, so a 1 makes the plane count.
///  </para>
/// </remarks>
public sealed class EgaMemory
{
    private const int PlaneBank = 0x4000;

    // The sequencer's memory mode register.
    private const int ExtendedMemory = 0x02;
    private const int Sequential = 0x04;

    // The graphics controllers' mode register.
    private const int CompareRead = 0x08;
    private const int OddEven = 0x10;

    private readonly uint[] _cells;
    private readonly byte[] _sequencer = new byte[8];
    private readonly byte[] _graphics = new byte[16];
    private uint _latches;

    /// <summary>
    ///  Creates the memory, cleared.
    /// </summary>
    /// <param name="kilobytes">64, 128 with the Graphics Memory Expansion Card, or 256 with that filled.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="kilobytes"/> is another size.</exception>
    internal EgaMemory(int kilobytes)
    {
        if (kilobytes is not (64 or 128 or 256))
        {
            throw new ArgumentOutOfRangeException(
                nameof(kilobytes),
                $"The Enhanced Graphics Adapter has 64K, 128K or 256K, not {kilobytes}K.");
        }

        _cells = new uint[kilobytes * 256];
    }

    /// <summary>
    ///  Gets the size of a plane in bytes.
    /// </summary>
    public int PlaneSize => _cells.Length;

    /// <summary>
    ///  Gets the sequencer's registers.
    /// </summary>
    public ReadOnlySpan<byte> Sequencer => _sequencer;

    /// <summary>
    ///  Gets the graphics controllers' registers.
    /// </summary>
    public ReadOnlySpan<byte> Graphics => _graphics;

    /// <summary>
    ///  Gets or sets the miscellaneous output register's page bit, which chooses the odd or the even addresses of the
    ///  planes for the modes that chain an odd one to an even one.
    /// </summary>
    internal bool IsLowPage { get; set; }

    // The sequencer picks the 16K bank with address bits 14 and 15 only when told that the expansion is there.
    private int Mask => (_sequencer[4] & ExtendedMemory) != 0 ? 0xFFFF : PlaneBank - 1;

    /// <summary>
    ///  Reads a byte of a plane.
    /// </summary>
    /// <param name="plane">The plane, 0 to 3.</param>
    /// <param name="address">The address in the plane.</param>
    /// <returns>The byte, or FFh where there is no memory.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such plane or address.</exception>
    public byte Peek(int plane, int address)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)plane, 3u, nameof(plane));
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)address, 0xFFFFu, nameof(address));
        return (byte)(Cell(address) >> (plane * 8));
    }

    /// <summary>
    ///  Reads the four planes for the picture.
    /// </summary>
    /// <param name="address">The address, 16 bits.</param>
    /// <returns>The planes' bytes, plane 0's the lowest.</returns>
    internal uint Fetch(int address) => Cell(address & Mask);

    /// <summary>
    ///  Reads a character's shape, which is in plane 2: 32 bytes to a character, and a font at the start of each 16K.
    /// </summary>
    /// <param name="attribute">The character's attribute, whose bit 3 picks one of the two fonts in use.</param>
    /// <param name="character">The character's code.</param>
    /// <param name="line">The line in the character.</param>
    /// <returns>The byte.</returns>
    internal byte FetchFont(int attribute, int character, int line)
    {
        int select = _sequencer[3];
        int font = (attribute & 8) != 0 ? (select >> 2) & 3 : select & 3;
        return (byte)(Fetch((font * PlaneBank) | (character << 5) | line) >> 16);
    }

    /// <summary>
    ///  Writes a register of the sequencer.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <param name="value">The byte.</param>
    internal void WriteSequencer(int index, byte value)
    {
        if (index >= _sequencer.Length) { return; }
        _sequencer[index] = value;

        // The asynchronous reset clears the font register too.
        if ((_sequencer[0] & 1) == 0) { _sequencer[3] = 0; }
    }

    /// <summary>
    ///  Writes a register of the graphics controllers.
    /// </summary>
    /// <param name="index">The register.</param>
    /// <param name="value">The byte.</param>
    internal void WriteGraphics(int index, byte value) => _graphics[index & 0x0F] = value;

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
        _latches = Cell(CellAddress(address));
        return Select(address, _latches);
    }

    /// <summary>
    ///  Reads a byte as the processor would, with no side effect.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Peek(uint address) => Select(address, Cell(CellAddress(address)));

    /// <summary>
    ///  Writes a byte for the processor.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Write(uint address, byte value)
    {
        int planes = _sequencer[2] & 0x0F;
        if ((_sequencer[4] & Sequential) == 0) { planes &= (address & 1) != 0 ? 0b1010 : 0b0101; }
        uint mask = Spread(planes);
        int index = CellAddress(address);
        if (index >= _cells.Length) { return; }
        ref uint cell = ref _cells[index];
        cell = (cell & ~mask) | (Combine(value) & mask);
    }

    // A bank whose chips aren't there leaves the lines high.
    private uint Cell(int address) => address < _cells.Length ? _cells[address] : uint.MaxValue;

    private byte Select(uint address, uint cell)
    {
        if ((_graphics[5] & CompareRead) != 0)
        {
            uint different = (cell ^ Spread(_graphics[2])) & Spread(_graphics[7]);
            different |= different >> 16;
            different |= different >> 8;
            return (byte)~different;
        }

        int plane = _graphics[4] & 3;
        if ((_graphics[5] & OddEven) != 0) { plane = (plane & 2) | (int)(address & 1); }
        return (byte)(cell >> (plane * 8));
    }

    // Write mode 3 isn't valid, and works here as 1: the copy of the latches.
    private uint Combine(byte value)
    {
        int mode = _graphics[5] & 3;
        if ((mode & 1) != 0) { return _latches; }
        uint data;
        if (mode == 2)
        {
            data = Spread(value);
        }
        else
        {
            uint enabled = Spread(_graphics[1]);
            data = (byte.RotateRight(value, _graphics[3] & 7) * 0x01010101u & ~enabled) | (Spread(_graphics[0]) & enabled);
        }

        data = ((_graphics[3] >> 3) & 3) switch
        {
            1 => data & _latches,
            2 => data | _latches,
            3 => data ^ _latches,
            _ => data
        };

        uint bits = _graphics[8] * 0x01010101u;
        return (data & bits) | (_latches & ~bits);
    }

    // The processor's address in the planes. When an odd plane is chained to an even one, address bit 0 has chosen
    // between them, and U29 (sheet 4) puts another in its place: with the expansion card the page bit, inverted, or bit
    // 16 in the 128K window, and without it bit 14, or in the 128K window bit 0 again.
    private int CellAddress(uint address)
    {
        int window = (_graphics[6] >> 2) & 3;
        int cell = (int)(window < 2 ? address & 0xFFFF : address & 0x7FFF);
        if ((_graphics[6] & 2) != 0)
        {
            bool hasExpansion = _cells.Length > PlaneBank;
            bool isOdd = window == 0
                ? (address & (hasExpansion ? 0x10000u : 1)) != 0
                : hasExpansion ? !IsLowPage : (address & 0x4000) != 0;

            cell = (cell & ~1) | (isOdd ? 1 : 0);
        }

        return cell & Mask;
    }

    // Each of the low four bits, as the eight of its plane.
    private static uint Spread(int planes) => (((uint)(planes & 0x0F) * 0x00204081) & 0x01010101) * 0xFF;
}
