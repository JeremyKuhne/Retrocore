// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The bits recorded in one sector of a Trident pack, counted in bit cells from the sector's pulse.
/// </summary>
/// <remarks>
///  <para>
///   The standard format's track is 10,080 words in 9 sectors (Bates's <i>Trident disk for the Alto</i>, section 3), so a
///   sector is 1,120 words, 17,920 cells. A block is a preamble of zeros ended by one 1 bit, its words in order,
///   high-order bit first, and two words of <see cref="TridentErrorCode"/>.
///  </para>
///  <para>
///   <see cref="Format"/> puts the header, label and data blocks where a write of the whole sector leaves them with this
///   controller's delays (<see cref="TridentController"/>).
///  </para>
/// </remarks>
internal sealed class TridentTrack
{
    /// <summary>
    ///  The bit cells in a sector.
    /// </summary>
    public const int Cells = Words * 16;

    private const int Words = 1120;

    // The word whose last bit is each block's 1 bit, in a sector that is written whole.
    private const int HeaderSync = TridentController.FirstWriteDelay + 4;
    private const int BlockGap = TridentController.LaterWriteDelay + 7;

    // The words from a block's error code to where the controller starts to look for the next block's 1 bit.
    private const int HuntGap = TridentController.LaterReadDelay + 4;

    private readonly ushort[] _words = new ushort[Words];

    /// <summary>
    ///  Whether a word has been written since the track was made or last decoded.
    /// </summary>
    public bool Written { get; set; }

    /// <summary>
    ///  The bits of a sector holding these header, label and data words.
    /// </summary>
    /// <param name="sector">The words, <see cref="TridentPack.SectorWords"/> of them.</param>
    /// <returns>The sector's bits.</returns>
    public static TridentTrack Format(ReadOnlySpan<ushort> sector)
    {
        TridentTrack track = new();
        int word = HeaderSync;
        foreach (int length in TridentPack.Blocks)
        {
            track.Place(word, sector[..length]);
            sector = sector[length..];
            word += length + BlockGap;
        }

        return track;
    }

    /// <summary>
    ///  Reads 16 cells.
    /// </summary>
    /// <param name="cell">The first cell, from the sector's pulse; cells past the sector's end read 0.</param>
    /// <returns>The bits, the first in the high-order bit.</returns>
    public ushort Read(int cell)
    {
        int index = cell >> 4;
        int shift = cell & 15;
        int high = index < Words ? _words[index] : 0;
        int low = index + 1 < Words ? _words[index + 1] : 0;
        return (ushort)(((high << 16) | low) >> (16 - shift));
    }

    /// <summary>
    ///  Writes 16 cells; those past the sector's end are lost.
    /// </summary>
    /// <param name="cell">The first cell, from the sector's pulse.</param>
    /// <param name="value">The bits, the first in the high-order bit.</param>
    /// <returns>Whether any bit changed.</returns>
    public bool Write(int cell, ushort value)
    {
        int index = cell >> 4;
        int shift = cell & 15;
        Written = true;
        bool changed = Replace(index, 0xFFFF >> shift, value >> shift);
        return Replace(index + 1, 0xFFFF << (16 - shift), value << (16 - shift)) || changed;
    }

    /// <summary>
    ///  Finds the next 1 bit.
    /// </summary>
    /// <param name="cell">The cell to start from.</param>
    /// <returns>Its cell, or -1 if there are only zeros to the sector's end.</returns>
    public int FindOne(int cell)
    {
        for (int index = cell >> 4, mask = 0xFFFF >> (cell & 15); index < Words; index++, mask = 0xFFFF)
        {
            int bits = _words[index] & mask;
            if (bits != 0)
            {
                return (index << 4) + (15 - BitOperations.Log2((uint)bits));
            }
        }

        return -1;
    }

    /// <summary>
    ///  Reads the standard format's three blocks back into header, label and data words, looking for each block's 1 bit
    ///  from where the controller does.
    /// </summary>
    /// <param name="sector">Receives the <see cref="TridentPack.SectorWords"/> words; unchanged on failure.</param>
    /// <returns><see langword="false"/> if a block isn't there or its error code doesn't match.</returns>
    public bool TryDecode(Span<ushort> sector)
    {
        ushort[] decoded = new ushort[TridentPack.SectorWords];
        Span<ushort> rest = decoded;
        int cell = (TridentController.FirstReadDelay + 3) * 16;
        foreach (int length in TridentPack.Blocks)
        {
            int sync = FindOne(cell);
            if (sync < 0 || sync + 1 + ((length + 2) * 16) > Cells)
            {
                return false;
            }

            cell = sync + 1;
            TridentErrorCode code = default;
            code.Check(1);
            for (int i = 0; i < length + 2; i++, cell += 16)
            {
                ushort word = Read(cell);
                code.Check(word);
                if (i < length)
                {
                    rest[i] = word;
                }
            }

            if (code.Read != 0)
            {
                return false;
            }

            rest = rest[length..];
            cell += HuntGap * 16;
        }

        decoded.CopyTo(sector);
        return true;
    }

    private void Place(int word, ReadOnlySpan<ushort> block)
    {
        TridentErrorCode code = default;
        code.Write(1);
        _words[word++] = 1;
        foreach (ushort value in block)
        {
            code.Write(value);
            _words[word++] = value;
        }

        _words[word] = (ushort)(code.Written >> 16);
        _words[word + 1] = (ushort)code.Written;
    }

    private bool Replace(int index, int mask, int bits)
    {
        if (index >= Words)
        {
            return false;
        }

        ushort old = _words[index];
        _words[index] = (ushort)((old & ~mask) | (bits & mask));
        return _words[index] != old;
    }
}
