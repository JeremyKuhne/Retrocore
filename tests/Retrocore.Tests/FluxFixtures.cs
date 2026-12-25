// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media.Floppy;

// A sector to record: its ID, mark and data, and whether to spoil its CRCs.
using Sector = (byte Track, byte Side, byte Number, byte Mark, byte[] Data, bool IdCrcError, bool DataCrcError);

namespace Retrocore.Tests;

/// <summary>
///  Flux to test the flux image formats with, built cell by cell as the FD1771 and FD179x data sheets define a track.
/// </summary>
internal static class FluxFixtures
{
    /// <summary>
    ///  The ticks of 125 ns, which are A2R 2's, in FM's 4-microsecond cell.
    /// </summary>
    internal const int FmCellTicks = 32;

    /// <summary>
    ///  The ticks of 125 ns in MFM's 2-microsecond cell.
    /// </summary>
    internal const int MfmCellTicks = 16;

    /// <summary>
    ///  Makes a sector of 256 bytes, which differ from those of its neighbors on the disk.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="side">The side.</param>
    /// <param name="number">The sector's number.</param>
    /// <param name="mark">The data mark.</param>
    /// <returns>The sector.</returns>
    internal static Sector Filled(byte track, byte side, byte number, byte mark = 0xFB) =>
        (track, side, number, mark, [.. Enumerable.Range(0, 256).Select(index => (byte)((index * 7) + number + (track * 31) + (side * 101)))], false, false);

    /// <summary>
    ///  Makes the cells of an FM track, as the FD1771 formats one: gaps of <c>$FF</c>, six <c>$00</c>s before each mark,
    ///  an ID field and a data field, each mark with clock <c>$C7</c>.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <returns>The cells, 1 for a transition.</returns>
    internal static List<byte> FmTrack(IEnumerable<Sector> sectors)
    {
        List<byte> cells = [];
        Fm(cells, 0xFF, 0xFF, 40);
        foreach (Sector sector in sectors)
        {
            Fm(cells, 0xFF, 0x00, 6);
            byte[] id = [0xFE, sector.Track, sector.Side, sector.Number, (byte)(sector.Data.Length >> 8)];
            Fm(cells, 0xC7, 0xFE, 1);
            FmBytes(cells, [.. id[1..], .. Crc(doubleDensity: false, id, sector.IdCrcError)]);
            Fm(cells, 0xFF, 0xFF, 11);
            Fm(cells, 0xFF, 0x00, 6);
            Fm(cells, 0xC7, sector.Mark, 1);
            FmBytes(cells, [.. sector.Data, .. Crc(doubleDensity: false, [sector.Mark, .. sector.Data], sector.DataCrcError)]);
            Fm(cells, 0xFF, 0xFF, 27);
        }

        Fm(cells, 0xFF, 0xFF, 60);
        return cells;
    }

    private static void FmBytes(List<byte> cells, IEnumerable<byte> bytes)
    {
        foreach (byte value in bytes) { Fm(cells, 0xFF, value, 1); }
    }

    private static void Fm(List<byte> cells, byte clock, byte data, int count)
    {
        for (int repeat = 0; repeat < count; repeat++) { Cells(cells, FluxDecoder.FmCells(clock, data)); }
    }

    /// <summary>
    ///  Makes the cells of an MFM track, as the FD179x formats one: gaps of <c>$4E</c>, twelve <c>$00</c>s and three
    ///  <c>$A1</c>s with a missing clock before each mark.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <returns>The cells, 1 for a transition.</returns>
    internal static List<byte> MfmTrack(IEnumerable<Sector> sectors)
    {
        List<byte> cells = [];
        Mfm(cells, Enumerable.Repeat((byte)0x4E, 60));
        foreach (Sector sector in sectors)
        {
            byte[] id = [0xFE, sector.Track, sector.Side, sector.Number, (byte)(sector.Data.Length >> 8)];
            MfmSync(cells);
            Mfm(cells, [.. id, .. Crc(doubleDensity: true, id, sector.IdCrcError)]);
            Mfm(cells, Enumerable.Repeat((byte)0x4E, 22));
            MfmSync(cells);
            Mfm(cells, [sector.Mark, .. sector.Data, .. Crc(doubleDensity: true, [sector.Mark, .. sector.Data], sector.DataCrcError)]);
            Mfm(cells, Enumerable.Repeat((byte)0x4E, 24));
        }

        Mfm(cells, Enumerable.Repeat((byte)0x4E, 100));
        return cells;
    }

    private static void MfmSync(List<byte> cells)
    {
        Mfm(cells, new byte[12]);
        for (int repeat = 0; repeat < 3; repeat++) { Cells(cells, 0x4489); }
    }

