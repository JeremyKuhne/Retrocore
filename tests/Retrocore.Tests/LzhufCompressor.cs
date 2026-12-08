// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  LZHUF's compressor, ported from LZHUF.C (written by Haruyasu Yoshizaki in 1988, with its comments translated by
///  Haruhiko Okumura and Kenji Rikitake) as Teledisk 2 packs an image, so the tests can build compressed images for <see cref="TelediskLzhuf"/> to expand.
/// </summary>
/// <remarks>
///  <para>
///   It finds matches with LZHUF.C's binary trees, a tree for each first byte, and codes each symbol by the path from
///   its leaf to the root of its own copy of the adaptive Huffman tree; it writes no length before the stream, as
///   Teledisk does not.
///  </para>
/// </remarks>
/// <param name="input">The bytes to pack.</param>
internal sealed class LzhufCompressor(byte[] input)
{
    private const int N = TelediskLzhuf.WindowSize;
    private const int F = TelediskLzhuf.LongestMatch;
    private const int Threshold = TelediskLzhuf.Threshold;
    private const int Nil = N;
    private const int Leaves = TelediskLzhuf.Symbols;
    private const int T = TelediskLzhuf.Nodes;
    private const int R = TelediskLzhuf.Root;

    private readonly byte[] _input = input;
    private readonly byte[] _text = new byte[N + F - 1];
    private readonly int[] _left = new int[N + 1];
    private readonly int[] _right = new int[N + 257];
    private readonly int[] _up = new int[N + 1];
    private int _matchPosition;
    private int _matchLength;

    private readonly ushort[] _frequency = new ushort[T + 1];
    private readonly int[] _parent = new int[T + Leaves];
    private readonly int[] _child = new int[T];

    private readonly List<byte> _output = [];
    private uint _bits;
    private int _bitCount;

    /// <summary>
    ///  Gets how many symbols the stream codes, bytes and matches.
    /// </summary>
    public int Symbols { get; private set; }

    /// <summary>
    ///  Packs the input.
    /// </summary>
    /// <returns>The stream.</returns>
    public byte[] Compress()
    {
        if (_input.Length == 0) { return []; }
        StartTree();
        for (int node = N + 1; node <= N + 256; node++) { _right[node] = Nil; }
        for (int node = 0; node < N; node++) { _up[node] = Nil; }

        int read = 0;
        int s = 0;
        int r = N - F;
        _text.AsSpan(0, r).Fill((byte)' ');
        int length = 0;
        for (; length < F && read < _input.Length; length++) { _text[r + length] = _input[read++]; }
        for (int back = 1; back <= F; back++) { Insert(r - back); }
        Insert(r);
        do
        {
            if (_matchLength > length) { _matchLength = length; }
            if (_matchLength <= Threshold)
            {
                _matchLength = 1;
                EncodeSymbol(_text[r]);
            }
            else
            {
                EncodeSymbol(255 - Threshold + _matchLength);
                EncodePosition(_matchPosition);
            }

            int last = _matchLength;
            int taken = 0;
            for (; taken < last && read < _input.Length; taken++)
            {
                byte value = _input[read++];
                Delete(s);
                _text[s] = value;
                if (s < F - 1) { _text[s + N] = value; }
                s = (s + 1) & (N - 1);
                r = (r + 1) & (N - 1);
                Insert(r);
            }

            while (taken++ < last)
            {
                Delete(s);
                s = (s + 1) & (N - 1);
                r = (r + 1) & (N - 1);
                if (--length != 0) { Insert(r); }
            }
        }
        while (length > 0);

        if (_bitCount != 0) { _output.Add((byte)(_bits >> 8)); }
        return [.. _output];
    }

    // Adds the string at r to its first byte's tree, finding the longest match, the nearest of the longest.
    private void Insert(int r)
    {
        int compare = 1;
        int p = N + 1 + _text[r];
        _right[r] = _left[r] = Nil;
        _matchLength = 0;
        while (true)
        {
            if (compare >= 0)
            {
                if (_right[p] != Nil) { p = _right[p]; }
                else
                {
                    _right[p] = r;
                    _up[r] = p;
                    return;
                }
            }
            else if (_left[p] != Nil)
            {
                p = _left[p];
            }
            else
            {
                _left[p] = r;
                _up[r] = p;
                return;
            }

            int i = 1;
            for (; i < F; i++)
            {
                if ((compare = _text[r + i] - _text[p + i]) != 0) { break; }
            }

            if (i > Threshold)
            {
                if (i > _matchLength)
                {
                    _matchPosition = ((r - p) & (N - 1)) - 1;
                    if ((_matchLength = i) >= F) { break; }
                }

                if (i == _matchLength)
                {
                    int position = ((r - p) & (N - 1)) - 1;
                    if (position < _matchPosition) { _matchPosition = position; }
                }
            }
        }

        // A match of the longest length: r takes p's place.
        _up[r] = _up[p];
        _left[r] = _left[p];
        _right[r] = _right[p];
        _up[_left[p]] = r;
        _up[_right[p]] = r;
        if (_right[_up[p]] == p) { _right[_up[p]] = r; }
        else { _left[_up[p]] = r; }
        _up[p] = Nil;
    }

