// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Chd;

/// <summary>
///  Decompresses a hunk that a CHD has as sound: FLAC frames of two channels of 16 bits, with no stream header.
/// </summary>
/// <remarks>
///  <para>
///   The frames are as RFC 9639, <i>Free Lossless Audio Codec (FLAC)</i>, has them. Their own checksums are passed over,
///   as the hunk has one of its own.
///  </para>
/// </remarks>
internal static class ChdFlac
{
    private const int Channels = 2;
    private const int SampleBits = 16;
    private const int FrameBytes = Channels * SampleBits / 8;

    /// <summary>
    ///  Decompresses a hunk.
    /// </summary>
    /// <param name="source">
    ///  The compressed bytes: the order of a sample's bytes, <c>L</c> or <c>B</c>, and then the frames.
    /// </param>
    /// <param name="hunk">Where the hunk goes.</param>
    /// <exception cref="InvalidDataException">The bytes are damaged.</exception>
    internal static void Decompress(ReadOnlySpan<byte> source, Span<byte> hunk)
    {
        if (source.IsEmpty || source[0] is not ((byte)'L' or (byte)'B')) { throw Damaged(); }
        if (hunk.Length % FrameBytes != 0) { throw Damaged(); }
        bool isLittle = source[0] == 'L';
        ChdBits bits = new(source[1..]);
        while (!hunk.IsEmpty)
        {
            (int length, int assignment) = Header(ref bits);
            if (length > hunk.Length / FrameBytes) { throw Damaged(); }
            long[] left = new long[length];
            long[] right = new long[length];

            // The channel that is a difference has a bit more.
            Subframe(ref bits, left, assignment == 9 ? SampleBits + 1 : SampleBits);
            Subframe(ref bits, right, assignment is 8 or 10 ? SampleBits + 1 : SampleBits);
            bits.Align();
            _ = bits.Read(16);
            if (bits.IsPastEnd) { throw Damaged(); }

            for (int index = 0; index < length; index++)
            {
                (long first, long second) = (left[index], right[index]);
                (first, second) = assignment switch
                {
                    8 => (first, first - second),
                    9 => (first + second, second),
                    10 => Middle(first, second),
                    _ => (first, second)
                };

                Put(hunk[(index * FrameBytes)..], (short)first, isLittle);
                Put(hunk[((index * FrameBytes) + 2)..], (short)second, isLittle);
            }

            hunk = hunk[(length * FrameBytes)..];
        }
    }

    // The middle has lost its lowest bit, which is the difference's too.
    private static (long Left, long Right) Middle(long middle, long side)
    {
        middle = (middle << 1) | (side & 1);
        return ((middle + side) >> 1, (middle - side) >> 1);
    }

    private static void Put(Span<byte> place, short sample, bool isLittle)
    {
        if (isLittle) { BinaryPrimitives.WriteInt16LittleEndian(place, sample); }
        else { BinaryPrimitives.WriteInt16BigEndian(place, sample); }
    }

    // A frame's header: its samples a channel, and how the channels are kept.
    private static (int Length, int Assignment) Header(ref ChdBits bits)
    {
        // The sync code and a reserved bit.
        if (bits.Read(15) != 0b111_1111_1111_1100) { throw Damaged(); }
        _ = bits.Bit();
        int size = (int)bits.Read(4);
        int rate = (int)bits.Read(4);
        int assignment = (int)bits.Read(4);
        int depth = (int)bits.Read(3);
        _ = bits.Bit();

        // Two channels of 16 bits, or as many as the stream's header would say.
        if (assignment is not (1 or 8 or 9 or 10) || depth is not (0 or 4)) { throw Damaged(); }

        // The frame's number, as UTF-8 has a character's: a first byte that starts with two or more ones says how many
        // bytes there are.
        int more = 0;
        for (int first = (int)bits.Read(8); (first & 0x80) != 0; first <<= 1) { more++; }
        for (; more > 1; more--) { _ = bits.Read(8); }

        int length = size switch
        {
            1 => 192,
            >= 2 and <= 5 => 144 << size,
            6 => (int)bits.Read(8) + 1,
            7 => (int)bits.Read(16) + 1,
            >= 8 => 1 << size,
            _ => throw Damaged()
        };

        _ = bits.Read(rate switch { 12 => 8, 13 or 14 => 16, _ => 0 });
        _ = bits.Read(8);
        return (length, assignment);
    }

