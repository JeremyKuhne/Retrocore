// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Teledisk's "advanced compression": Haruhiko Okumura's LZSS with Haruyasu Yoshizaki's adaptive Huffman coding,
///  LZHUF, which packs everything of a Teledisk 2.x image after its 12-byte header.
/// </summary>
/// <remarks>
///  <para>
///   A 4096-byte window, its first 4036 bytes starting as spaces and the first byte written at 4036, and matches of 3
///   to 60 bytes. Each symbol is coded by a Huffman tree whose 314 leaves (256 bytes and 58 match lengths) all start with a count of 1;
///   after a symbol is decoded its count goes up and the tree is reordered, and when the root's count reaches $8000
///   every count is halved and the tree rebuilt. A match's distance back, less one, is 12 bits: the upper 6 by a fixed
///   code of 3 to 8 bits, then the lower 6 as they are. Bits are read from each byte's top bit down.
///  </para>
///  <para>
///   This follows LZHUF.C, written by Haruyasu Yoshizaki in 1988, with its comments translated by Haruhiko Okumura
///   and Kenji Rikitake, which Teledisk used and MAME's <c>td0_dsk.cpp</c> carries. The stream has no length: it ends with the input, and the bits that pad its last byte may decode to a
///   few bytes more, which follow the image's end of tracks and so are never read.
///  </para>
/// </remarks>
internal sealed class TelediskLzhuf
{
    /// <summary>
    ///  The window's size.
    /// </summary>
    internal const int WindowSize = 4096;

    /// <summary>
    ///  The longest match.
    /// </summary>
    internal const int LongestMatch = 60;

    /// <summary>
    ///  A match is longer than this: symbol 256 is a match of 3 bytes.
    /// </summary>
    internal const int Threshold = 2;

    /// <summary>
    ///  The symbols: 256 bytes and a symbol for each match length.
    /// </summary>
    internal const int Symbols = 256 - Threshold + LongestMatch;

    /// <summary>
    ///  The tree's nodes, leaves included.
    /// </summary>
    internal const int Nodes = (Symbols * 2) - 1;

    /// <summary>
    ///  The root's node.
    /// </summary>
    internal const int Root = Nodes - 1;

    /// <summary>
    ///  The root's count at which the counts are halved.
    /// </summary>
    internal const int MostFrequent = 0x8000;

    /// <summary>
    ///  The most a stream may expand to, well beyond any floppy disk's image, which stops a damaged stream early.
    /// </summary>
    internal const int LargestOutput = 16 * 1024 * 1024;

    // How many of the 64 upper distance codes there are of each length, 3 to 8 bits, the shorter for the nearer.
    private static ReadOnlySpan<byte> CodesOfLength => [0, 0, 0, 1, 3, 8, 12, 24, 16];

    // For each byte, as an upper distance code's bits followed by others: the code and its length (LZHUF.C's d_code
    // and d_len).
    private static readonly byte[] s_upperCode = new byte[256];
    private static readonly byte[] s_upperLength = new byte[256];

    private readonly ushort[] _frequency = new ushort[Nodes + 1];
    private readonly short[] _parent = new short[Nodes + Symbols];
    private readonly short[] _child = new short[Nodes];

    private readonly byte[] _input;
    private int _inputIndex;
    private ushort _bits;
    private int _bitCount;

    static TelediskLzhuf()
    {
        int code = 0;
        int index = 0;
        for (int length = 3; length <= 8; length++)
        {
            for (int count = 0; count < CodesOfLength[length]; count++, code++)
            {
                for (int slot = 0; slot < 1 << (8 - length); slot++, index++)
                {
                    s_upperCode[index] = (byte)code;
                    s_upperLength[index] = (byte)length;
                }
            }
        }
    }

    private TelediskLzhuf(ReadOnlySpan<byte> input)
    {
        _input = input.ToArray();
        StartTree();
    }

    /// <summary>
    ///  Gets an upper distance code's length and bits, for a test's compressor (LZHUF.C's p_len and p_code).
    /// </summary>
    /// <param name="upper">The distance's upper 6 bits.</param>
    /// <returns>The code's length in bits and its bits, at the top of a byte.</returns>
    internal static (int Length, byte Bits) UpperCode(int upper)
    {
        int index = Array.IndexOf(s_upperCode, (byte)upper);
        return (s_upperLength[index], (byte)index);
    }

    /// <summary>
    ///  Expands a stream.
    /// </summary>
    /// <param name="input">The compressed bytes.</param>
    /// <param name="largest">The most they may expand to, <see cref="LargestOutput"/> but for a test.</param>
    /// <returns>The bytes they expand to, with any the last byte's padding decodes to.</returns>
    /// <exception cref="InvalidDataException">They expand to more than the most they may.</exception>
    internal static byte[] Expand(ReadOnlySpan<byte> input, int largest = LargestOutput) =>
        new TelediskLzhuf(input).Expand(largest);