    private void Delete(int p)
    {
        if (_up[p] == Nil) { return; }
        int q;
        if (_right[p] == Nil) { q = _left[p]; }
        else if (_left[p] == Nil) { q = _right[p]; }
        else
        {
            q = _left[p];
            if (_right[q] != Nil)
            {
                do
                {
                    q = _right[q];
                }
                while (_right[q] != Nil);

                _right[_up[q]] = _left[q];
                _up[_left[q]] = _up[q];
                _left[q] = _left[p];
                _up[_left[p]] = q;
            }

            _right[q] = _right[p];
            _up[_right[p]] = q;
        }

        _up[q] = _up[p];
        if (_right[_up[p]] == p) { _right[_up[p]] = q; }
        else { _left[_up[p]] = q; }
        _up[p] = Nil;
    }

    // Writes the top length bits of a 16-bit code.
    private void Put(int length, uint code)
    {
        _bits |= code >> _bitCount;
        _bitCount += length;
        if (_bitCount < 8) { return; }
        _output.Add((byte)(_bits >> 8));
        _bitCount -= 8;
        if (_bitCount >= 8)
        {
            _output.Add((byte)_bits);
            _bitCount -= 8;
            _bits = (code << (length - _bitCount)) & 0xFFFF;
        }
        else
        {
            _bits = (_bits << 8) & 0xFFFF;
        }
    }

    // A symbol's code: the path from its leaf up to the root, an odd node a 1.
    private void EncodeSymbol(int symbol)
    {
        uint code = 0;
        int length = 0;
        int node = _parent[symbol + T];
        do
        {
            code >>= 1;
            if ((node & 1) != 0) { code += 0x8000; }
            length++;
        }
        while ((node = _parent[node]) != R);

        Put(length, code);
        Count(symbol);
        Symbols++;
    }

    private void EncodePosition(int position)
    {
        (int length, byte bits) = TelediskLzhuf.UpperCode(position >> 6);
        Put(length, (uint)bits << 8);
        Put(6, (uint)(position & 0x3F) << 10);
    }

    private void StartTree()
    {
        for (int leaf = 0; leaf < Leaves; leaf++)
        {
            _frequency[leaf] = 1;
            _child[leaf] = leaf + T;
            _parent[leaf + T] = leaf;
        }

        for (int pair = 0, node = Leaves; node <= R; pair += 2, node++)
        {
            _frequency[node] = (ushort)(_frequency[pair] + _frequency[pair + 1]);
            _child[node] = pair;
            _parent[pair] = _parent[pair + 1] = node;
        }

        _frequency[T] = 0xFFFF;
        _parent[R] = 0;
    }

    private void Rebuild()
    {
        int kept = 0;
        for (int node = 0; node < T; node++)
        {
            if (_child[node] >= T)
            {
                _frequency[kept] = (ushort)((_frequency[node] + 1) / 2);
                _child[kept] = _child[node];
                kept++;
            }
        }

        for (int pair = 0, node = Leaves; node < T; pair += 2, node++)
        {
            ushort sum = (ushort)(_frequency[pair] + _frequency[pair + 1]);
            _frequency[node] = sum;
            int at = node - 1;
            while (sum < _frequency[at]) { at--; }
            at++;
            Array.Copy(_frequency, at, _frequency, at + 1, node - at);
            _frequency[at] = sum;
            Array.Copy(_child, at, _child, at + 1, node - at);
            _child[at] = pair;
        }

        for (int node = 0; node < T; node++)
        {
            int child = _child[node];
            if (child >= T) { _parent[child] = node; }
            else { _parent[child] = _parent[child + 1] = node; }
        }
    }

    private void Count(int symbol)
    {
        if (_frequency[R] == TelediskLzhuf.MostFrequent) { Rebuild(); }
        int node = _parent[symbol + T];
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
                _parent[child] = other;
                if (child < T) { _parent[child + 1] = other; }
                int otherChild = _child[other];
                _child[other] = child;
                _parent[otherChild] = node;
                if (otherChild < T) { _parent[otherChild + 1] = node; }
                _child[node] = otherChild;
                node = other;
            }

            node = _parent[node];
        }
        while (node != 0);
    }
}