    // A clock between two zero data bits, none elsewhere.
    private static void Mfm(List<byte> cells, IEnumerable<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            for (int bit = 7; bit >= 0; bit--)
            {
                int data = (value >> bit) & 1;
                int previous = cells.Count == 0 ? 0 : cells[^1];
                cells.Add((byte)(data == 0 && previous == 0 ? 1 : 0));
                cells.Add((byte)data);
            }
        }
    }

    private static void Cells(List<byte> cells, ushort pattern)
    {
        for (int bit = 15; bit >= 0; bit--) { cells.Add((byte)((pattern >> bit) & 1)); }
    }

    private static byte[] Crc(bool doubleDensity, byte[] field, bool spoil)
    {
        ushort crc = FluxDecoder.Crc(doubleDensity, field);
        if (spoil) { crc ^= 0x0101; }
        return [(byte)(crc >> 8), (byte)crc];
    }

    /// <summary>
    ///  Gets the ticks between the transitions of a track's cells, for some revolutions.
    /// </summary>
    /// <param name="cells">The cells.</param>
    /// <param name="cellTicks">The ticks in a cell.</param>
    /// <param name="revolutions">The revolutions.</param>
    /// <returns>The ticks.</returns>
    internal static int[] Intervals(List<byte> cells, int cellTicks, int revolutions)
    {
        List<int> intervals = [];
        int ticks = 0;
        for (int revolution = 0; revolution < revolutions; revolution++)
        {
            foreach (byte cell in cells)
            {
                ticks += cellTicks;
                if (cell == 0) { continue; }
                intervals.Add(ticks);
                ticks = 0;
            }
        }

        return [.. intervals];
    }

    /// <summary>
    ///  Adds up intervals.
    /// </summary>
    /// <param name="intervals">The intervals.</param>
    /// <returns>Their ticks.</returns>
    internal static long Ticks(int[] intervals) => intervals.Sum(interval => (long)interval);

    /// <summary>
    ///  Adds a little-endian 32-bit number.
    /// </summary>
    /// <param name="bytes">The bytes to add it to.</param>
    /// <param name="value">The number.</param>
    internal static void Add32(List<byte> bytes, uint value)
    {
        Span<byte> buffer = stackalloc byte[4];
        BinaryPrimitives.WriteUInt32LittleEndian(buffer, value);
        bytes.AddRange(buffer.ToArray());
    }

    /// <summary>
    ///  Makes an A2R 2 image, whose tick is 125 ns: INFO, and a STRM chunk of xtiming captures.
    /// </summary>
    /// <param name="driveType">The drive's type.</param>
    /// <param name="captures">Where each capture is, its intervals, and how many revolutions they are.</param>
    /// <returns>The image.</returns>
    internal static byte[] Version2(byte driveType, params (int Location, int[] Intervals, int Revolutions)[] captures)
    {
        List<byte> image = [.. "A2R2"u8, 0xFF, 0x0A, 0x0D, 0x0A];
        Chunk(image, "INFO", [1, .. Creator(), driveType, 0, 1]);
        List<byte> stream = [];
        foreach ((int location, int[] intervals, int revolutions) in captures)
        {
            byte[] data = Flux(intervals);
            stream.Add((byte)location);
            stream.Add(3);
            Add32(stream, (uint)data.Length);
            Add32(stream, (uint)(Ticks(intervals) / revolutions));
            stream.AddRange(data);
        }

        stream.Add(0xFF);
        Chunk(image, "STRM", stream);
        return [.. image];
    }

    /// <summary>
    ///  Gets the name of the program that made an A2R image, as its INFO has it.
    /// </summary>
    /// <returns>Its 32 bytes.</returns>
    internal static byte[] Creator() => Encoding.UTF8.GetBytes("Retrocore tests".PadRight(32));

    /// <summary>
    ///  Packs intervals as A2R does: a byte of ticks for each, 255 adding 255 and going on.
    /// </summary>
    /// <param name="intervals">The intervals.</param>
    /// <returns>The bytes.</returns>
    internal static byte[] Flux(int[] intervals)
    {
        List<byte> data = [];
        foreach (int interval in intervals)
        {
            int left = interval;
            while (left >= 255)
            {
                data.Add(255);
                left -= 255;
            }

            data.Add((byte)left);
        }

        return [.. data];
    }

    /// <summary>
    ///  Adds a chunk to an A2R image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="id">The chunk's name.</param>
    /// <param name="data">What it holds.</param>
    internal static void Chunk(List<byte> image, string id, IReadOnlyCollection<byte> data)
    {
        image.AddRange(Encoding.ASCII.GetBytes(id));
        Add32(image, (uint)data.Count);
        image.AddRange(data);
    }
}
