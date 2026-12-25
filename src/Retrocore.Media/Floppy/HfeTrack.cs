// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  One side's track of an HFE image: its cells, and which bit of the file each one is.
/// </summary>
/// <param name="cylinder">The cylinder.</param>
/// <param name="side">The side, 0 or 1.</param>
/// <param name="cells">The cells, 1 for one that starts with a flux transition.</param>
/// <param name="bits">
///  Where in the file each cell is, in bits from its start, or -1 for one that is random; null for a track that is only read.
/// </param>
/// <param name="index">The cell at the index pulse.</param>
/// <param name="isRandom">Whether some of the cells read differently each time.</param>
internal sealed class HfeTrack(int cylinder, int side, byte[] cells, int[]? bits, int index, bool isRandom)
{
    private const byte IdMark = 0xFE;

    // Three $A1 without a clock, then $FE.
    private const ulong MfmIdMark = 0x4489_4489_4489_5554;
    private const ulong MfmSync = 0x4489_4489_4489_0000;

    // The bytes after an ID field that a data mark has to come in, and an ID field's bytes after its mark.
    private const int MfmWindow = 43;
    private const int FmWindow = 30;
    private const int IdLength = 6;

    /// <summary>
    ///  Gets the cylinder.
    /// </summary>
    internal int Cylinder => cylinder;

    /// <summary>
    ///  Gets the side, 0 or 1.
    /// </summary>
    internal int Side => side;

    /// <summary>
    ///  Gets the number of cells in a revolution.
    /// </summary>
    internal int Length => cells.Length;

    /// <summary>
    ///  Gets whether some of the cells read differently each time.
    /// </summary>
    internal bool HasRandomCells => isRandom;

    /// <summary>
    ///  Gets the track as the flux of one revolution.
    /// </summary>
    /// <param name="cellNanoseconds">The length of a cell.</param>
    /// <returns>The flux.</returns>
    internal FluxCapture Capture(double cellNanoseconds) => new(cylinder, side, cellNanoseconds, Intervals)
    {
        IndexTicks = [index],
        IsLoop = true,
        RevolutionTicks = cells.Length
    };

    /// <summary>
    ///  Finds where in the cells the data field of each sector is, for those whose ID field is good and whose cells are
    ///  as even as a controller writes them.
    /// </summary>
    /// <returns>The fields.</returns>
    internal List<HfeField> Fields()
    {
        List<HfeField> fields = [];
        foreach ((bool doubleDensity, int step) in ((bool, int)[])[(true, 1), (true, 2), (false, 1), (false, 2), (false, 4)])
        {
            // Each phase of the cells has its own register.
            ulong[] registers = new ulong[step];
            int warm = 64 * step;
            for (int at = 0; at < cells.Length + warm; at++)
            {
                ulong register = (registers[at % step] << 1) | Cell(at);
                registers[at % step] = register;
                if (at < warm || !IsIdMark(register, doubleDensity)) { continue; }
                if (Field(at, step, doubleDensity) is { } field) { fields.Add(field); }
            }
        }

        return fields;
    }

    /// <summary>
    ///  Writes a data field: its mark, its data and its CRC.
    /// </summary>
    /// <param name="image">The file, which is changed.</param>
    /// <param name="field">Where it is.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether it is written, which it isn't over random cells.</returns>
    internal bool Write(Span<byte> image, HfeField field, FloppySector sector)
    {
        byte[] bytes = [sector.DataAddressMark, .. sector.Data];
        ushort crc = FluxDecoder.Crc(field.DoubleDensity, bytes);
        if (sector.CrcError) { crc = (ushort)~crc; }
        TrackCells written = new(field.Step, field.Step);
        if (field.DoubleDensity)
        {
            // The last sync byte ends in a 1, and the clock after the CRC depends on its last bit.
            written.Mfm(0xA1);
            written.Mfm([.. bytes, (byte)(crc >> 8), (byte)crc]);
            int next = At(field.MarkEnd, field.Step, ((sector.Data.Length + 2) * 16) + 1);
            written.Clock(Cell(next + field.Step) != 0);
        }
        else
        {
            written.Fm(0xFF);
            written.Fm(sector.DataAddressMark, TrackCells.FmMarkClock);
            written.Fm([.. sector.Data, (byte)(crc >> 8), (byte)crc]);
        }

        int start = field.MarkEnd - (16 * field.Step) + 1;
        int first = 16 * field.Step;
        int count = written.Cells.Count - first;
        if (isRandom && Enumerable.Range(start, count).Any(at => bits?[at % cells.Length] == -1)) { return false; }
        for (int at = 0; at < count; at++) { Put(image, start + at, written.Cells[first + at]); }
        return true;
    }

