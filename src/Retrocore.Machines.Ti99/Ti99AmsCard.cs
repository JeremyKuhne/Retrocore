// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The South West 99ers' Super AMS (Advanced Memory System) card: 128 KB to 1 MB of RAM in 4 KB pages, eight of them
///  at <c>&gt;2000</c>-<c>&gt;3FFF</c> and <c>&gt;A000</c>-<c>&gt;FFFF</c> through a 74LS612 memory mapper.
/// </summary>
/// <remarks>
///  <para>
///   Designed from [48] the card's schematic, revision 2, with Shawn Baron's article on programming it, and [49] the
///   <i>TI Hardware Manual</i> compendium's article by Bruce Harrison and Lew King, by their numbers in
///   <c>docs/backlog/Ti99.md</c>. The card's CRU block is at <c>&gt;1E00</c>, a 74LS259 whose three select lines are
///   A12-A14, so its eight bits repeat through the block; RESET clears them, and two are used [48]:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     Bit 0 puts the mapper's 16 registers at <c>&gt;4000</c>-<c>&gt;5FFF</c>, repeating. A11-A14 choose the
///     register, so both bytes of a word reach the same one, with the page number on D0-D7. A word's even byte is
///     written last, so the word's left byte is the one that stays [49].
///    </description>
///   </item>
///   <item>
///    <description>
///     Bit 1 turns the mapper on: an address's first four bits choose a register, whose page the area then shows.
///     With it off, those four bits are themselves the page: 2, 3 and <c>&gt;A</c>-<c>&gt;F</c> [49].
///    </description>
///   </item>
///  </list>
///  <para>
///   The RAM is one or two chips, of 128 KB or 512 KB, the page's bit <c>&gt;20</c> or <c>&gt;80</c> choosing between
///   them by the card's jumpers [48]. A page past a single chip reaches nothing; with 128 KB chips the page's first two
///   bits aren't decoded, so the pages repeat every <c>&gt;40</c>.
///  </para>
///  <para>
///   This model's readings: memory that isn't there leaves the bus undriven. The mapper's registers, which come up at
///   random and which RESET doesn't reach, start with the pages the areas have with the mapper off.
///  </para>
/// </remarks>
public sealed class Ti99AmsCard : Ti99MemoryCard
{
    /// <summary>
    ///  The bytes in a page.
    /// </summary>
    public const int PageSize = 0x1000;

    private const ushort Base = 0x1E00;
    private const int SmallChip = 0x20000;
    private const int LargeChip = 0x80000;

    private readonly byte[] _pages = new byte[16];

    /// <summary>
    ///  Creates the card.
    /// </summary>
    /// <param name="kilobytes">Its RAM: 128, 256, 512 or 1024 KB.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="kilobytes"/> is another size.</exception>
    public Ti99AmsCard(int kilobytes)
        : base(Base, Size(kilobytes))
    {
        for (int register = 0; register < _pages.Length; register++)
        {
            _pages[register] = (byte)register;
        }
    }

    /// <summary>
    ///  Gets the mapper's registers, each the page of the 4 KB its number starts.
    /// </summary>
    public ReadOnlySpan<byte> Pages => _pages;

    /// <summary>
    ///  Gets whether the mapper is on.
    /// </summary>
    public bool IsMapping { get; private set; }

    /// <inheritdoc/>
    public override string Description
    {
        get
        {
            string size = Ram.Length == 0x100000 ? "1 MB" : $"{Ram.Length / 1024}K";
            string low = string.Join(' ', _pages[0x2..0x4].Select(page => $">{page:X2}"));
            string high = string.Join(' ', _pages[0xA..].Select(page => $">{page:X2}"));
            string pages = IsMapping ? $"pages {low} and {high}" : "mapper off";
            return $"the {size} Super AMS card ({pages})";
        }
    }

    /// <inheritdoc/>
    public override int Locate(ushort address)
    {
        if (Ti99MemoryExpansion.OffsetOf(address) < 0) { return -1; }
        int area = address / PageSize;
        int page = IsMapping ? _pages[area] : area;

        // With 128 KB chips the page's >80 and >40 go nowhere.
        if (Ram.Length < LargeChip) { page &= (2 * SmallChip / PageSize) - 1; }
        int offset = (page * PageSize) + (address % PageSize);
        return offset < Ram.Length ? offset : -1;
    }

    /// <inheritdoc/>
    public override byte? PeekMemory(ushort address) =>
        IsRegister(address) ? _pages[Register(address)] : base.PeekMemory(address);

    /// <inheritdoc/>
    public override MemoryKind KindAt(ushort address) => IsRegister(address) ? MemoryKind.Io : base.KindAt(address);

    /// <inheritdoc/>
    public override void WriteMemory(ushort address, byte value)
    {
        if (IsRegister(address))
        {
            _pages[Register(address)] = value;
        }
        else
        {
            base.WriteMemory(address, value);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RAM and the mapper's registers are kept; the mapper is off.
    ///  </para>
    /// </remarks>
    public override void PowerOn()
    {
        base.PowerOn();
        IsMapping = false;
    }

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value)
    {
        switch (bit & 7)
        {
            case 0:
                IsDsrSelected = value;
                break;
            case 1:
                IsMapping = value;
                break;
        }
    }

    private static int Size(int kilobytes) => kilobytes switch
    {
        128 or 256 or 512 or 1024 => kilobytes * 1024,
        _ => throw new ArgumentOutOfRangeException(
            nameof(kilobytes),
            $"A Super AMS card has 128, 256, 512 or 1024 KB, not {kilobytes}.")
    };

    // The registers fill the DSR space, one to a word.
    private bool IsRegister(ushort address) => IsDsrSelected && address is >= DsrStart and < DsrStart + DsrSpace;

    private static int Register(ushort address) => (address >> 1) & 0xF;
}
