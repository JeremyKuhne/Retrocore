// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A memory expansion card: RAM at <c>&gt;2000</c>-<c>&gt;3FFF</c> and <c>&gt;A000</c>-<c>&gt;FFFF</c>, all of the
///  card's or the part of it the card has switched there.
/// </summary>
/// <remarks>
///  <para>
///   The RAM starts as zeros, a model's reading: a RAM's contents at power-up are whatever its cells settle to. It
///   keeps them over the console's power cycle, which this model takes not to reach the box's supply.
///  </para>
/// </remarks>
public abstract class Ti99MemoryCard : Ti99PeripheralCard
{
    private readonly byte[] _ram;

    /// <summary>
    ///  Creates a card with no CRU bits.
    /// </summary>
    /// <param name="size">The bytes of RAM.</param>
    protected Ti99MemoryCard(int size) => _ram = new byte[size];

    /// <summary>
    ///  Creates a card with a CRU block, and no DSR ROM.
    /// </summary>
    /// <param name="cruBase">The block's CRU address.</param>
    /// <param name="size">The bytes of RAM.</param>
    protected Ti99MemoryCard(ushort cruBase, int size)
        : base(cruBase, ReadOnlyMemory<byte>.Empty) => _ram = new byte[size];

    /// <summary>
    ///  Gets all the card's RAM.
    /// </summary>
    public Memory<byte> Ram => _ram;

    /// <summary>
    ///  Gets what the card is and what it has switched in, for a debugger, such as <c>the 32K memory expansion</c>.
    /// </summary>
    public abstract string Description { get; }

    /// <summary>
    ///  Gets the offset in <see cref="Ram"/> an address reaches now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The offset, or -1 when no RAM answers the address.</returns>
    public abstract int Locate(ushort address);

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address) => Locate(address) is >= 0 and var offset ? _ram[offset] : null;

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (Locate(address) is >= 0 and var offset)
        {
            _ram[offset] = value;
        }
    }
}
