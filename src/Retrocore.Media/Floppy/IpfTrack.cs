// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  A track of an <see cref="IpfFormat"/> image: the cells written on it, from the index pulse on, and what a WD1772 or
///  µPD765 reads of them.
/// </summary>
/// <remarks>
///  <para>
///   Each bit is two cells, a clock and then the data. The elements of a block give either the cells themselves (sync
///   marks, which have a clock missing) or the bits, which MFM gives clocks: one between two zeros. The gap after a block
///   is filled from both of its ends, by its forward elements and its backward ones, and an element without a length has
///   what the others leave: where both ends have one they meet in the middle, which is the place that a drive starts and
///   stops writing at (<em>IPF Documentation</em>, sections 3.7.1 and 3.7.2).
///  </para>
///  <para>
///   The controller finds bytes by the sync mark <c>$4489</c>, an <c>$A1</c> without one of its clocks, and by
///   <c>$5224</c>, a <c>$C2</c> without one, wherever they are when it reads a track. What it then gives was found from
///   STX images, and gives their tracks byte for byte, with the syncs that data has by chance: a <c>$5224</c> also ends
///   the byte that it is in, which reads as the last eight data bits, if four cells of it or more have passed. One is in
///   the first <c>$A1</c> after zeros, which so reads as <c>$14</c> or <c>$C2</c>. A <c>$4489</c> ends its byte unread.
///  </para>
/// </remarks>
internal sealed class IpfTrack
{
    private const int DescriptorSize = 32;
    private const int CellsPerByte = 16;

    // The elements' kinds.
    private const int GapLength = 1;
    private const int SyncElement = 1;
    private const int DataElement = 2;
    private const int GapElement = 3;
    private const int RawElement = 4;
    private const int RandomElement = 5;

    // What a block's flags say, in an image by the second of the encoders.
    private const uint SpsEncoder = 2;
    private const uint HasForwardGap = 1;
    private const uint HasBackwardGap = 2;
    private const uint SizesInBits = 4;

    // The block of a Copylock ST track that was recorded slower, and the time of its cells.
    private const uint CopylockSt = 5;
    private const int CopylockBlock = 5;
    private const double CopylockTime = 1.05;

    // Twice the cells of a high-density track: more is no track.
    private const int MostCells = 400_000;

    // Real tracks have a block a sector, 70 at most in those seen.
    private const int MostBlocks = 1024;

    // A gap's list has a few elements, and a block's data few that are empty, if any.
    private const int MostElements = 1024;

    // A drive that finds no transition for this long, 32 µs, turns up its gain until it reads noise. MFM's longest time
    // without one is 4 cells.
    private const int QuietCells = 16;

    private const ushort MarkSync = 0x4489;
    private const ushort IndexSync = 0x5224;
    private const byte IdMark = 0xFE;
    private const int IdLength = 6;
    private const int MarkWindow = 43 * CellsPerByte;
    private const int LeastCells = 4;

    // The size code's bit that a µPD765 goes by and a WD1772 doesn't.
    private const int LongSize = 4;

    private const int TurnMicroseconds = 200_000;

    private readonly bool[] _cells;
    private readonly bool[] _random;

    // The time from the index pulse to each cell's end, as a fraction of the turn.
    private readonly double[] _times;

    private IpfTrack(bool[] cells, bool[] random, double[] times)
    {
        _cells = cells;
        _random = random;
        _times = times;
    }

