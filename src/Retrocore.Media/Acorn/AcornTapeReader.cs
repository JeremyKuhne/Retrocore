// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Acorn;

/// <summary>
///  Finds the blocks that the BBC Micro's cassette filing system recorded in a tape's half-cycles.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="AcornTapeBuilder"/> describes a block. Bytes are read at both rates, and a block is one whose header adds
///   up to its check, so what other programs recorded in their own ways is passed over.
///  </para>
/// </remarks>
internal static class AcornTapeReader
{
    private const byte Synchronisation = 0x2A;
    private const int LongestName = 10;

    // What follows the name in a header, and its check.
    private const int Fields = 17;
    private const int LongestBlock = 256;

    /// <summary>
    ///  Finds the blocks.
    /// </summary>
    /// <param name="halfCycles">The half-cycles.</param>
    /// <param name="places">Is given the half-cycle after each byte that is in no block, in order.</param>
    /// <returns>The blocks, in order.</returns>
    internal static List<AcornTapeBlock> Blocks(List<int> halfCycles, List<int> places)
    {
        List<AcornTapeBlock> blocks = [];
        List<(byte Value, int Start, int End)>[] rates = [Bytes(halfCycles, 1), Bytes(halfCycles, 4)];
        for (int rate = 0; rate < rates.Length; rate++)
        {
            List<(byte Value, int Start, int End)> bytes = rates[rate];
            for (int at = 0; at < bytes.Count; at++)
            {
                if (Block(bytes, at, rate == 0 ? 1200 : 300) is not ({ } block, int next)) { continue; }
                blocks.Add(block);
                at = next - 1;
            }
        }

        blocks.Sort((one, other) => one.Start.CompareTo(other.Start));

        // Other bytes are told only at the usual rate. A byte of the slower one can seem several there.
        int passed = 0;
        foreach ((byte _, int start, int end) in rates[0])
        {
            while (passed < blocks.Count && blocks[passed].End <= start) { passed++; }
            if (passed == blocks.Count || start < blocks[passed].Start) { places.Add(end); }
        }

        return blocks;
    }

    // The block whose synchronisation byte is there, and the byte after it.
    private static (AcornTapeBlock Block, int Next)? Block(List<(byte Value, int Start, int End)> bytes, int at, int baud)
    {
        if (bytes[at].Value != Synchronisation) { return null; }
        int name = 0;
        while (name <= LongestName && at + 1 + name < bytes.Count && bytes[at + 1 + name].Value != 0) { name++; }
        int length = name + 1 + Fields;
        if (name is 0 or > LongestName || Follow(bytes, at, length + 3) != length + 3) { return null; }
        byte[] header = Values(bytes, at + 1, length + 2);
        if (AcornTapeBuilder.Crc(header.AsSpan(0, length)) != BinaryPrimitives.ReadUInt16BigEndian(header.AsSpan(length)))
        {
            return null;
        }

        ReadOnlySpan<byte> fields = header.AsSpan(name + 1, Fields);
        int count = BinaryPrimitives.ReadUInt16LittleEndian(fields[10..]);
        if (count > LongestBlock) { return null; }
        int next = at + length + 3;
        byte[] data = new byte[count];
        bool isWhole = true;
        if (count != 0)
        {
            // A byte that did not read breaks the run.
            int whole = count + 2;
            int found = next < bytes.Count && bytes[next].Start == bytes[next - 1].End ? Follow(bytes, next, whole) : 0;
            byte[] read = Values(bytes, next, found);
            read.AsSpan(0, Math.Min(found, count)).CopyTo(data);
            isWhole = found == whole && AcornTapeBuilder.Crc(data) == BinaryPrimitives.ReadUInt16BigEndian(read.AsSpan(count));
            next += found;
        }

        return (
            new(
                bytes[at].Start,
                bytes[next - 1].End,
                baud,
                header[..name],
                BinaryPrimitives.ReadUInt32LittleEndian(fields),
                BinaryPrimitives.ReadUInt32LittleEndian(fields[4..]),
                BinaryPrimitives.ReadUInt16LittleEndian(fields[8..]),
                fields[12],
                data,
                isWhole),
            next);
    }

    // How many bytes follow one another at once from there, up to as many as are wanted.
    private static int Follow(List<(byte Value, int Start, int End)> bytes, int at, int most)
    {
        int count = 1;
        while (count < most && at + count < bytes.Count && bytes[at + count].Start == bytes[at + count - 1].End)
        {
            count++;
        }

        return count;
    }

    private static byte[] Values(List<(byte Value, int Start, int End)> bytes, int at, int count) =>
        [.. bytes.GetRange(at, count).Select(each => each.Value)];

    // The characters of a start bit, 8 bits from bit 0 and a stop bit, where a 0 is so many cycles of 1200 Hz and a 1 twice
    // as many of 2400 Hz.
    private static List<(byte Value, int Start, int End)> Bytes(List<int> halfCycles, int scale)
    {
        List<(byte Value, int Start, int End)> bytes = [];
        for (int at = 0; at < halfCycles.Count; at++)
        {
            int next = at;
            if (Bit(ref next) != 0) { continue; }
            int value = 0;
            bool isGood = true;
            for (int bit = 0; bit < 8 && isGood; bit++)
            {
                int read = Bit(ref next);
                isGood = read >= 0;
                if (read == 1) { value |= 1 << bit; }
            }

            if (!isGood || Bit(ref next) != 1) { continue; }
            bytes.Add(((byte)value, at, next));
            at = next - 1;
        }

        return bytes;

        // The bit there, or -1 for none.
        int Bit(ref int at)
        {
            if (at >= halfCycles.Count) { return -1; }
            int length = halfCycles[at];
            if (length >= AcornTones.Silence) { return -1; }
            int end = at + (scale * (length == 1 ? 4 : 2));
            if (end > halfCycles.Count) { return -1; }
            for (; at < end; at++)
            {
                if (halfCycles[at] != length) { return -1; }
            }

            return length == 1 ? 1 : 0;
        }
    }
}
