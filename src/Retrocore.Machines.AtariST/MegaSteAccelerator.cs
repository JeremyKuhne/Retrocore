// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Mega STE's clock switch and cache: its 68000 runs at 8 or 16 MHz, and at 16 can have a cache of 16 KB.
/// </summary>
/// <remarks>
///  <para>
///   The register is bits 0 and 1 of <c>$FF8E21</c> [1], bit 1 for 16 MHz and bit 0 for the cache: programs write
///   <c>$F4</c>, <c>$FE</c> and <c>$FF</c> [2]. A reset clears both. Its other bits read as 1s, in the model's reading,
///   and the cache without the 16 MHz does nothing.
///  </para>
///  <para>
///   At 16 MHz the rest of the board keeps its 8 MHz: a bus cycle starts with the board's next clock and takes as long
///   as the 8 MHz 68000's, and only what the 68000 does inside is faster. The cache answers in the 68000's own four
///   clocks. It has 8,192 words, each with a tag of its own [1]: address lines 1 to 13 choose the word, and 14 to 23
///   are the tag. A write goes to memory, and to the cache if it has the word, by bytes.
///  </para>
///  <para>
///   The equations of the PALs around it aren't known. The one that chooses what is cached sees address lines 20 to
///   23 [1], so it can choose by the megabyte: memory and the ROM's are taken. The disk DMA writes to memory without
///   the 68000's address lines, so the cache can't follow it, and TOS 2.06 never clears the cache: so the bus given to
///   another master is taken to empty it, as its tags' chips have a line for. It then always has what memory has, and
///   here only the tags are kept.
///  </para>
///  <para>
///   References: [1] the Mega STE's schematic, revision 2 (Atari, 25 April 1990), sheet 1; [2] <em>The Atari
///   Compendium</em> (SDS, 1992), appendix B.
///  </para>
/// </remarks>
public sealed class MegaSteAccelerator
{
    /// <summary>
    ///  The words the cache has.
    /// </summary>
    public const int CacheWords = 8192;

    private const byte CacheBit = 0x01;
    private const byte SpeedBit = 0x02;
    private const int ShortestCycle = 4;
    private const int TagShift = 14;

    // Each word's address lines 14 to 23, with 1 added, or 0 for a word that has nothing.
    private readonly ushort[] _tags = new ushort[CacheWords];
    private bool _isEmpty = true;

    /// <summary>
    ///  Gets whether the 68000 runs at 16 MHz.
    /// </summary>
    public bool IsFast { get; private set; }

    /// <summary>
    ///  Gets whether the 68000 uses the cache.
    /// </summary>
    public bool UsesCache { get; private set; }

    /// <summary>
    ///  Gets or sets the register.
    /// </summary>
    internal byte Control
    {
        get => (byte)(0xFC | (IsFast ? SpeedBit : 0) | (UsesCache ? CacheBit : 0));
        set
        {
            IsFast = (value & SpeedBit) != 0;
            UsesCache = (value & CacheBit) != 0;
            Empty();
        }
    }

    /// <summary>
    ///  Gets or sets whether the 68000's step starts in the second half of a clock of the board's.
    /// </summary>
    internal bool StartsHalfway { get; set; }

    /// <summary>
    ///  Empties the cache.
    /// </summary>
    internal void Empty()
    {
        if (_isEmpty) { return; }
        Array.Clear(_tags);
        _isEmpty = true;
    }

    /// <summary>
    ///  Gives the end of a bus cycle that started at 16 MHz, in the 68000's clocks.
    /// </summary>
    /// <param name="response">Its end on the board, with waits in the board's clocks.</param>
    /// <param name="address">Its address.</param>
    /// <param name="isCached">Whether the cache takes the address.</param>
    /// <param name="isRead">Whether it is a read.</param>
    /// <returns>Its end for the 68000.</returns>
    internal BusResponse Accelerate(BusResponse response, uint address, bool isCached, bool isRead)
    {
        if (isCached && isRead && UsesCache && response.Ending == BusEnding.Acknowledged)
        {
            ref ushort tag = ref _tags[(int)(address >> 1) & (CacheWords - 1)];
            ushort wanted = (ushort)((address >> TagShift) + 1);
            if (tag == wanted) { return BusResponse.Acknowledged; }
            tag = wanted;
            _isEmpty = false;
        }

        // The board's cycle in the 68000's clocks, with the half clock before it.
        int clocks = (2 * (ShortestCycle + response.WaitClocks)) + (StartsHalfway ? 1 : 0);
        return new(response.Ending, (byte)(clocks - ShortestCycle));
    }
}