    /// <summary>
    ///  Reads a track.
    /// </summary>
    /// <param name="blocks">The blocks' descriptors and their data.</param>
    /// <param name="count">The number of blocks.</param>
    /// <param name="encoder">The kind of encoder that made the image.</param>
    /// <param name="start">Where the first block starts, in cells from the index pulse.</param>
    /// <param name="density">The kind of speed that the track was recorded at.</param>
    /// <returns>The track.</returns>
    /// <exception cref="InvalidDataException">The track is damaged.</exception>
    public static IpfTrack Read(ReadOnlySpan<byte> blocks, int count, uint encoder, uint start, uint density)
    {
        if (count > blocks.Length / DescriptorSize) { throw new InvalidDataException("it ends in its blocks"); }
        if (count > MostBlocks) { throw new InvalidDataException("it has more blocks than a track can"); }
        List<bool> cells = [];
        List<bool> random = [];
        List<double> lengths = [];
        for (int index = 0; index < count; index++)
        {
            ReadBlock(blocks, blocks.Slice(index * DescriptorSize, DescriptorSize), encoder, cells, random);
            double length = density == CopylockSt && index == CopylockBlock ? CopylockTime : 1;
            while (lengths.Count < cells.Count) { lengths.Add(length); }
        }

        // The first block starts where the track says, and the last goes on past the index pulse.
        int total = cells.Count;
        if (total == 0) { throw new InvalidDataException("it has no length"); }
        int first = (int)(start % (uint)total);
        bool[] turned = new bool[total];
        bool[] noise = new bool[total];
        double[] times = new double[total];
        for (int index = 0; index < total; index++)
        {
            int place = (first + index) % total;
            turned[place] = cells[index];
            noise[place] = random[index];
            times[place] = lengths[index];
        }

        double turn = lengths.Sum();
        double time = 0;
        for (int index = 0; index < total; index++)
        {
            time += times[index];
            times[index] = time / turn;
        }

        AddQuiet(turned, noise);
        return new(turned, noise, times);
    }

    private static void ReadBlock(ReadOnlySpan<byte> blocks, ReadOnlySpan<byte> descriptor, uint encoder, List<bool> cells, List<bool> random)
    {
        uint dataCells = Field(descriptor, 0);
        uint gapCells = Field(descriptor, 1);
        uint flags = encoder == SpsEncoder ? Field(descriptor, 5) : 0;
        if ((long)cells.Count + dataCells + gapCells > MostCells)
        {
            throw new InvalidDataException("it is longer than a track");
        }

        int start = cells.Count;
        if (dataCells != 0)
        {
            ReadData(blocks, Field(descriptor, 7), (flags & SizesInBits) != 0, start + (int)dataCells, cells, random);
            if (cells.Count - start != dataCells)
            {
                throw new InvalidDataException("a block's data is shorter than it says");
            }
        }

        if (gapCells == 0) { return; }
        List<(int? Length, bool[] Sample)> forward = [];
        List<(int? Length, bool[] Sample)> backward = [];
        uint at = Field(descriptor, 2);
        if ((flags & HasForwardGap) != 0) { forward = ReadGap(blocks, ref at); }
        if ((flags & HasBackwardGap) != 0) { backward = ReadGap(blocks, ref at); }
        if (forward.Count == 0 && backward.Count == 0)
        {
            bool[] usual = Bits([(byte)Field(descriptor, 6)], 8);
            forward = [(null, usual)];
            backward = [(null, usual)];
        }

        foreach (bool bit in Fill((int)gapCells / 2, forward, backward))
        {
            AddBit(bit, isRandom: false, cells, random);
        }

        // An odd cell is left when a block's data has one, as where a write ends between two.
        while (cells.Count - start < dataCells + gapCells)
        {
            cells.Add(item: false);
            random.Add(item: false);
        }
    }

