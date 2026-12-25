// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Finds the sectors in a track's flux as a Western Digital FD1771 or FD179x reads them: FM (single density) or MFM
///  (double density) address marks, ID fields and data fields with their CRCs.
/// </summary>
/// <remarks>
///  <para>
///   The data sheets define what is on the disk. A bit cell holds a clock and a data position; FM writes a clock pulse
///   in every cell and MFM only between two zeros (FD179x data sheet, "Write Track", and the FD1771's "Format"). FM
///   marks are data bytes with clock <c>$C7</c>: <c>$FE</c> the ID address mark, <c>$F8</c>-<c>$FB</c> data address
///   marks; <c>$FC</c> with clock <c>$D7</c> is the index mark. MFM marks follow three <c>$A1</c> bytes written with a
///   missing clock, <c>$4489</c> as cells (FD179x, "Write Track": <c>$F5</c> writes <c>$A1</c>). An ID field is the
///   mark, track, side, sector and length code, then a CRC; a data field is the mark, the data and a CRC. The CRC is
///   CCITT's, <c>x^16 + x^12 + x^5 + 1</c>, preset to all ones and taken from the mark on, the <c>$A1</c>s included in
///   MFM. The length code gives <c>128 &lt;&lt; (code &amp; 3)</c> bytes, as the FD179x reads it with IBM lengths
///   ("Sector Length Table"). The data mark must come within 30 bytes of the ID field in FM and 43 in MFM (FD179x,
///   "Read Sector"), or the controller goes on to the next ID.
///  </para>
///  <para>
///   The data separator is this decoder's own: each interval between transitions is rounded to a whole number of cells,
///   and the cell length follows the intervals slowly, within 15% of nominal, as a drive's speed wanders. A transition
///   that comes early or late makes the interval before it wrong one way and the one after it the other, so part of what
///   one was off by is carried to the next.
///  </para>
///  <para>
///   An FM mark is one byte, which noise and MFM data hold by chance. An ID field with a bad CRC counts in FM only after a
///   byte of zeros, of which a controller writes six there.
///  </para>
/// </remarks>
public static class FluxDecoder
{
    private const ushort MfmSync = 0x4489;
    private const byte IdMark = 0xFE;
    private const double CellTolerance = 0.15;
    private const double CellGain = 0.02;
    private const double PhaseKept = 0.4;
    private const ushort MarkCells = 0xFFC0;
    private const ushort FmZeros = 0xAAAA;
    private const int LongestGapCells = 64;

    /// <summary>
    ///  Finds the sectors in flux.
    /// </summary>
    /// <param name="intervals">The ticks between transitions, the first from the capture's start.</param>
    /// <param name="tickNanoseconds">The length of a tick in nanoseconds.</param>
    /// <param name="cellNanoseconds">
    ///  The nominal length of a cell, half a data bit: on a 5¼-inch disk 4000 for FM, 125 kilobits per second of data,
    ///  and 2000 for MFM, 250; half those on an 8-inch or high-density disk.
    /// </param>
    /// <param name="doubleDensity">Whether to look for MFM, rather than FM.</param>
    /// <returns>
    ///  The sectors in the order they pass the head: every whole ID field, but an FM one with a bad CRC and no zeros before it.
    /// </returns>
    public static IReadOnlyList<FluxSector> Decode(ReadOnlySpan<int> intervals, double tickNanoseconds, double cellNanoseconds, bool doubleDensity)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(tickNanoseconds);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(cellNanoseconds);
        (byte[] separated, double[] times, int length) = Separate(intervals, tickNanoseconds, cellNanoseconds);
        ReadOnlySpan<byte> cells = separated.AsSpan(0, length);
        List<(int End, byte Mark)> marks = doubleDensity ? MfmMarks(cells) : FmMarks(cells);
        List<FluxSector> sectors = [];
        int window = (doubleDensity ? 43 : 30) * 16;
        for (int at = 0; at < marks.Count; at++)
        {
            (int end, byte mark) = marks[at];
            if (mark != IdMark || end + (6 * 16) >= cells.Length) { continue; }

            // The ID field: track, side, sector, length code and CRC.
            byte[] id = new byte[7];
            id[0] = IdMark;
            for (int index = 0; index < 6; index++) { id[index + 1] = Byte(cells, end + 1 + (index * 16)); }
            bool idCrcError = Crc(doubleDensity, id) != 0;
            int idEnd = end + (6 * 16);
            if (idCrcError && !doubleDensity && (end < 31 || Cells(cells, end - 31) != FmZeros)) { continue; }

            // The first data mark after the ID field, within the window and before another ID mark.
            byte dataMark = 0;
            byte[]? data = null;
            bool dataCrcError = false;
            int size = 128 << (id[4] & 3);
            int next = at + 1;
            if (next < marks.Count
                && marks[next].Mark != IdMark
                && marks[next].End - idEnd <= window
                && marks[next].End + 1 + ((size + 2) * 16) <= cells.Length)
            {
                int start = marks[next].End + 1;
                byte[] field = new byte[size + 3];
                field[0] = marks[next].Mark;
                for (int index = 0; index < size + 2; index++) { field[index + 1] = Byte(cells, start + (index * 16)); }
                dataMark = marks[next].Mark;
                data = field[1..(size + 1)];
                dataCrcError = Crc(doubleDensity, field) != 0;
            }

            sectors.Add(new(id[1], id[2], id[3], id[4], doubleDensity, idCrcError, dataMark, data, dataCrcError, times[end]));
        }

