// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The bits recorded in one sector of a Diablo pack, counted in bit cells from the sector's mark.
/// </summary>
/// <remarks>
///  <para>
///   The disk controller's crystal (drawing 216389H, "Data Handling" sheet 14) runs at 3,330 kHz for the Model 31
///   and is halved for the bit clock, 1,665 kHz, so a sector (40 ms a turn, 12 sectors) holds 5,550 bit cells. A
///   record is a preamble of zeros ended by one 1 bit, then its words, high-order bit first, last word first, then
///   its checksum (<see cref="DiabloPack"/>).
///  </para>
///  <para>
///   <see cref="Format"/> places each record's 1 bit where the standard microcode's write of a whole sector puts
///   it with this controller's timing (<see cref="HeaderSync"/>, <see cref="LabelSync"/>, <see cref="DataSync"/>,
///   pinned by <c>AltoDiskTests</c>), so a pack's sectors read the same before and after they are written.
///  </para>
/// </remarks>
public sealed class DiabloTrack
{
    /// <summary>
    ///  The bit cells in a sector.
    /// </summary>
    public const int Bits = 5550;

    /// <summary>
    ///  The cell of the header's 1 bit, as a sector write leaves it.
    /// </summary>
    public const int HeaderSync = 670;

    /// <summary>
    ///  The cell of the label's 1 bit, as a sector write leaves it.
    /// </summary>
    public const int LabelSync = 878;

    /// <summary>
    ///  The cell of the data's 1 bit, as a sector write leaves it.
    /// </summary>
    public const int DataSync = 1182;

    /// <summary>
    ///  Where <see cref="TryDecode"/> starts looking for the header's 1 bit: 11 words ahead of it. ROM0 reads a header
    ///  after a delay of 17 words (177757B) and writes one after 28 (177744B) from the same start, so a read hunts
    ///  from about 11 words ahead of the 1 bit, past what a write sends before its zeros.
    /// </summary>
    public const int HeaderHunt = HeaderSync - (11 * 16);

    private readonly byte[] _bits = new byte[Bits];

    /// <summary>
    ///  Whether a bit has been written since the track was made or last decoded.
    /// </summary>
    public bool Written { get; set; }

    /// <summary>
    ///  The bit in a cell, 0 or 1.
    /// </summary>
    /// <param name="cell">The cell, from the sector's mark.</param>
    public int this[int cell]
    {
        get => _bits[cell];
        set
        {
            _bits[cell] = (byte)(value & 1);
            Written = true;
        }
    }

    /// <summary>
    ///  The bits of a sector holding these header, label and data words.
    /// </summary>
    /// <param name="words">The header, label and data words, 266 in all.</param>
    /// <returns>The sector's bits.</returns>
    public static DiabloTrack Format(ReadOnlySpan<ushort> words)
    {
        DiabloTrack track = new();
        track.Place(HeaderSync, words[..DiabloPack.HeaderWords]);
        track.Place(LabelSync, words.Slice(DiabloPack.HeaderWords, DiabloPack.LabelWords));
        track.Place(DataSync, words.Slice(DiabloPack.HeaderWords + DiabloPack.LabelWords, DiabloPack.DataWords));
        track.Written = false;
        return track;
    }

    /// <summary>
    ///  The checksum of a record's words: their XOR with 521B, ROM0's seed (<c>KwdChecksumSeed</c>).
    /// </summary>
    /// <param name="words">The record's words.</param>
    /// <returns>The checksum.</returns>
    public static ushort Checksum(ReadOnlySpan<ushort> words)
    {
        ushort checksum = DiabloPack.ChecksumSeed;
        foreach (ushort word in words)
        {
            checksum ^= word;
        }

        return checksum;
    }

    /// <summary>
    ///  Reads the three records back into header, label and data words.
    /// </summary>
    /// <param name="words">Receives the 266 words; unchanged on failure.</param>
    /// <returns><see langword="false"/> if a record's 1 bit is missing or its checksum doesn't match.</returns>
    public bool TryDecode(Span<ushort> words)
    {
        Span<ushort> decoded = stackalloc ushort[words.Length];
        int cell = HeaderHunt;
        if (!TryRead(ref cell, decoded[..DiabloPack.HeaderWords])
            || !TryRead(ref cell, decoded.Slice(DiabloPack.HeaderWords, DiabloPack.LabelWords))
            || !TryRead(ref cell, decoded.Slice(DiabloPack.HeaderWords + DiabloPack.LabelWords, DiabloPack.DataWords)))
        {
            return false;
        }

        decoded.CopyTo(words);
        return true;
    }

    private void Place(int sync, ReadOnlySpan<ushort> record)
    {
        _bits[sync] = 1;
        int cell = sync + 1;
        for (int i = record.Length - 1; i >= 0; i--)
        {
            cell = PlaceWord(cell, record[i]);
        }

        PlaceWord(cell, Checksum(record));
    }

    private int PlaceWord(int cell, ushort word)
    {
        for (int bit = 15; bit >= 0; bit--)
        {
            _bits[cell++] = (byte)((word >> bit) & 1);
        }

        return cell;
    }

    private bool TryRead(ref int cell, Span<ushort> record)
    {
        while (cell < Bits && _bits[cell] == 0)
        {
            cell++;
        }

        cell++;
        if (cell + ((record.Length + 1) * 16) > Bits)
        {
            return false;
        }

        for (int i = record.Length - 1; i >= 0; i--)
        {
            record[i] = ReadWord(ref cell);
        }

        return ReadWord(ref cell) == Checksum(record);
    }

    private ushort ReadWord(ref int cell)
    {
        int word = 0;
        for (int bit = 0; bit < 16; bit++)
        {
            word = (word << 1) | _bits[cell++];
        }

        return (ushort)word;
    }
}
