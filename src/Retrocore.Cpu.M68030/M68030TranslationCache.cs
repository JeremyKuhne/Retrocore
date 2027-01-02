// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The 68030's address translation cache: the translations of up to 22 pages.
/// </summary>
/// <remarks>
///  <para>
///   It is fully associative, and its entries are as in 9.4 of the MC68030 User's Manual. The manual gives each entry
///   a history bit for what it calls a pseudo least recently used replacement, and no more. Here a use sets the bit,
///   the use that would leave none clear clears the others, and the first entry with a clear bit goes.
///  </para>
/// </remarks>
internal struct M68030TranslationCache
{
    /// <summary>
    ///  The number of entries.
    /// </summary>
    public const int EntryCount = 22;

    /// <summary>
    ///  The number of remembered places, a power of two.
    /// </summary>
    public const int HintCount = 64;

    /// <summary>
    ///  An entry's bit for a table search that failed.
    /// </summary>
    public const uint BusError = 1;

    /// <summary>
    ///  An entry's bit for a page that the caches don't keep.
    /// </summary>
    public const uint CacheInhibit = 2;

    /// <summary>
    ///  An entry's bit for a page that can't be written.
    /// </summary>
    public const uint WriteProtect = 4;

    /// <summary>
    ///  An entry's bit for a page that has been written.
    /// </summary>
    public const uint Modified = 8;

    private const uint Valid = 8;
    private const uint EveryEntry = (1u << EntryCount) - 1;

    // Each entry's logical address bits 31-8, its function code and its valid bit; the same without the address bits
    // within a page, which is what a search compares; and its physical address bits 31-8 with the bits above.
    private M68030TranslationEntries _logical;
    private M68030TranslationEntries _tags;
    private M68030TranslationEntries _physical;
    private M68030TranslationHints _hints;
    private uint _history;
    private uint _pageMask;
    private int _pageShift;

    /// <summary>
    ///  Gets the address bits that name a page.
    /// </summary>
    public readonly uint PageMask => _pageMask;

    /// <summary>
    ///  Sets the size of a page, which changes what the entries match.
    /// </summary>
    /// <param name="shift">The address bits within a page, 8 to 15.</param>
    public void SetPageSize(int shift)
    {
        _pageShift = shift;
        _pageMask = uint.MaxValue << shift;
        for (int i = 0; i < EntryCount; i++) { _tags[i] = _logical[i] & (_pageMask | 0xFF); }
    }

    /// <summary>
    ///  Finds a page's entry, and marks it as used.
    /// </summary>
    /// <param name="address">A logical address in the page.</param>
    /// <param name="space">The function code.</param>
    /// <param name="physical">Receives the page's physical address, with the entry's bits at the bottom.</param>
    /// <returns>Whether there is an entry.</returns>
    public bool TryFind(uint address, int space, out uint physical)
    {
        uint tag = (address & _pageMask) | (uint)space | Valid;
        ref byte hint = ref _hints[(int)((address >> _pageShift) ^ ((uint)space << 3)) & (HintCount - 1)];
        int index = hint;
        if (_tags[index] != tag)
        {
            index = Find(tag);
            if (index < 0)
            {
                physical = 0;
                return false;
            }

            hint = (byte)index;
        }

        Use(index);
        physical = _physical[index];
        return true;
    }

    /// <summary>
    ///  Looks at a page's entry, and marks nothing.
    /// </summary>
    /// <param name="address">A logical address in the page.</param>
    /// <param name="space">The function code.</param>
    /// <param name="physical">Receives the page's physical address, with the entry's bits at the bottom.</param>
    /// <returns>Whether there is an entry.</returns>
    public readonly bool TryPeek(uint address, int space, out uint physical)
    {
        int index = Find((address & _pageMask) | (uint)space | Valid);
        physical = index < 0 ? 0 : _physical[index];
        return index >= 0;
    }

    /// <summary>
    ///  Puts a page in, in place of the entry that it has already, a free one, or one not used lately.
    /// </summary>
    /// <param name="address">A logical address in the page.</param>
    /// <param name="space">The function code.</param>
    /// <param name="physical">The page's physical address, with the entry's bits at the bottom.</param>
    public void Add(uint address, int space, uint physical)
    {
        uint logical = (address & 0xFFFF_FF00) | (uint)space | Valid;
        uint tag = logical & (_pageMask | 0xFF);
        Flush(address, space, spaceMask: 7);
        int index = 0;
        while (index < EntryCount && _tags[index] != 0) { index++; }

        if (index == EntryCount) { index = BitOperations.TrailingZeroCount(~_history); }

        _logical[index] = logical;
        _tags[index] = tag;
        _physical[index] = physical;
        Use(index);
    }

    /// <summary>
    ///  Removes every entry.
    /// </summary>
    public void Flush()
    {
        _logical = default;
        _tags = default;
        _history = 0;
    }

    /// <summary>
    ///  Removes the entries of some function codes.
    /// </summary>
    /// <param name="space">The function code.</param>
    /// <param name="spaceMask">The bits of it that count.</param>
    public void Flush(int space, int spaceMask) => Flush(tag: (uint)space, mask: (uint)spaceMask);

    /// <summary>
    ///  Removes a page's entries for some function codes.
    /// </summary>
    /// <param name="address">A logical address in the page.</param>
    /// <param name="space">The function code.</param>
    /// <param name="spaceMask">The bits of it that count.</param>
    public void Flush(uint address, int space, int spaceMask) =>
        Flush(tag: (address & _pageMask) | (uint)space, mask: _pageMask | (uint)spaceMask);

    private void Flush(uint tag, uint mask)
    {
        for (int i = 0; i < EntryCount; i++)
        {
            if (((_tags[i] ^ tag) & mask) == 0)
            {
                _logical[i] = 0;
                _tags[i] = 0;
                _history &= ~(1u << i);
            }
        }
    }

    private readonly int Find(uint tag)
    {
        for (int i = 0; i < EntryCount; i++)
        {
            if (_tags[i] == tag) { return i; }
        }

        return -1;
    }

    private void Use(int index)
    {
        _history |= 1u << index;
        if (_history == EveryEntry) { _history = 1u << index; }
    }
}