    private byte[] Expand(int largest)
    {
        byte[] window = new byte[WindowSize];
        window.AsSpan(0, WindowSize - LongestMatch).Fill((byte)' ');
        int next = WindowSize - LongestMatch;
        List<byte> output = [with(Math.Min(_input.Length, largest / 4) * 4)];
        while (DecodeSymbol() is int symbol and >= 0)
        {
            if (symbol < 256)
            {
                Add(output, (byte)symbol, largest);
                window[next] = (byte)symbol;
                next = (next + 1) & (WindowSize - 1);
                continue;
            }

            int distance = DecodeDistance();
            if (distance < 0) { break; }
            int from = (next - distance - 1) & (WindowSize - 1);
            for (int count = symbol - 255 + Threshold; count > 0; count--)
            {
                byte value = window[from];
                from = (from + 1) & (WindowSize - 1);
                Add(output, value, largest);
                window[next] = value;
                next = (next + 1) & (WindowSize - 1);
            }
        }

        return [.. output];

        static void Add(List<byte> output, byte value, int largest)
        {
            if (output.Count == largest)
            {
                throw new InvalidDataException("The Teledisk image expands to more than any floppy disk holds.");
            }

            output.Add(value);
        }
    }

    // Fills the bit buffer to more than 8 bits while input remains; false when fewer than needed are left.
    private bool Fill(int needed)
    {
        while (_bitCount <= 8)
        {
            if (_inputIndex == _input.Length) { return _bitCount >= needed; }
            _bits |= (ushort)(_input[_inputIndex++] << (8 - _bitCount));
            _bitCount += 8;
        }

        return true;
    }

    private int Bit()
    {
        if (!Fill(1)) { return -1; }
        int bit = _bits >> 15;
        _bits <<= 1;
        _bitCount--;
        return bit;
    }

    private int Byte()
    {
        if (!Fill(8)) { return -1; }
        int value = _bits >> 8;
        _bits <<= 8;
        _bitCount -= 8;
        return value;
    }

    // Every leaf counts 1, and each node above sums a pair, in order.
    private void StartTree()
    {
        for (int leaf = 0; leaf < Symbols; leaf++)
        {
            _frequency[leaf] = 1;
            _child[leaf] = (short)(leaf + Nodes);
            _parent[leaf + Nodes] = (short)leaf;
        }

        for (int pair = 0, node = Symbols; node <= Root; pair += 2, node++)
        {
            _frequency[node] = (ushort)(_frequency[pair] + _frequency[pair + 1]);
            _child[node] = (short)pair;
            _parent[pair] = _parent[pair + 1] = (short)node;
        }

        _frequency[Nodes] = 0xFFFF;
        _parent[Root] = 0;
    }

    // Halves the leaves' counts and builds the tree again.
    private void Rebuild()
    {
        int kept = 0;
        for (int node = 0; node < Nodes; node++)
        {
            if (_child[node] >= Nodes)
            {
                _frequency[kept] = (ushort)((_frequency[node] + 1) / 2);
                _child[kept] = _child[node];
                kept++;
            }
        }

        for (int pair = 0, node = Symbols; node < Nodes; pair += 2, node++)
        {
            ushort sum = (ushort)(_frequency[pair] + _frequency[pair + 1]);
            _frequency[node] = sum;
            int at = node - 1;
            while (sum < _frequency[at]) { at--; }
            at++;
            Array.Copy(_frequency, at, _frequency, at + 1, node - at);
            _frequency[at] = sum;
            Array.Copy(_child, at, _child, at + 1, node - at);
            _child[at] = (short)pair;
        }

        for (int node = 0; node < Nodes; node++)
        {
            int child = _child[node];
            if (child >= Nodes) { _parent[child] = (short)node; }
            else { _parent[child] = _parent[child + 1] = (short)node; }
        }
    }

    // Counts a symbol, from its leaf to the root, swapping nodes to keep the counts in order.
    private void Count(int symbol)
    {
        if (_frequency[Root] == MostFrequent) { Rebuild(); }
        int node = _parent[symbol + Nodes];
        do
        {
            int count = ++_frequency[node];
            int other = node + 1;
            if (count > _frequency[other])
            {
                while (count > _frequency[++other]) { }
                other--;
                _frequency[node] = _frequency[other];
                _frequency[other] = (ushort)count;

                int child = _child[node];
                _parent[child] = (short)other;
                if (child < Nodes) { _parent[child + 1] = (short)other; }

                int otherChild = _child[other];
                _child[other] = (short)child;
                _parent[otherChild] = (short)node;
                if (otherChild < Nodes) { _parent[otherChild + 1] = (short)node; }
                _child[node] = (short)otherChild;
                node = other;
            }

            node = _parent[node];
        }
        while (node != 0);
    }

    // A symbol from the root down, a bit choosing each node's first or second child; -1 when the input ends.
    private int DecodeSymbol()
    {
        int node = _child[Root];
        while (node < Nodes)
        {
            int bit = Bit();
            if (bit < 0) { return -1; }
            node = _child[node + bit];
        }

        int symbol = node - Nodes;
        Count(symbol);
        return symbol;
    }

    // A match's distance back less one: a byte whose top bits are the upper 6 bits' code, then the rest of the lower
    // 6 bits; -1 when the input ends.
    private int DecodeDistance()
    {
        int value = Byte();
        if (value < 0) { return -1; }
        int upper = s_upperCode[value] << 6;
        for (int more = s_upperLength[value] - 2; more > 0; more--)
        {
            int bit = Bit();
            if (bit < 0) { return -1; }
            value = (value << 1) | bit;
        }

        return upper | (value & 0x3F);
    }
}