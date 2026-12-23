// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A card in the Peripheral Expansion System: the memory it answers on the I/O port, the CRU bits of its device
///  block, and its device service routine (DSR) ROM, paged in at <c>&gt;4000</c>-<c>&gt;5FFF</c> by its block's first
///  bit.
/// </summary>
/// <remarks>
///  <para>
///   A card with a DSR has a CRU base from <c>&gt;1000</c> to <c>&gt;1F00</c>: its block is the 128 bits from there,
///   decoded by A3-A7, with A8-A14 the bit in the block. The block's first output bit enables the DSR ROM's data
///   buffer, so the ROM answers <c>&gt;4000</c>-<c>&gt;5FFF</c> only while that bit is 1; the console keeps more than
///   one from being on (TI-99/4A Console and Peripheral Expansion System Technical Data, B.1.6, D.3.1-D.3.2). The
///   console's power-up search turns each block's bit on in turn from <c>&gt;1000</c> to <c>&gt;1F00</c> and runs
///   the power-up routines the ROMs' headers list (B.1.4, D.4.3); that is the console ROM's code. TI's
///   memory expansion has neither a DSR nor a CRU block; other makers' memory cards have a block without a DSR ROM
///   here.
///  </para>
///  <para>
///   The I/O port's power-up RESET turns the bit off, paging the DSR ROM out (Technical Data B.1.3.2, "where
///   possible"; the RS232 and disk controller cards' specifications require it, Peripheral Expansion System Theory of
///   Operation §5.10.1, §11.7), and a card's <see cref="PowerOn"/> does it.
///  </para>
/// </remarks>
public abstract class Ti99PeripheralCard
{
    /// <summary>
    ///  The bytes of the DSR ROM's space, <c>&gt;4000</c>-<c>&gt;5FFF</c>.
    /// </summary>
    public const int DsrSpace = 0x2000;

    /// <summary>
    ///  The first address of the DSR ROM's space.
    /// </summary>
    public const ushort DsrStart = 0x4000;

    // The CRU bits in a device block (A8-A14).
    private const int BlockBits = 128;

    private readonly ReadOnlyMemory<byte> _dsrRom;
    private readonly int _firstBit;

    /// <summary>
    ///  Creates a card with no DSR and no CRU block.
    /// </summary>
    protected Ti99PeripheralCard()
    {
        _firstBit = -1;
    }

    /// <summary>
    ///  Creates a card whose CRU block starts at <paramref name="cruBase"/>, with a DSR ROM.
    /// </summary>
    /// <param name="cruBase">
    ///  The block's CRU address: <c>&gt;1000</c> to <c>&gt;1F00</c>, a multiple of <c>&gt;100</c>.
    /// </param>
    /// <param name="dsrRom">The DSR ROM's image from <c>&gt;4000</c>, up to 8 KB.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="cruBase"/> is not a peripheral's CRU base.
    /// </exception>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is longer than 8 KB.</exception>
    protected Ti99PeripheralCard(ushort cruBase, ReadOnlyMemory<byte> dsrRom)
    {
        if (cruBase is < 0x1000 or > 0x1F00 || (cruBase & 0xFF) != 0)
        {
            throw new ArgumentOutOfRangeException(
                nameof(cruBase),
                $">{cruBase:X4} is not a peripheral's CRU base: >1000 to >1F00 by >100.");
        }

        if (dsrRom.Length > DsrSpace)
        {
            throw new ArgumentException(
                $"A DSR ROM is up to {DsrSpace} bytes; this one has {dsrRom.Length}.",
                nameof(dsrRom));
        }

        CruBase = cruBase;
        _dsrRom = dsrRom;
        _firstBit = cruBase >> 1;
    }

    /// <summary>
    ///  Gets the CRU address of the card's block, or 0 for a card with none.
    /// </summary>
    public ushort CruBase { get; }

    /// <summary>
    ///  Gets the DSR ROM's image from <c>&gt;4000</c>, empty for a card with none.
    /// </summary>
    public ReadOnlyMemory<byte> DsrRom => _dsrRom;

    /// <summary>
    ///  Gets whether the block's first bit is on, so the DSR ROM answers <c>&gt;4000</c>-<c>&gt;5FFF</c>.
    /// </summary>
    public bool IsDsrSelected { get; private protected set; }

