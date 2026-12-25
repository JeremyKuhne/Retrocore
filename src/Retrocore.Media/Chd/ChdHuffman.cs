// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Chd;

/// <summary>
///  A CHD's Huffman codes: those of its map, and those of the bytes of a hunk with <c>huff</c> compression.
/// </summary>
/// <remarks>
///  <para>
///   A code is known by its length alone. The longest codes start from 0, and each shorter length follows on, so a code
///   is found by reading a bit more until it is one of its length's.
///  </para>
///  <para>
///   No document describes this. The order of the codes and the two ways their lengths are kept are as MAME's
///   <c>huffman.cpp</c> has them (BSD-3-Clause, copyright Aaron Giles); see THIRD-PARTY-NOTICES.
///  </para>
/// </remarks>
internal sealed class ChdHuffman
{
    private const int Longest = 16;

    // The codes that the lengths of a tree are themselves in.
    private const int SmallCodes = 24;

    private readonly int[] _starts = new int[Longest + 1];
    private readonly int[] _counts = new int[Longest + 1];
    private readonly int[] _firsts = new int[Longest + 1];
    private readonly byte[] _symbols;

    private ChdHuffman(ReadOnlySpan<byte> lengths)
    {
        _symbols = new byte[lengths.Length];
        foreach (byte length in lengths)
        {
            if (length > Longest) { throw Damaged(); }
            if (length != 0) { _counts[length]++; }
        }

        int start = 0;
        for (int length = Longest; length > 0; length--)
        {
            _starts[length] = start;
            int end = start + _counts[length];
            if ((length > 1 && (end & 1) != 0) || end > 1 << length) { throw Damaged(); }
            start = end >> 1;
        }

        int next = 0;
        for (int length = 1; length <= Longest; length++)
        {
            _firsts[length] = next;
            for (int symbol = 0; symbol < lengths.Length; symbol++)
            {
                if (lengths[symbol] == length) { _symbols[next++] = (byte)symbol; }
            }
        }
    }

    /// <summary>
    ///  Reads the codes of a map: a length of four bits for each, in which 1 starts a run.
    /// </summary>
    /// <param name="bits">The bits.</param>
    /// <param name="codes">How many codes there are.</param>
    /// <returns>The codes.</returns>
    /// <exception cref="InvalidDataException">They are not codes.</exception>
    internal static ChdHuffman ReadRuns(ref ChdBits bits, int codes)
    {
        const int Size = 4;
        byte[] lengths = new byte[codes];
        for (int code = 0; code < codes;)
        {
            byte length = (byte)bits.Read(Size);
            int count = 1;
            if (length == 1)
            {
                // A 1 again is a length of 1. Any other is a length and how often it comes, less 3.
                length = (byte)bits.Read(Size);
                if (length != 1) { count = (int)bits.Read(Size) + 3; }
            }

            if (count > codes - code) { throw Damaged(); }
            lengths.AsSpan(code, count).Fill(length);
            code += count;
        }

        return new(lengths);
    }

    /// <summary>
    ///  Reads the codes of a hunk's bytes, whose lengths are in Huffman codes of their own.
    /// </summary>
    /// <param name="bits">The bits.</param>
    /// <param name="codes">How many codes there are.</param>
    /// <returns>The codes.</returns>
    /// <exception cref="InvalidDataException">They are not codes.</exception>
    internal static ChdHuffman ReadCoded(ref ChdBits bits, int codes)
    {
        const int None = 7;
        byte[] small = new byte[SmallCodes];
        small[0] = (byte)bits.Read(3);
        for (int index = (int)bits.Read(3) + 1; index < SmallCodes; index++)
        {
            byte length = (byte)bits.Read(3);
            if (length == None) { break; }
            small[index] = length;
        }

        // Code 0 is a run of the length before, and any other is a length plus 1.
        ChdHuffman coded = new(small);
        int longRun = int.Log2(codes - 9) + 1;
        byte[] lengths = new byte[codes];
        byte last = 0;
        for (int code = 0; code < codes;)
        {
            int count = 1;
            int value = coded.Next(ref bits);
            if (value != 0) { last = (byte)(value - 1); }
            else
            {
                count = (int)bits.Read(3) + 2;
                if (count == 9) { count += (int)bits.Read(longRun); }
                count = Math.Min(count, codes - code);
            }

            lengths.AsSpan(code, count).Fill(last);
            code += count;
        }

        return new(lengths);
    }

    /// <summary>
    ///  Decompresses a hunk: its codes, and then one for each byte.
    /// </summary>
    /// <param name="source">The compressed bytes.</param>
    /// <param name="hunk">Where the hunk goes.</param>
    /// <exception cref="InvalidDataException">The bytes are damaged.</exception>
    internal static void Decompress(ReadOnlySpan<byte> source, Span<byte> hunk)
    {
        ChdBits bits = new(source);
        ChdHuffman codes = ReadCoded(ref bits, 256);
        for (int index = 0; index < hunk.Length; index++) { hunk[index] = codes.Next(ref bits); }
        if (bits.IsPastEnd) { throw Damaged(); }
    }

    /// <summary>
    ///  Reads a code.
    /// </summary>
    /// <param name="bits">The bits.</param>
    /// <returns>What it stands for.</returns>
    /// <exception cref="InvalidDataException">It is none of the codes.</exception>
    internal byte Next(ref ChdBits bits)
    {
        int code = 0;
        for (int length = 1; length <= Longest; length++)
        {
            code = (code << 1) | (int)bits.Bit();
            int index = code - _starts[length];
            if (index >= 0 && index < _counts[length]) { return _symbols[_firsts[length] + index]; }
        }

        throw Damaged();
    }

    private static InvalidDataException Damaged() => new("The Huffman codes are damaged.");
}
