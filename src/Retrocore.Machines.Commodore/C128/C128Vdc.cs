// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 8563 VDC's registers and its own RAM, as the processor reaches them: the address and data registers at
///  <c>$D600</c> and <c>$D601</c>, the update address, the data register's reads and writes, and block write and block
///  copy. The display is step D1d's.
/// </summary>
/// <remarks>
///  <para>
///   From the guide's chapter 10 ("Programming the 80-column (8563) chip": "Block write and block copy", and the
///   register descriptions after it). <c>$D600</c> written selects a register; read, it is the status register, whose
///   bit 7 (update ready) is always 1 here, since every access completes at once. <c>$D601</c> reads and writes the
///   selected register.
///  </para>
///  <para>
///   R18/R19 are the update address, high byte first. Writing either makes the chip read that location into R31.
///   Reading R31 returns that byte, then the chip steps the address and reads the next location into R31; writing R31
///   writes the location, steps the address and reads the next. Writing R30, the word count, runs a block write of
///   R31's byte (R24 bit 7 clear) or a block copy from the source address in R32/R33 (bit 7 set) over that many
///   locations, stepping R18/R19 (and R32/R33) past them. The guide says both that the chip reads the next location
///   into R31 after a write and that a block write writes "the data in R31", so the byte written last is kept apart
///   from the byte read, and a block write repeats the former (inferred). The guide's note that "one write cycle will
///   follow the initial write of data to R31" is why it says to write one less than the count wanted. The status
///   register's other bits (VBLANK, the light pen and the version in bits 0-2) read 0 until D1d; version 0 is the
///   8563-R7A in the guide's version table. The kernal (318020, at <c>$E17E</c>) reads the version and, when it is not
///   0, writes a further register table.
///  </para>
///  <para>
///   The RAM is the flat 128's 16K of 4416s (<c>parts.txt</c>: U23 and U25; R28 bit 4 is 0 for them, the guide
///   says). The chip "internally calculates 16-bit RAM addresses" (the guide's R28 entry), so R18/R19 and R32/R33
///   count all 16 bits, and the RAM sees the low 14, whatever R28 says: an inference from the 16K, since the guide's
///   row and column table for 4416s does not settle which address lines reach the RAM. A word count of 0 is taken as
///   256 (inferred: R30 is eight bits and a write starts the operation).
///  </para>
/// </remarks>
internal sealed class C128Vdc
{
    private const int UpdateHigh = 18;
    private const int UpdateLow = 19;
    private const int CopyMode = 24;
    private const int WordCount = 30;
    private const int Data = 31;
    private const int SourceHigh = 32;
    private const int SourceLow = 33;
    private const int AddressMask = 0x3FFF;

    private readonly byte[] _ram = new byte[0x4000];
    private readonly byte[] _registers = new byte[0x40];
    private int _selected;

    // The byte last written to R31, which a block write repeats; R31's reads return the location the chip read last.
    private byte _written;

    /// <summary>
    ///  Gets the VDC's RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the update address, R18/R19, all 16 bits.
    /// </summary>
    public int UpdateAddress => (_registers[UpdateHigh] << 8) | _registers[UpdateLow];

    /// <summary>
    ///  Reads <c>$D600</c> (even) or <c>$D601</c> (odd).
    /// </summary>
    /// <param name="offset">The offset from <c>$D600</c>; bit 0 is decoded.</param>
    /// <returns>The status register, or the selected register.</returns>
    public byte Read(int offset)
    {
        if ((offset & 1) == 0)
        {
            return 0x80;
        }

        byte value = _registers[_selected];
        if (_selected == Data)
        {
            SetUpdateAddress(UpdateAddress + 1);
        }

        return value;
    }

    /// <summary>
    ///  Reads <c>$D600</c> or <c>$D601</c> without a read's side effects: reading R31 does not step the address.
    /// </summary>
    /// <param name="offset">The offset from <c>$D600</c>; bit 0 is decoded.</param>
    /// <returns>The status register, or the selected register.</returns>
    public byte Peek(int offset) => (offset & 1) == 0 ? (byte)0x80 : _registers[_selected];

    /// <summary>
    ///  Writes <c>$D600</c> (even, selecting a register) or <c>$D601</c> (odd, the selected register).
    /// </summary>
    /// <param name="offset">The offset from <c>$D600</c>; bit 0 is decoded.</param>
    /// <param name="value">The byte.</param>
    public void Write(int offset, byte value)
    {
        if ((offset & 1) == 0)
        {
            _selected = value & 0x3F;
            return;
        }

        switch (_selected)
        {
            case UpdateHigh or UpdateLow:
                _registers[_selected] = value;
                Fetch();
                break;
            case Data:
                _written = value;
                _ram[UpdateAddress & AddressMask] = value;
                SetUpdateAddress(UpdateAddress + 1);
                break;
            case WordCount:
                _registers[WordCount] = value;
                RunBlock(value == 0 ? 256 : value);
                break;
            default:
                _registers[_selected] = value;
                break;
        }
    }

    // Writes R31's byte, or copies from R32/R33, to count locations from R18/R19.
    private void RunBlock(int count)
    {
        bool copy = (_registers[CopyMode] & 0x80) != 0;
        int destination = UpdateAddress;
        int source = (_registers[SourceHigh] << 8) | _registers[SourceLow];
        byte data = _written;
        for (int i = 0; i < count; i++)
        {
            if (copy)
            {
                data = _ram[source & AddressMask];
                source++;
            }

            _ram[destination & AddressMask] = data;
            destination = (destination + 1) & 0xFFFF;
        }

        if (copy)
        {
            _registers[SourceHigh] = (byte)(source >> 8);
            _registers[SourceLow] = (byte)source;
        }

        _registers[UpdateHigh] = (byte)(destination >> 8);
        _registers[UpdateLow] = (byte)destination;
        Fetch();
    }

    private void SetUpdateAddress(int address)
    {
        address &= 0xFFFF;
        _registers[UpdateHigh] = (byte)(address >> 8);
        _registers[UpdateLow] = (byte)address;
        Fetch();
    }

    // The chip reads the update address into R31.
    private void Fetch() => _registers[Data] = _ram[UpdateAddress & AddressMask];
}