    /// <summary>
    ///  Gets the memory area of <c>&gt;4000</c>-<c>&gt;5FFF</c> while the card is selected, which tells its DSR
    ///  ROM from the other cards'.
    /// </summary>
    public virtual Ti99MemoryArea DsrArea => Ti99MemoryArea.Dsr;

    /// <summary>
    ///  Reads one byte cycle; the DSR ROM's while it is selected, by default.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <returns>The byte the card drives onto D0-D7, or <see langword="null"/> when it drives none.</returns>
    public virtual byte? ReadMemory(ushort address) => PeekMemory(address);

    /// <summary>
    ///  Reads a byte without a bus cycle, as <see cref="ReadMemory"/> would give it, with no effect.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <returns>The byte, or <see langword="null"/> when the card drives none there.</returns>
    public virtual byte? PeekMemory(ushort address)
    {
        int offset = address - DsrStart;
        return IsDsrSelected && offset >= 0 && offset < _dsrRom.Length ? _dsrRom.Span[offset] : null;
    }

    /// <summary>
    ///  Gets what is at an address of <c>&gt;4000</c>-<c>&gt;5FFF</c> on the card; the DSR ROM while it is selected, by
    ///  default.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The kind, or <see cref="MemoryKind.None"/> when the card has nothing there.</returns>
    public virtual MemoryKind KindAt(ushort address) =>
        PeekMemory(address) is null ? MemoryKind.None : MemoryKind.Rom;

    /// <summary>
    ///  Writes one byte cycle; a DSR ROM ignores it.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <param name="value">The byte on D0-D7.</param>
    public virtual void WriteMemory(ushort address, byte value)
    {
    }

    /// <summary>
    ///  Samples CRUIN, answered for a bit in the card's block.
    /// </summary>
    /// <param name="bitAddress">The bit address on A3-A14.</param>
    /// <returns>The bit, or <see langword="null"/> when the card doesn't drive CRUIN.</returns>
    public bool? ReadCru(ushort bitAddress)
    {
        int bit = bitAddress - _firstBit;
        return _firstBit >= 0 && bit is >= 0 and < BlockBits ? ReadBlockBit(bit) : null;
    }

    /// <summary>
    ///  Puts a bit on CRUOUT; a card takes the bits of its block, the first selecting its DSR ROM.
    /// </summary>
    /// <param name="bitAddress">The bit address on A3-A14.</param>
    /// <param name="value">The bit.</param>
    public void WriteCru(ushort bitAddress, bool value)
    {
        int bit = bitAddress - _firstBit;
        if (_firstBit < 0 || bit is < 0 or >= BlockBits)
        {
            return;
        }

        if (bit == 0)
        {
            IsDsrSelected = value;
        }

        WriteBlockBit(bit, value);
    }

    /// <summary>
    ///  Runs the card for processor clocks that have passed; a card with no clocked parts does nothing.
    /// </summary>
    /// <param name="clocks">The processor clocks, wait states included.</param>
    public virtual void Advance(long clocks)
    {
    }

    /// <summary>
    ///  Takes the processor clocks the card has held READY low in its cycles since the last call; none by default.
    /// </summary>
    /// <returns>The clocks.</returns>
    public virtual long TakeReadyClocks() => 0;

    /// <summary>
    ///  Gets whether the card holds INTA low; never by default.
    /// </summary>
    public virtual bool Interrupt => false;

    /// <summary>
    ///  Takes the console's power-on, whose system RESET deselects the DSR ROM.
    /// </summary>
    public virtual void PowerOn() => IsDsrSelected = false;

    /// <summary>
    ///  Reads one of the block's input bits.
    /// </summary>
    /// <param name="bit">The bit in the block, 0 to 127.</param>
    /// <returns>The bit, or <see langword="null"/> when the card doesn't drive it.</returns>
    protected virtual bool? ReadBlockBit(int bit) => null;

    /// <summary>
    ///  Takes one of the block's output bits; the first has already selected or deselected the DSR ROM.
    /// </summary>
    /// <param name="bit">The bit in the block, 0 to 127.</param>
    /// <param name="value">The bit.</param>
    protected virtual void WriteBlockBit(int bit, bool value)
    {
    }
}
