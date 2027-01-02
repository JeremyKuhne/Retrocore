// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  One of the 68030's two caches: 16 lines of four longwords, direct-mapped and looked up by logical address
///  (MC68030UM 6.1).
/// </summary>
/// <remarks>
///  <para>
///   A line has one tag and a valid bit for each longword. Here each longword keeps the line's tag with its own valid
///   bit, so that one comparison finds it, and <see cref="Fill"/> drops a line's longwords as its tag changes.
///  </para>
/// </remarks>
internal struct M68030CacheLines
{
    /// <summary>
    ///  The longwords in a cache.
    /// </summary>
    public const int EntryCount = 64;

    private M68030CacheEntries _tags;
    private M68030CacheEntries _data;

    /// <summary>
    ///  Gets the tag that a longword's entry has while it holds the longword: address bits 31-8, the function code
    ///  bits that the cache looks at, and a bit that is never clear.
    /// </summary>
    /// <param name="address">The logical address.</param>
    /// <param name="space">The function code, or for the instruction cache its FC2 alone.</param>
    /// <returns>The tag.</returns>
    public static uint Tag(uint address, int space) => (address & 0xFFFF_FF00) | ((uint)space << 1) | 1;

    /// <summary>
    ///  Looks a longword up.
    /// </summary>
    /// <param name="address">The logical address of any of its bytes.</param>
    /// <param name="tag">Its tag.</param>
    /// <param name="value">Receives the longword.</param>
    /// <returns>Whether the cache has it.</returns>
    public readonly bool TryRead(uint address, uint tag, out uint value)
    {
        int index = (int)(address >> 2) & (EntryCount - 1);
        value = _data[index];
        return _tags[index] == tag;
    }

    /// <summary>
    ///  Puts a longword in, which drops the other longwords of its line if they are another tag's.
    /// </summary>
    /// <param name="address">The logical address of any of its bytes.</param>
    /// <param name="tag">Its tag.</param>
    /// <param name="value">The longword.</param>
    public void Fill(uint address, uint tag, uint value)
    {
        int index = (int)(address >> 2) & (EntryCount - 1);
        if (_tags[index] != tag)
        {
            int line = index & ~3;
            for (int i = line; i < line + 4; i++)
            {
                if (_tags[i] != tag) { _tags[i] = 0; }
            }

            _tags[index] = tag;
        }

        _data[index] = value;
    }

    /// <summary>
    ///  Changes some bytes of a longword that is in the cache.
    /// </summary>
    /// <param name="address">The logical address of any of its bytes.</param>
    /// <param name="value">The bytes, where they are in the longword.</param>
    /// <param name="mask">Ones where the bytes are.</param>
    public void Update(uint address, uint value, uint mask)
    {
        ref uint entry = ref _data[(int)(address >> 2) & (EntryCount - 1)];
        entry = (entry & ~mask) | (value & mask);
    }

    /// <summary>
    ///  Gets whether no longword of an address's line is in the cache under a tag, so that a burst may fill the line.
    /// </summary>
    /// <param name="address">The logical address.</param>
    /// <param name="tag">Its tag.</param>
    /// <returns>Whether none is.</returns>
    public readonly bool IsLineMissing(uint address, uint tag)
    {
        int line = (int)(address >> 2) & (EntryCount - 1) & ~3;
        return _tags[line] != tag && _tags[line + 1] != tag && _tags[line + 2] != tag && _tags[line + 3] != tag;
    }

    /// <summary>
    ///  Makes one longword invalid.
    /// </summary>
    /// <param name="address">An address with the longword's index, bits 7-2.</param>
    public void Clear(uint address) => _tags[(int)(address >> 2) & (EntryCount - 1)] = 0;

    /// <summary>
    ///  Makes every longword invalid.
    /// </summary>
    public void Clear() => _tags = default;
}