    private static void ReadData(ReadOnlySpan<byte> blocks, uint start, bool inBits, int end, List<bool> cells, List<bool> random)
    {
        uint at = start;
        int empty = 0;
        while (Next(blocks, ref at) is var (kind, size) && kind != 0)
        {
            if (size == 0 && ++empty > MostElements)
            {
                throw new InvalidDataException("a block has too many empty elements");
            }

            long bits = inBits ? size : (long)size * 8;
            bool isCells = kind is SyncElement or RawElement;
            if (cells.Count + (isCells ? bits : bits * 2) > end)
            {
                throw new InvalidDataException("a block's data is longer than it says");
            }

            switch (kind)
            {
                case SyncElement or RawElement:
                    foreach (bool cell in Sample(blocks, ref at, (int)bits))
                    {
                        cells.Add(cell);
                        random.Add(item: false);
                    }

                    break;
                case DataElement or GapElement:
                    foreach (bool bit in Sample(blocks, ref at, (int)bits))
                    {
                        AddBit(bit, isRandom: false, cells, random);
                    }

                    break;
                case RandomElement:
                    for (int index = 0; index < bits; index++) { AddBit(bit: false, isRandom: true, cells, random); }
                    break;
                default:
                    throw new InvalidDataException($"it has data of an unknown kind, {kind}");
            }
        }
    }

    private static List<(int? Length, bool[] Sample)> ReadGap(ReadOnlySpan<byte> blocks, ref uint at)
    {
        List<(int? Length, bool[] Sample)> elements = [];
        int? length = null;
        long total = 0;
        int count = 0;
        while (Next(blocks, ref at) is var (kind, size) && kind != 0)
        {
            // Blocks can share a list, so a long one would be read again and again.
            total += size;
            if (++count > MostElements || total > MostCells)
            {
                throw new InvalidDataException("a gap's list is longer than a track's can be");
            }

            if (kind == GapLength)
            {
                length = (int)size;
                continue;
            }

            if (kind != GapLength + 1 || size == 0)
            {
                throw new InvalidDataException("it has a gap of an unknown kind");
            }

            elements.Add((length, Sample(blocks, ref at, (int)size)));
            length = null;
        }

        return elements;
    }

    // Fills a gap's bits. The forward elements repeat from their start on, and the backward ones back from their end, so
    // that they fit what they are next to. Bits that no element takes go to the first of the backward ones, or without any
    // to the last forward one.
    private static bool[] Fill(int length, List<(int? Length, bool[] Sample)> forward, List<(int? Length, bool[] Sample)> backward)
    {
        bool[] bits = new bool[length];
        int left = length - forward.Sum(element => element.Length ?? 0) - backward.Sum(element => element.Length ?? 0);
        left = Math.Max(left, 0);
        bool isForwardOpen = forward.Exists(element => element.Length is null);
        bool isBackwardOpen = backward.Exists(element => element.Length is null);
        int forwardRest = !isForwardOpen ? 0 : isBackwardOpen ? left / 2 : left;
        int at = 0;
        foreach ((int? size, bool[] sample) in forward)
        {
            int count = Math.Min(size ?? forwardRest, length - at);
            for (int index = 0; index < count; index++) { bits[at + index] = sample[index % sample.Length]; }
            at += count;
        }

        int start = at;
        int end = length;
        for (int element = backward.Count - 1; element >= 0; element--)
        {
            (int? size, bool[] sample) = backward[element];
            int count = element == 0 ? end - start : Math.Min(size ?? (left - forwardRest), end - start);
            for (int index = 1; index <= count; index++)
            {
                bits[end - index] = sample[sample.Length - 1 - ((index - 1) % sample.Length)];
            }

            end -= count;
        }

        if (backward.Count == 0)
        {
            bool[] last = forward[^1].Sample;
            for (int index = at; index < length; index++) { bits[index] = last[(index - at) % last.Length]; }
        }

        return bits;
    }

    // An element's kind and size, and moves past its head. Three bits of the head are the size's length and five the kind;
    // a list ends with a head of zero.
    private static (int Kind, uint Size) Next(ReadOnlySpan<byte> blocks, ref uint at)
    {
        if (at >= blocks.Length) { throw new InvalidDataException("a list goes past its end"); }
        byte head = blocks[(int)at++];
        if (head == 0) { return default; }
        int width = head >> 5;
        if (width > sizeof(uint) || width > blocks.Length - at)
        {
            throw new InvalidDataException("an element has no size");
        }

        uint size = 0;
        for (int index = 0; index < width; index++) { size = (size << 8) | blocks[(int)at++]; }
        return (head & 0x1F, size);
    }