        ArrayPool<byte>.Shared.Return(separated);
        ArrayPool<double>.Shared.Return(times);
        return sectors;
    }

    /// <summary>
    ///  Computes a field's CRC: CCITT's, preset to all ones, over three <c>$A1</c>s in MFM and then the field. Over a
    ///  field that ends in its own CRC, high byte first, a good one gives 0.
    /// </summary>
    /// <param name="doubleDensity">Whether the field is MFM, so the <c>$A1</c>s count.</param>
    /// <param name="field">The field from its mark on.</param>
    /// <returns>The CRC.</returns>
    public static ushort Crc(bool doubleDensity, ReadOnlySpan<byte> field)
    {
        ushort crc = 0xFFFF;
        if (doubleDensity) { crc = Crc(crc, [0xA1, 0xA1, 0xA1]); }
        return Crc(crc, field);
    }

    /// <summary>
    ///  Gets the 16 cells, clock then data from the high bit down, that FM records a byte with a clock pattern as.
    /// </summary>
    /// <param name="clock">The clock pattern: <c>$FF</c> for data, <c>$C7</c> for an address mark.</param>
    /// <param name="data">The byte.</param>
    /// <returns>The cells, the first in bit 15.</returns>
    public static ushort FmCells(byte clock, byte data)
    {
        int cells = 0;
        for (int bit = 7; bit >= 0; bit--)
        {
            cells |= ((clock >> bit) & 1) << ((bit * 2) + 1);
            cells |= ((data >> bit) & 1) << (bit * 2);
        }

        return (ushort)cells;
    }

    private static ushort Crc(ushort crc, ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            crc ^= (ushort)(value << 8);
            for (int bit = 0; bit < 8; bit++)
            {
                crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ 0x1021) : (ushort)(crc << 1);
            }

        }

        return crc;
    }

    /// <summary>
    ///  Separates cells: each interval becomes that many, the last holding the transition, and the cell length follows what the
    ///  intervals measure. The part of each interval's error that is kept goes to the next one.
    /// </summary>
    /// <param name="intervals">The ticks between transitions, the first from the capture's start.</param>
    /// <param name="tickNanoseconds">The length of a tick in nanoseconds.</param>
    /// <param name="cellNanoseconds">The nominal length of a cell.</param>
    /// <param name="longestGap">The most cells to give for one interval, which is enough to end a sector.</param>
    /// <param name="mostCells">How many cells to stop after.</param>
    /// <returns>
    ///  The cells, 1 for one with a transition, when each ends in nanoseconds, and how many there are. The arrays are the pool's,
    ///  to be returned to it, and longer than that.
    /// </returns>
    internal static (byte[] Cells, double[] Times, int Length) Separate(
        ReadOnlySpan<int> intervals,
        double tickNanoseconds,
        double cellNanoseconds,
        int longestGap = LongestGapCells,
        int mostCells = int.MaxValue)
    {
        byte[] cells = ArrayPool<byte>.Shared.Rent(intervals.Length * 3);
        double[] times = ArrayPool<double>.Shared.Rent(intervals.Length * 3);
        int length = 0;
        double cell = cellNanoseconds;
        double time = 0;
        double late = 0;
        foreach (int ticks in intervals)
        {
            if (length >= mostCells) { break; }
            double interval = (ticks * tickNanoseconds) + late;
            time += ticks * tickNanoseconds;
            int count = Math.Max(1, (int)Math.Round(interval / cell));
            late = (interval - (count * cell)) * PhaseKept;
            cell += CellGain * ((interval / count) - cell);
            cell = Math.Clamp(cell, cellNanoseconds * (1 - CellTolerance), cellNanoseconds * (1 + CellTolerance));
            int written = Math.Min(count, longestGap);
            Grow(ref cells, length, written);
            Grow(ref times, length, written);
            for (int index = written - 1; index > 0; index--)
            {
                cells[length] = 0;
                times[length++] = time - (index * cell);
            }

            cells[length] = 1;
            times[length++] = time;
        }

        return (cells, times, length);
    }

    // Gives an array from the pool room for more.
    private static void Grow<T>(ref T[] array, int length, int more)
    {
        if (length + more <= array.Length) { return; }
        T[] longer = ArrayPool<T>.Shared.Rent(Math.Max(array.Length * 2, length + more));
        array.AsSpan(0, length).CopyTo(longer);
        ArrayPool<T>.Shared.Return(array);
        array = longer;
    }

    // FM marks: an ID or data mark's 16 cells, wherever they end.
    private static List<(int End, byte Mark)> FmMarks(ReadOnlySpan<byte> cells)
    {
        Span<ushort> patterns = [FmCells(0xC7, IdMark), FmCells(0xC7, 0xF8), FmCells(0xC7, 0xF9), FmCells(0xC7, 0xFA), FmCells(0xC7, 0xFB)];
        ReadOnlySpan<byte> marks = [IdMark, 0xF8, 0xF9, 0xFA, 0xFB];
        List<(int, byte)> found = [];
        ushort register = 0;
        for (int index = 0; index < cells.Length; index++)
        {
            register = (ushort)((register << 1) | cells[index]);

            // All of the marks start as $F8 does, to its last three bits.
            if (index < 15 || (register & MarkCells) != (patterns[1] & MarkCells)) { continue; }
            int which = patterns.IndexOf(register);
            if (which >= 0) { found.Add((index, marks[which])); }
        }

        return found;
    }

    // MFM marks: three $A1s with their missing clock, then the mark, whose last cell the mark's position is.
    private static List<(int End, byte Mark)> MfmMarks(ReadOnlySpan<byte> cells)
    {
        List<(int, byte)> found = [];
        ushort register = 0;
        int run = 0;
        int lastSync = int.MinValue;
        for (int index = 0; index < cells.Length; index++)
        {
            register = (ushort)((register << 1) | cells[index]);
            if (register != MfmSync || index < 15) { continue; }
            run = index - lastSync == 16 ? run + 1 : 1;
            lastSync = index;
            if (run < 3 || index + 16 >= cells.Length) { continue; }
            byte mark = Byte(cells, index + 1);
            if (mark is IdMark or (>= 0xF8 and <= 0xFB) && Cells(cells, index + 1) != MfmSync)
            {
                found.Add((index + 16, mark));
            }
        }

        return found;
    }

    // A byte's data bits: the second cell of each pair.
    private static byte Byte(ReadOnlySpan<byte> cells, int start)
    {
        int value = 0;
        for (int bit = 0; bit < 8; bit++) { value = (value << 1) | cells[start + (bit * 2) + 1]; }
        return (byte)value;
    }

    private static ushort Cells(ReadOnlySpan<byte> cells, int start)
    {
        int value = 0;
        for (int index = 0; index < 16; index++) { value = (value << 1) | cells[start + index]; }
        return (ushort)value;
    }
}