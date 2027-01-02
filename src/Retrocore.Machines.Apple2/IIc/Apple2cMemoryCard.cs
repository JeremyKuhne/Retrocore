// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The Apple IIc Memory Expansion Card: 256 KB to 1 MB of RAM behind an address register and a data register, which the
///  machine's firmware uses as a RAM disk in port 4.
/// </summary>
/// <remarks>
///  <para>
///   From the card's manual [1 ch. 2]. The address is 20 bits, at <c>$C0C0</c> to <c>$C0C2</c>, low byte first, and each
///   access of the data register at <c>$C0C3</c> goes on to the next byte. The upper half of <c>$C0C2</c> reads as ones: the
///   card's test in the ROMs of versions 3 and 4 compares it so, and their driver takes any one there to mean that the
///   card is present. What an address without RAM reads as is not documented. Here it is <c>$FF</c>, as MAME's machine showed
///   when run,
///   and the firmware finds the size by writing.
///  </para>
///  <para>
///   The RAM has its own refresh, so a reset leaves it, and <c>Control-Open Apple-Reset</c> can start the machine from
///   it.
///  </para>
///  <para>
///   Reference: [1] <em>Apple IIc Memory Expansion Card Reference Manual</em> (Apple).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2cMemoryCard
{
    /// <summary>
    ///  The width of the card's address, in bits.
    /// </summary>
    public const int AddressBits = 20;

    /// <summary>
    ///  The kilobytes in each of the card's four rows of chips.
    /// </summary>
    public const int RowKilobytes = 256;

    private const int AddressMask = (1 << AddressBits) - 1;

    private readonly byte[] _ram;
    private int _address;

    /// <summary>
    ///  Creates a card.
    /// </summary>
    /// <param name="kilobytes">Its RAM: 256, 512, 768 or 1024.</param>
    /// <exception cref="ArgumentOutOfRangeException">The card has no such size.</exception>
    public Apple2cMemoryCard(int kilobytes)
    {
        if (kilobytes is < RowKilobytes or > 4 * RowKilobytes || kilobytes % RowKilobytes != 0)
        {
            throw new ArgumentOutOfRangeException(nameof(kilobytes), "The card has 256, 512, 768 or 1024 KB.");
        }

        _ram = new byte[kilobytes * 1024];
    }

    /// <summary>
    ///  Gets the card's RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the card's size in kilobytes.
    /// </summary>
    public int Kilobytes => _ram.Length / 1024;

    /// <summary>
    ///  Reads a register, going on to the next byte after the data register's.
    /// </summary>
    /// <param name="register">The register, 0 to 3.</param>
    /// <returns>The byte.</returns>
    internal byte Read(int register)
    {
        byte value = Peek(register);
        if (register == 3) { Advance(); }
        return value;
    }

    /// <summary>
    ///  Reads a register, changing nothing.
    /// </summary>
    /// <param name="register">The register, 0 to 3.</param>
    /// <returns>The byte.</returns>
    internal byte Peek(int register) => register switch
    {
        0 => (byte)_address,
        1 => (byte)(_address >> 8),
        2 => (byte)(0xF0 | (_address >> 16)),
        _ => _address < _ram.Length ? _ram[_address] : (byte)0xFF
    };

    /// <summary>
    ///  Writes a register, going on to the next byte after the data register's.
    /// </summary>
    /// <param name="register">The register, 0 to 3.</param>
    /// <param name="value">The byte.</param>
    internal void Write(int register, byte value)
    {
        if (register == 3)
        {
            if (_address < _ram.Length) { _ram[_address] = value; }
            Advance();
            return;
        }

        int shift = register * 8;
        _address = ((_address & ~(0xFF << shift)) | (value << shift)) & AddressMask;
    }

    private void Advance() => _address = (_address + 1) & AddressMask;
}