    private static bool[] Sample(ReadOnlySpan<byte> blocks, ref uint at, int bits)
    {
        int bytes = (bits + 7) / 8;
        if (bytes > blocks.Length - at) { throw new InvalidDataException("an element goes past its end"); }
        bool[] sample = Bits(blocks.Slice((int)at, bytes), bits);
        at += (uint)bytes;
        return sample;
    }

    private static bool[] Bits(ReadOnlySpan<byte> bytes, int count)
    {
        bool[] bits = new bool[count];
        for (int index = 0; index < count; index++) { bits[index] = (bytes[index / 8] & (0x80 >> (index % 8))) != 0; }
        return bits;
    }

    // Adds a bit's clock, which is there between two zeros, and the bit.
    private static void AddBit(bool bit, bool isRandom, List<bool> cells, List<bool> random)
    {
        cells.Add(!bit && (cells.Count == 0 || !cells[^1]));
        cells.Add(bit);
        random.Add(isRandom);
        random.Add(isRandom);
    }

    // Marks the cells that read as noise for want of transitions.
    private static void AddQuiet(bool[] cells, bool[] random)
    {
        // The track is a loop, so what is quiet at its end goes on at its start.
        int quiet = cells.Length - 1 - Array.LastIndexOf(cells, value: true);
        for (int index = 0; index < cells.Length; index++)
        {
            quiet = cells[index] ? 0 : quiet + 1;
            if (quiet > QuietCells) { random[index] = true; }
        }
    }

    /// <summary>
    ///  Finds the track's sectors: its ID fields, each with the data field that follows it, if any.
    /// </summary>
    /// <returns>The sectors, in the order that they pass the head.</returns>
    public IReadOnlyList<FloppySector> Sectors()
    {
        List<(int Start, byte Mark)> marks = Marks();
        List<FloppySector> sectors = [];
        for (int index = 0; index < marks.Count; index++)
        {
            (int start, byte mark) = marks[index];
            if (mark != IdMark) { continue; }
            byte[] id = Bytes(start, IdLength);
            bool isIdGood = Crc(IdMark, id) == 0;

            // The data field is the next mark's, close after the ID field's end. The track's last sector can have its data
            // past the index pulse.
            (int dataStart, byte dataMark) = marks[(index + 1) % marks.Count];
            int distance = (dataStart - start + _cells.Length) % _cells.Length;
            bool hasData = isIdGood && dataMark != IdMark && distance <= ((IdLength + 1) * CellsPerByte) + MarkWindow;
            byte[] data = new byte[128 << (id[3] & 3)];
            byte[] random = [];
            bool isDataGood = true;
            int? time = null;
            byte[] whole = [];
            bool isWholeGood = false;
            if (hasData)
            {
                if ((id[3] & LongSize) != 0)
                {
                    byte[] longField = Bytes(dataStart, (128 << (id[3] & 7)) + 2);
                    whole = longField[..^2];
                    isWholeGood = Crc(dataMark, longField) == 0;
                }

                byte[] field = Bytes(dataStart, data.Length + 2);
                field.AsSpan(0, data.Length).CopyTo(data);
                byte[] mask = Mask(dataStart, field.Length);
                bool isSteady = mask.AsSpan().IndexOfAnyExcept((byte)0) < 0;
                isDataGood = isSteady && Crc(dataMark, field) == 0;
                if (mask.AsSpan(0, data.Length).IndexOfAnyExcept((byte)0) >= 0) { random = mask[..data.Length]; }
                time = (int)Math.Round(TurnMicroseconds * Turn(dataStart, data.Length * CellsPerByte));
            }

            sectors.Add(new(id[0], id[1], id[2], data, doubleDensity: true, hasData ? dataMark : (byte)0xFB)
            {
                Angle = _times[(start + _cells.Length - 1) % _cells.Length] % 1,
                SizeCode = id[3],
                HasData = hasData,
                IdCrcError = !isIdGood,
                CrcError = !isDataGood,
                RandomBits = random,
                LongData = whole,
                LongCrcError = !isWholeGood,
                ReadTime = time
            });
        }

        return [.. sectors.OrderBy(sector => sector.Angle)];
    }