    private static void Subframe(ref ChdBits bits, Span<long> samples, int depth)
    {
        if (bits.Bit() != 0) { throw Damaged(); }
        int type = (int)bits.Read(6);
        int wasted = bits.Bit() == 0 ? 0 : (int)Math.Min(bits.Unary() + 1, 64);
        depth -= wasted;
        if (depth <= 0) { throw Damaged(); }

        switch (type)
        {
            case 0:
                samples.Fill(bits.ReadSigned(depth));
                break;
            case 1:
                for (int index = 0; index < samples.Length; index++) { samples[index] = bits.ReadSigned(depth); }
                break;
            case >= 8 and <= 12:
                Predicted(ref bits, samples, depth, type - 8, isFixed: true);
                break;
            case >= 32:
                Predicted(ref bits, samples, depth, type - 31, isFixed: false);
                break;
            default:
                throw Damaged();
        }

        if (wasted != 0)
        {
            foreach (ref long sample in samples) { sample <<= wasted; }
        }
    }

    // Samples that are each a weighted sum of those before, and what was left over.
    private static void Predicted(ref ChdBits bits, Span<long> samples, int depth, int order, bool isFixed)
    {
        if (order > samples.Length) { throw Damaged(); }
        for (int index = 0; index < order; index++) { samples[index] = bits.ReadSigned(depth); }

        // The sample just before has the first weight.
        Span<int> weights = stackalloc int[order];
        int shift = 0;
        if (isFixed)
        {
            ReadOnlySpan<int> known = order switch
            {
                0 => [],
                1 => [1],
                2 => [2, -1],
                3 => [3, -3, 1],
                _ => [4, -6, 4, -1]
            };

            known.CopyTo(weights);
        }
        else
        {
            int precision = (int)bits.Read(4) + 1;
            shift = (int)bits.ReadSigned(5);
            if (precision == 16 || shift < 0) { throw Damaged(); }
            foreach (ref int weight in weights) { weight = (int)bits.ReadSigned(precision); }
        }

        Residual(ref bits, samples, order);
        for (int index = order; index < samples.Length; index++)
        {
            long sum = 0;
            for (int weight = 0; weight < order; weight++) { sum += weights[weight] * samples[index - weight - 1]; }
            samples[index] = (int)(samples[index] + (sum >> shift));
        }
    }

    // What the prediction leaves over, in Rice codes whose parameter each part of the block has for itself.
    private static void Residual(ref ChdBits bits, Span<long> samples, int order)
    {
        int method = (int)bits.Read(2);
        if (method > 1) { throw Damaged(); }
        int parameterBits = method == 0 ? 4 : 5;
        int parts = 1 << (int)bits.Read(4);
        int length = samples.Length / parts;
        if (samples.Length % parts != 0 || length < order) { throw Damaged(); }

        for (int part = 0; part < parts; part++)
        {
            Span<long> values = samples.Slice(part * length, length);
            if (part == 0) { values = values[order..]; }
            int parameter = (int)bits.Read(parameterBits);
            if (parameter == (1 << parameterBits) - 1)
            {
                // Numbers as they are.
                int size = (int)bits.Read(5);
                foreach (ref long value in values) { value = bits.ReadSigned(size); }
                continue;
            }

            foreach (ref long value in values)
            {
                ulong folded = ((ulong)bits.Unary() << parameter) | bits.Read(parameter);
                value = (long)(folded >> 1) ^ -(long)(folded & 1);
            }
        }
    }

    private static InvalidDataException Damaged() => new("The FLAC data is damaged.");
}
