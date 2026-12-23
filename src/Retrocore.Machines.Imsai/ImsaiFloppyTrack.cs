// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  A track of a single-density 8-inch disk as the bit cells that pass the head, each a clock pulse or none and a data
///  pulse or none, and the sectors read from them.
/// </summary>
/// <remarks>
///  <para>
///   At 360 RPM and 4 µs a cell, a turn is 41,667 cells. A mark is a byte with clock pulses missing: <c>$D7</c> clocks
///   for the index mark and <c>$C7</c> for the ID and data marks (IMSAI's <i>Floppy Disk System</i> manual, 1977,
///   pp. 1-10, 1-11 and 3-8, whose text has the first as <c>D6</c>).
///  </para>
///  <para>
///   A track made from sectors is laid out as the controller's firmware formats one: gaps of zeros, 31 bytes before an
///   ID field and 16 before a data field.
///  </para>
/// </remarks>
internal static class ImsaiFloppyTrack
{
    /// <summary>
    ///  The cells in a turn.
    /// </summary>
    internal const int Cells = 41_667;

    /// <summary>
    ///  A cell's data pulse.
    /// </summary>
    internal const byte Data = 1;

    /// <summary>
    ///  A cell's clock pulse.
    /// </summary>
    internal const byte Clock = 2;

    /// <summary>
    ///  The index mark's clocks.
    /// </summary>
    internal const byte IndexClocks = 0xD7;

    /// <summary>
    ///  The ID and data marks' clocks.
    /// </summary>
    internal const byte MarkClocks = 0xC7;

    private const byte AllClocks = 0xFF;
    private const byte IndexMark = 0xFC;
    private const byte IdMark = 0xFE;
    private const int IndexGap = 46;
    private const int IdGap = 31;
    private const int DataGap = 16;

    // The most cells between an ID field and its data mark: the 17 bytes of the format, and as much again.
    private const int DataSearch = 34 * 8;

    /// <summary>
    ///  Lays out a track's sectors.
    /// </summary>
    /// <param name="sectors">The sectors, in the order they pass the head.</param>
    /// <returns>The cells, none with a pulse when the track has no single-density sector.</returns>
    internal static byte[] Encode(IReadOnlyList<FloppySector> sectors)
    {
        byte[] cells = new byte[Cells];
        if (!sectors.Any(sector => !sector.DoubleDensity)) { return cells; }
        Array.Fill(cells, Clock);
        int at = IndexGap * 8;
        Put(cells, ref at, IndexMark, IndexClocks);
        foreach (FloppySector sector in sectors)
        {
            if (sector.DoubleDensity) { continue; }
            int bytes = IdGap + 7 + DataGap + 1 + sector.Data.Length + 3;
            if (at + (bytes * 8) > Cells) { break; }
            at += IdGap * 8;
            ushort crc = 0xFFFF;
            Put(cells, ref at, IdMark, MarkClocks, ref crc);
            foreach (byte value in (ReadOnlySpan<byte>)[sector.Track, sector.Side, sector.Sector, sector.SizeCode])
            {
                Put(cells, ref at, value, AllClocks, ref crc);
            }

            PutCrc(cells, ref at, crc);
            at += DataGap * 8;
            crc = 0xFFFF;
            Put(cells, ref at, sector.DataAddressMark, MarkClocks, ref crc);
            foreach (byte value in sector.Data) { Put(cells, ref at, value, AllClocks, ref crc); }
            PutCrc(cells, ref at, sector.CrcError ? (ushort)~crc : crc);
            at += 8;
        }

        return cells;
    }

    /// <summary>
    ///  Finds a track's sectors: each ID field with a good CRC and the data field after it.
    /// </summary>
    /// <param name="cells">The cells.</param>
    /// <returns>The sectors, in the order they pass the head from the index.</returns>
    internal static List<FloppySector> Decode(ReadOnlySpan<byte> cells)
    {
        List<FloppySector> sectors = [];
        for (int start = 0; start < Cells; start++)
        {
            if (!IsMark(cells, start, IdMark)) { continue; }
            int at = start;
            ushort crc = 0xFFFF;
            Take(cells, ref at, ref crc);
            byte track = Take(cells, ref at, ref crc);
            byte side = Take(cells, ref at, ref crc);
            byte number = Take(cells, ref at, ref crc);
            byte size = Take(cells, ref at, ref crc);
            Take(cells, ref at, ref crc);
            Take(cells, ref at, ref crc);
            if (crc != 0) { continue; }
            for (int offset = 0; offset < DataSearch; offset++)
            {
                int field = at + offset;
                if (IsMark(cells, field, IdMark)) { break; }
                byte mark = ByteAt(cells, field, Data);
                if (ByteAt(cells, field, Clock) != MarkClocks || mark is < 0xF8 or > 0xFB) { continue; }
                crc = 0xFFFF;
                Take(cells, ref field, ref crc);
                byte[] data = new byte[128 << (size & 3)];
                for (int index = 0; index < data.Length; index++)
                {
                    data[index] = Take(cells, ref field, ref crc);
                }

                Take(cells, ref field, ref crc);
                Take(cells, ref field, ref crc);
                sectors.Add(new(track, side, number, data, doubleDensity: false, mark) { CrcError = crc != 0 });
                break;
            }
        }

        return sectors;
    }

    /// <summary>
    ///  Adds a byte to IBM's CRC, x^16 + x^12 + x^5 + 1.
    /// </summary>
    /// <param name="crc">The CRC so far, $FFFF to start.</param>
    /// <param name="value">The byte.</param>
    /// <returns>The CRC.</returns>
    internal static ushort Crc(ushort crc, byte value)
    {
        crc ^= (ushort)(value << 8);
        for (int bit = 0; bit < 8; bit++)
        {
            crc = (ushort)((crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1);
        }

        return crc;
    }

    private static bool IsMark(ReadOnlySpan<byte> cells, int start, byte mark) =>
        cells[start % Cells] == (Clock | Data)
            && ByteAt(cells, start, Clock) == MarkClocks
            && ByteAt(cells, start, Data) == mark;

    private static byte ByteAt(ReadOnlySpan<byte> cells, int start, byte pulse)
    {
        int value = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            value = (value << 1) | ((cells[(start + bit) % Cells] & pulse) != 0 ? 1 : 0);
        }

        return (byte)value;
    }

    private static byte Take(ReadOnlySpan<byte> cells, ref int at, ref ushort crc)
    {
        byte value = ByteAt(cells, at, Data);
        at += 8;
        crc = Crc(crc, value);
        return value;
    }

    private static void PutCrc(byte[] cells, ref int at, ushort crc)
    {
        Put(cells, ref at, (byte)(crc >> 8), AllClocks);
        Put(cells, ref at, (byte)crc, AllClocks);
    }

    private static void Put(byte[] cells, ref int at, byte value, byte clocks, ref ushort crc)
    {
        crc = Crc(crc, value);
        Put(cells, ref at, value, clocks);
    }

    private static void Put(byte[] cells, ref int at, byte value, byte clocks)
    {
        for (int bit = 7; bit >= 0; bit--)
        {
            cells[at++] = (byte)(((value >> bit) & 1) | (((clocks >> bit) & 1) << 1));
        }
    }
}