    /// <summary>
    ///  Writes all of the track.
    /// </summary>
    /// <param name="image">The file, which is changed.</param>
    /// <param name="from">The cells, as many as the track has, from the index on.</param>
    internal void Write(Span<byte> image, IReadOnlyList<byte> from)
    {
        for (int at = 0; at < from.Count; at++) { Put(image, index + at, from[at]); }
    }

    private static bool IsIdMark(ulong register, bool doubleDensity) => doubleDensity
        ? register == MfmIdMark
        : (uint)register == (0xAAAA_0000 | FluxDecoder.FmCells(TrackCells.FmMarkClock, IdMark));

    // The place in the loop that is some of the encoding's cells after another.
    private static int At(int cell, int step, int count) => cell + (step * count);

    private uint Cell(int at) => cells[at % cells.Length];

    private void Put(Span<byte> image, int at, byte cell)
    {
        if (bits?[at % cells.Length] is not (>= 0 and int bit)) { return; }
        byte mask = (byte)(1 << (bit & 7));
        image[bit >> 3] = (byte)(cell != 0 ? image[bit >> 3] | mask : image[bit >> 3] & ~mask);
    }

    // The data bits of the bytes after a cell.
    private byte[] Bytes(int after, int step, int count)
    {
        byte[] bytes = new byte[count];
        for (int bit = 0; bit < count * 8; bit++)
        {
            bytes[bit >> 3] = (byte)((bytes[bit >> 3] << 1) | (int)Cell(At(after, step, (bit * 2) + 2)));
        }

        return bytes;
    }

    // The data field of the ID field whose mark ends at a cell.
    private HfeField? Field(int idEnd, int step, bool doubleDensity)
    {
        byte[] id = Bytes(idEnd, step, IdLength);
        if (FluxDecoder.Crc(doubleDensity, [IdMark, .. id]) != 0) { return null; }
        int from = At(idEnd, step, IdLength * 16);
        int window = (doubleDensity ? MfmWindow : FmWindow) * 16;
        ulong register = 0;
        for (int count = 1; count <= window; count++)
        {
            int at = At(from, step, count);
            register = (register << 1) | Cell(at);
            byte mark = Mark((ushort)register);
            bool isMark = doubleDensity
                ? (register & ~0xFFFFUL) == MfmSync && mark is (>= 0xF8 and <= 0xFB) or IdMark
                : (mark is >= 0xF8 and <= 0xFB or IdMark) && (ushort)register == FluxDecoder.FmCells(TrackCells.FmMarkClock, mark);

            if (!isMark) { continue; }
            if (mark == IdMark) { return null; }
            int size = 128 << (id[3] & 3);
            byte[] data = Bytes(at, step, size + 2);
            bool isGood = FluxDecoder.Crc(doubleDensity, [mark, .. data]) == 0;
            return new(id[0], id[1], id[2], id[3], doubleDensity, step, at, mark, data[..size], isGood);
        }

        return null;
    }

    // The data bits of 16 cells.
    private static byte Mark(ushort cells)
    {
        int data = 0;
        for (int bit = 7; bit >= 0; bit--) { data = (data << 1) | ((cells >> (bit * 2)) & 1); }
        return (byte)data;
    }

    // The cells from each transition to the next, the first from the start.
    private int[] Intervals()
    {
        List<int> intervals = [with(capacity: cells.Length / 2)];
        int last = 0;
        for (int at = 0; at < cells.Length; at++)
        {
            if (cells[at] == 0) { continue; }
            intervals.Add(at + 1 - last);
            last = at + 1;
        }

        return [.. intervals];
    }
}
