// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Touki.Buffers;

namespace Retrocore.Media.Chd;

/// <summary>
///  Decompresses LZMA data that has neither a header nor an end, as a CHD has it.
/// </summary>
/// <remarks>
///  <para>
///   From Igor Pavlov's <i>LZMA specification</i> (2015), whose names these are. A CHD always has 3 bits of the byte
///   before as a literal's context, none of the position, and 2 of the position as a match's. The hunk is the
///   dictionary, as nothing before it is ever copied.
///  </para>
/// </remarks>
internal ref struct ChdLzma
{
    private const int LiteralContextBits = 3;
    private const int PositionMask = (1 << 2) - 1;
    private const int States = 12;
    private const int MostPositionStates = 16;
    private const int LiteralSize = 0x300;
    private const ushort EvenProbability = 1 << 10;

    // Where each of the probabilities is in the one array.
    private const int IsMatch = 0;
    private const int IsRep = IsMatch + (States * MostPositionStates);
    private const int IsRepG0 = IsRep + States;
    private const int IsRepG1 = IsRepG0 + States;
    private const int IsRepG2 = IsRepG1 + States;
    private const int IsRep0Long = IsRepG2 + States;
    private const int PositionSlots = IsRep0Long + (States * MostPositionStates);
    private const int Positions = PositionSlots + (4 * 64);
    private const int Align = Positions + 1 + 128 - 14;
    private const int MatchLengths = Align + 16;
    private const int RepLengths = MatchLengths + LengthSize;
    private const int Literals = RepLengths + LengthSize;
    private const int Probabilities = Literals + (LiteralSize << LiteralContextBits);

    // The two choices, then the low, middle and high lengths.
    private const int LengthSize = 2 + (8 * MostPositionStates * 2) + 256;

    private readonly ReadOnlySpan<byte> _source;
    private readonly Span<ushort> _probabilities;
    private int _next;
    private uint _range = uint.MaxValue;
    private uint _code;

    private ChdLzma(ReadOnlySpan<byte> source, Span<ushort> probabilities)
    {
        _source = source;
        _probabilities = probabilities;
        _probabilities.Fill(EvenProbability);
        if (NextByte() != 0) { throw Damaged(); }
        for (int index = 0; index < 4; index++) { _code = (_code << 8) | NextByte(); }
    }

    /// <summary>
    ///  Decompresses a hunk.
    /// </summary>
    /// <param name="source">The compressed bytes.</param>
    /// <param name="hunk">Where the hunk goes.</param>
    /// <exception cref="InvalidDataException">The bytes are damaged.</exception>
    internal static void Decompress(ReadOnlySpan<byte> source, Span<byte> hunk)
    {
        using BufferScope<ushort> probabilities = new(Probabilities);
        new ChdLzma(source, probabilities[..Probabilities]).Decode(hunk);
    }

    private void Decode(Span<byte> hunk)
    {
        int state = 0;
        uint rep0 = 0, rep1 = 0, rep2 = 0, rep3 = 0;
        for (int at = 0; at < hunk.Length;)
        {
            int positionState = at & PositionMask;
            int place = (state * MostPositionStates) + positionState;
            if (!Bit(IsMatch + place))
            {
                hunk[at] = Literal(at == 0 ? (byte)0 : hunk[at - 1], state >= 7 ? hunk[at - (int)rep0 - 1] : -1);
                at++;
                state = state < 4 ? 0 : state < 10 ? state - 3 : state - 6;
                continue;
            }

            int length;
            if (!Bit(IsRep + state))
            {
                (rep3, rep2, rep1) = (rep2, rep1, rep0);
                length = Length(MatchLengths, positionState);
                state = state < 7 ? 7 : 10;
                rep0 = Distance(length);
            }
            else
            {
                if (!Bit(IsRepG0 + state))
                {
                    if (!Bit(IsRep0Long + place))
                    {
                        if (rep0 >= at) { throw Damaged(); }
                        hunk[at] = hunk[at - (int)rep0 - 1];
                        at++;
                        state = state < 7 ? 9 : 11;
                        continue;
                    }
                }
                else if (!Bit(IsRepG1 + state)) { (rep0, rep1) = (rep1, rep0); }
                else if (!Bit(IsRepG2 + state)) { (rep0, rep1, rep2) = (rep2, rep0, rep1); }
                else { (rep0, rep1, rep2, rep3) = (rep3, rep0, rep1, rep2); }

                length = Length(RepLengths, positionState);
                state = state < 7 ? 8 : 11;
            }

            length += 2;
            if (rep0 >= at || length > hunk.Length - at) { throw Damaged(); }

            // What is copied can overlap what it makes, so it goes a byte at a time.
            for (int from = at - (int)rep0 - 1; length > 0; length--) { hunk[at++] = hunk[from++]; }
        }
    }

    // A byte, whose context is the one before, and after a match the one that the last match would have gone on with.
    private byte Literal(byte before, int matched)
    {
        int table = Literals + (LiteralSize * (before >> (8 - LiteralContextBits)));
        int symbol = 1;
        while (matched >= 0 && symbol < 0x100)
        {
            int expected = (matched >> 7) & 1;
            matched = (matched << 1) & 0xFF;
            int bit = Bit(table + ((1 + expected) << 8) + symbol) ? 1 : 0;
            symbol = (symbol << 1) | bit;
            if (bit != expected) { break; }
        }

        while (symbol < 0x100) { symbol = (symbol << 1) | (Bit(table + symbol) ? 1 : 0); }
        return (byte)symbol;
    }

    private int Length(int table, int positionState)
    {
        const int Low = 2, Middle = Low + (8 * MostPositionStates), High = Middle + (8 * MostPositionStates);
        if (!Bit(table)) { return Tree(table + Low + (8 * positionState), 3); }
        if (!Bit(table + 1)) { return 8 + Tree(table + Middle + (8 * positionState), 3); }
        return 16 + Tree(table + High, 8);
    }

    private uint Distance(int length)
    {
        int slot = Tree(PositionSlots + (64 * Math.Min(length, 3)), 6);
        if (slot < 4) { return (uint)slot; }
        int direct = (slot >> 1) - 1;
        uint distance = (uint)(2 | (slot & 1)) << direct;
        if (slot < 14) { return distance + ReverseTree(Positions + (int)distance - slot, direct); }
        distance += DirectBits(direct - 4) << 4;
        return distance + ReverseTree(Align, 4);
    }

    private int Tree(int table, int bits)
    {
        int symbol = 1;
        for (int index = 0; index < bits; index++) { symbol = (symbol << 1) | (Bit(table + symbol) ? 1 : 0); }
        return symbol - (1 << bits);
    }

    // A number of the low bit first.
    private uint ReverseTree(int table, int bits)
    {
        int symbol = 1;
        uint value = 0;
        for (int index = 0; index < bits; index++)
        {
            uint bit = Bit(table + symbol) ? 1u : 0;
            symbol = (symbol << 1) | (int)bit;
            value |= bit << index;
        }

        return value;
    }

    private bool Bit(int place)
    {
        ref ushort probability = ref _probabilities[place];
        uint bound = (_range >> 11) * probability;
        bool bit = _code >= bound;
        if (bit)
        {
            probability -= (ushort)(probability >> 5);
            _code -= bound;
            _range -= bound;
        }
        else
        {
            probability += (ushort)(((1 << 11) - probability) >> 5);
            _range = bound;
        }

        Normalize();
        return bit;
    }

    private uint DirectBits(int count)
    {
        uint value = 0;
        for (; count > 0; count--)
        {
            _range >>= 1;
            uint bit = _code >= _range ? 1u : 0;
            _code -= _range * bit;
            Normalize();
            value = (value << 1) | bit;
        }

        return value;
    }

    private void Normalize()
    {
        if (_range >= 1 << 24) { return; }
        _range <<= 8;
        _code = (_code << 8) | NextByte();
    }

    private byte NextByte() => _next < _source.Length ? _source[_next++] : throw Damaged();

    private static InvalidDataException Damaged() => new("The LZMA data is damaged.");
}