    // The ID and data marks that follow three syncs in a row, and where the byte after each starts.
    private List<(int Start, byte Mark)> Marks()
    {
        List<(int Start, byte Mark)> marks = [];
        for (int index = 0; index < _cells.Length; index++)
        {
            if (Cells(index) != MarkSync
                || Cells(index + CellsPerByte) != MarkSync
                || Cells(index + (2 * CellsPerByte)) != MarkSync)
            {
                continue;
            }

            int start = index + (3 * CellsPerByte);
            byte mark = Bytes(start, 1)[0];
            if (mark is IdMark or (>= 0xF8 and <= 0xFB) && Cells(start) != MarkSync)
            {
                marks.Add(((start + CellsPerByte) % _cells.Length, mark));
            }
        }

        return marks;
    }

    /// <summary>
    ///  Gets the track as a WD1772's read track command gives it, from the index pulse on.
    /// </summary>
    /// <returns>The track's bytes.</returns>
    public byte[] Image()
    {
        List<byte> bytes = [];
        uint register = 0;
        int count = 0;
        for (int index = 0; index < _cells.Length; index++)
        {
            register = (register << 1) | (_cells[index] ? 1u : 0);
            count++;
            if (count == CellsPerByte)
            {
                bytes.Add(Data(register));
                count = 0;
            }

            if (index < CellsPerByte - 1 || (ushort)register is not (MarkSync or IndexSync)) { continue; }

            // The last of the byte's cells is a clock when their count is odd.
            if ((ushort)register == IndexSync && count >= LeastCells) { bytes.Add(Data(register >> (count & 1))); }
            count = 0;
        }

        return [.. bytes];
    }

    private static byte Data(uint cells)
    {
        int value = 0;
        for (int bit = 7; bit >= 0; bit--) { value = (value << 1) | (int)((cells >> (bit * 2)) & 1); }
        return (byte)value;
    }

    private ushort Cells(int start)
    {
        int value = 0;
        for (int index = 0; index < CellsPerByte; index++)
        {
            value = (value << 1) | (_cells[(start + index) % _cells.Length] ? 1 : 0);
        }

        return (ushort)value;
    }

    // The bytes from a cell on, past the index pulse if they go so far.
    private byte[] Bytes(int start, int count) => Bytes(_cells, start, count);

    private byte[] Mask(int start, int count) => Bytes(_random, start, count);

    private static byte[] Bytes(bool[] cells, int start, int count)
    {
        byte[] bytes = new byte[count];
        for (int bit = 0; bit < count * 8; bit++)
        {
            if (cells[(start + (bit * 2) + 1) % cells.Length]) { bytes[bit / 8] |= (byte)(0x80 >> (bit % 8)); }
        }

        return bytes;
    }

    // The part of a turn that some cells take.
    private double Turn(int start, int count)
    {
        double before = start == 0 ? 0 : _times[start - 1];
        int end = start + count - 1;
        return _times[end % _cells.Length] + (end / _cells.Length) - before;
    }

    private static ushort Crc(byte mark, ReadOnlySpan<byte> field) =>
        DmkFormat.Crc(DmkFormat.Crc(0xFFFF, [0xA1, 0xA1, 0xA1, mark]), field);

    private static uint Field(ReadOnlySpan<byte> descriptor, int index) => BinaryPrimitives.ReadUInt32BigEndian(descriptor[(index * 4)..]);
}
