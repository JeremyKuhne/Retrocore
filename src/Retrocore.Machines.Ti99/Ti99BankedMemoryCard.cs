// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A memory card of 32K banks: one bank at a time fills <c>&gt;2000</c>-<c>&gt;3FFF</c> and
///  <c>&gt;A000</c>-<c>&gt;FFFF</c>, chosen by the CRU bits after its block's first. It is Foundation Computing's 128K
///  card (<see cref="Foundation"/>) or Myarc's 128K or 512K Memory Expansion Card (<see cref="Myarc"/>), without
///  their DSR ROMs.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the cards' documents, by their numbers in <c>docs/backlog/Ti99.md</c>: [50] Foundation's, [51]
///   Myarc's and [49] the <i>TI Hardware Manual</i> compendium. The block's bit 1 is the bank number's least
///   significant bit, bit 2 the next, and a 512K card has bits 3 and 4 too [49] [50] [51]. Each bank is mapped as four
///   8 KB segments, in address order [50]. Bank 0 is the standard 32K, and the console's RESET selects it [50], which
///   is taken to be so of Myarc's card too.
///  </para>
///  <para>
///   The cards' DSR ROMs, which make the other banks a RAM disk or a print spooler, are not modeled, so the block's
///   first bit does nothing. Nor is the second place Myarc's cards respond at, <c>&gt;1900</c> [49].
///  </para>
/// </remarks>
public sealed class Ti99BankedMemoryCard : Ti99MemoryCard
{
    /// <summary>
    ///  The bytes in a bank.
    /// </summary>
    public const int BankSize = 0x8000;

    // The block's bits that choose the bank: the ones after the first, as many as the banks need.
    private readonly int _bankMask;
    private readonly string _name;

    private Ti99BankedMemoryCard(ushort cruBase, int banks, string name)
        : base(cruBase, banks * BankSize)
    {
        _bankMask = banks - 1;
        _name = name;
    }

    /// <summary>
    ///  Gets the selected bank, from 0.
    /// </summary>
    public int Bank { get; private set; }

    /// <inheritdoc/>
    public override string Description => $"{_name} (bank {Bank} of 0-{_bankMask})";

    /// <summary>
    ///  Creates Foundation Computing's 128K card, at CRU <c>&gt;1E00</c>.
    /// </summary>
    /// <returns>The card.</returns>
    public static Ti99BankedMemoryCard Foundation() => new(0x1E00, banks: 4, "Foundation's 128K card");

    /// <summary>
    ///  Creates Myarc's Memory Expansion Card, at CRU <c>&gt;1000</c>.
    /// </summary>
    /// <param name="large">Whether it has 512K of RAM rather than 128K.</param>
    /// <returns>The card.</returns>
    public static Ti99BankedMemoryCard Myarc(bool large) =>
        large ? new(0x1000, banks: 16, "Myarc's 512K card") : new(0x1000, banks: 4, "Myarc's 128K card");

    /// <inheritdoc/>
    public override int Locate(ushort address) =>
        Ti99MemoryExpansion.OffsetOf(address) is >= 0 and var offset ? (Bank * BankSize) + offset : -1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RAM is kept, and bank 0 selected.
    ///  </para>
    /// </remarks>
    public override void PowerOn()
    {
        base.PowerOn();
        Bank = 0;
    }

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        if (bit is 0 or > 4) { return; }
        int mask = (1 << (bit - 1)) & _bankMask;
        Bank = value ? Bank | mask : Bank & ~mask;
    }
}
