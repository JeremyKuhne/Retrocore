// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The Peripheral Expansion System's 32K memory expansion card: 8 KB at <c>&gt;2000</c>-<c>&gt;3FFF</c> and 24 KB at
///  <c>&gt;A000</c>-<c>&gt;FFFF</c>.
/// </summary>
/// <remarks>
///  <para>
///   The card is 32K x 8 of dynamic RAM in four 8 KB segments, <c>&gt;2000</c>, <c>&gt;A000</c>, <c>&gt;C000</c> and
///   <c>&gt;E000</c>, decoded from the address lines and MEMEN; it has no CRU bits and no DSR, and doesn't drive
///   READY (Peripheral Expansion System Theory of Operation, §8.3-8.4, §10.7-10.9). <see cref="Ram"/> holds the
///   segments in address order: <c>&gt;2000</c>-<c>&gt;3FFF</c> first, then <c>&gt;A000</c>-<c>&gt;FFFF</c>.
///  </para>
///  <para>
///   The card doesn't take the system RESET (§8.2), so the console's power-on leaves it as it was. This model's
///   readings: it starts as zeros, where a dynamic RAM's contents at power-up are whatever its cells settle to, and
///   it keeps them over the console's power cycle, which this model takes not to reach the box.
///  </para>
///  <para>
///   A console modified to hold the same 32K itself, on the 16-bit bus, is <see cref="Ti99Bus.ExpansionRam"/>.
///  </para>
/// </remarks>
public sealed class Ti99MemoryExpansion : Ti99PeripheralCard
{
    /// <summary>
    ///  The bytes of RAM.
    /// </summary>
    public const int Size = 0x8000;

    // The 8 KB segment at >2000, and the 24 KB from >A000 that follow it in the RAM.
    private const ushort LowStart = 0x2000;
    private const ushort LowEnd = 0x4000;
    private const ushort HighStart = 0xA000;
    private const int HighOffset = LowEnd - LowStart;

    private readonly byte[] _ram = new byte[Size];

    /// <summary>
    ///  Gets the RAM: <c>&gt;2000</c>-<c>&gt;3FFF</c>, then <c>&gt;A000</c>-<c>&gt;FFFF</c>.
    /// </summary>
    public Memory<byte> Ram => _ram;

    /// <summary>
    ///  Gets the offset in <see cref="Ram"/> of an address the card answers.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The offset, or -1 when the card doesn't answer the address.</returns>
    public static int OffsetOf(ushort address) => address switch
    {
        >= LowStart and < LowEnd => address - LowStart,
        >= HighStart => address - HighStart + HighOffset,
        _ => -1
    };

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address) => OffsetOf(address) is >= 0 and var offset ? _ram[offset] : null;

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (OffsetOf(address) is >= 0 and var offset)
        {
            _ram[offset] = value;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RAM is kept: the card takes no RESET.
    ///  </para>
    /// </remarks>
    public override void PowerOn()
    {
    }
}
