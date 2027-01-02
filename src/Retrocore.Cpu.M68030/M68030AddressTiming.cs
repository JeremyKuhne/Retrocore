// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The head, tail and instruction-cache case clocks of every addressing mode, from the tables of MC68030UM 11.6.1 to
///  11.6.6 and 11.7.1.
/// </summary>
/// <remarks>
///  <para>
///   An entry is the head in bits 0-7, the tail in bits 8-15 and the clocks in bits 16-23. Bit 24 is set where the
///   table has "+op head", so that the operation's head counts as part of the address's.
///  </para>
///  <para>
///   A column has the modes in the order of the constants here. The long addresses start at <see cref="Full"/>: first
///   the five for a word displacement with An or the PC, which the tables have on lines of their own, then four for
///   each size of base displacement, none, a word and a long. The four are an address without memory indirection, and
///   one with it and no outer displacement, a word one and a long one. An index changes the clocks of only one of
///   them, which is the second of the first five.
///  </para>
/// </remarks>
internal static class M68030AddressTiming
{
    /// <summary>
    ///  A register: Dn or An.
    /// </summary>
    public const int Register = 0;

    /// <summary>
    ///  An address in An.
    /// </summary>
    public const int Indirect = 1;

    /// <summary>
    ///  An address in An, incremented after use.
    /// </summary>
    public const int Postincrement = 2;

    /// <summary>
    ///  An address in An, decremented before use.
    /// </summary>
    public const int Predecrement = 3;

    /// <summary>
    ///  A word displacement from An or the PC.
    /// </summary>
    public const int Displacement = 4;

    /// <summary>
    ///  A word address.
    /// </summary>
    public const int AbsoluteWord = 5;

    /// <summary>
    ///  A long address.
    /// </summary>
    public const int AbsoluteLong = 6;

    /// <summary>
    ///  A brief extension word.
    /// </summary>
    public const int Brief = 7;

    /// <summary>
    ///  A byte or word of immediate data.
    /// </summary>
    public const int ImmediateWord = 8;

    /// <summary>
    ///  A long of immediate data.
    /// </summary>
    public const int ImmediateLong = 9;

    /// <summary>
    ///  The first address with a full extension word.
    /// </summary>
    public const int Full = 10;

    /// <summary>
    ///  The first address whose base displacement and register have no line of their own.
    /// </summary>
    public const int FullBase = Full + 5;

    /// <summary>
    ///  The entries in a column.
    /// </summary>
    public const int Modes = FullBase + 12;

    /// <summary>
    ///  The column for reading an operand (11.6.1).
    /// </summary>
    public const int Fetch = 0;

    /// <summary>
    ///  The column for a word of immediate data, or a second word, and reading an operand (11.6.2).
    /// </summary>
    public const int FetchWord = Modes;

    /// <summary>
    ///  The column for a long of immediate data and reading an operand (11.6.2).
    /// </summary>
    public const int FetchLong = Modes * 2;

    /// <summary>
    ///  The column for working an address out (11.6.3).
    /// </summary>
    public const int Calculate = Modes * 3;

    /// <summary>
    ///  The column for a second word and working an address out (11.6.4).
    /// </summary>
    public const int CalculateWord = Modes * 4;

    /// <summary>
    ///  The column for the address of a jump (11.6.5).
    /// </summary>
    public const int Jump = Modes * 5;

    /// <summary>
    ///  The column for <c>MOVE</c> to memory, its write included (11.6.6).
    /// </summary>
    public const int Move = Modes * 6;

    /// <summary>
    ///  The column for the address of an instruction of the memory management unit (11.7.1).
    /// </summary>
    public const int Translate = Modes * 7;

    /// <summary>
    ///  The columns, one after the other.
    /// </summary>
    public static readonly int[] Clocks =
    [
        // Fetch.
        T(0, 0, 0), T(1, 1, 3), T(0, 1, 3), T(2, 2, 4), T(2, 2, 4), T(2, 2, 4), T(1, 0, 4), T(4, 2, 6),
        T(2, 0, 2), T(4, 0, 4),
        T(2, 0, 6), T(4, 0, 6), T(2, 0, 10), T(2, 0, 12), T(2, 0, 12),
        T(4, 0, 6), T(4, 0, 10), T(4, 0, 12), T(4, 0, 12),
        T(4, 0, 8), T(4, 0, 12), T(4, 0, 14), T(4, 0, 14),
        T(4, 0, 12), T(4, 0, 16), T(4, 0, 18), T(4, 0, 18),

        // FetchWord. The manual has no line for a word and a word of immediate data, which nothing uses.
        H(2), T(1, 1, 3), T(2, 1, 5), T(2, 2, 4), T(2, 0, 4), T(4, 2, 6), T(3, 0, 6), T(6, 2, 8),
        H(4), H(6),
        T(4, 0, 8), T(6, 0, 8), T(4, 0, 12), T(4, 0, 14), T(4, 0, 14),
        T(6, 0, 8), T(6, 0, 12), T(6, 0, 14), T(6, 0, 14),
        T(6, 0, 10), T(6, 0, 14), T(6, 0, 16), T(6, 0, 16),
        T(10, 0, 14), T(6, 0, 18), T(6, 0, 20), T(6, 0, 20),

        // FetchLong.
        H(4), T(1, 0, 4), T(4, 1, 7), T(2, 0, 4), T(4, 0, 6), T(6, 2, 8), T(5, 0, 8), T(8, 2, 10),
        H(6), H(8),
        T(6, 0, 10), T(8, 0, 10), T(6, 0, 14), T(6, 0, 16), T(6, 0, 16),
        T(8, 0, 10), T(8, 0, 14), T(8, 0, 16), T(8, 0, 16),
        T(8, 0, 12), T(8, 0, 16), T(8, 0, 18), T(8, 0, 18),
        T(12, 0, 16), T(8, 0, 20), T(8, 0, 22), T(8, 0, 22),

        // Calculate.
        T(0, 0, 0), H(2), T(0, 0, 2), H(2), H(2), H(2), H(4), H(4),
        T(0, 0, 0), T(0, 0, 0),
        T(2, 0, 6), H(6), T(2, 0, 10), T(2, 0, 12), T(2, 0, 12),
        H(6), T(4, 0, 10), T(4, 0, 12), T(4, 0, 12),
        T(4, 0, 8), T(4, 0, 12), T(4, 0, 14), T(4, 0, 14),
        T(4, 0, 12), T(4, 0, 16), T(4, 0, 18), T(4, 0, 18),

        // CalculateWord.
        H(2), H(2), T(2, 0, 4), H(2), H(4), H(4), H(6), H(6),
        T(0, 0, 0), T(0, 0, 0),
        T(4, 0, 8), H(8), T(4, 0, 12), T(4, 0, 14), T(4, 0, 14),
        H(8), T(6, 0, 12), T(6, 0, 14), T(6, 0, 14),
        T(6, 0, 10), T(6, 0, 14), T(6, 0, 16), T(6, 0, 16),
        T(6, 0, 14), T(6, 0, 18), T(6, 0, 20), T(6, 0, 20),

        // Jump.
        T(0, 0, 0), H(2), T(0, 0, 0), T(0, 0, 0), H(4), H(2), H(2), H(6),
        T(0, 0, 0), T(0, 0, 0),
        T(2, 0, 6), H(6), T(2, 0, 10), T(2, 0, 12), T(2, 0, 12),
        H(6), T(4, 0, 10), T(4, 0, 12), T(4, 0, 12),
        T(4, 0, 8), T(4, 0, 12), T(4, 0, 14), T(4, 0, 14),
        T(4, 0, 12), T(4, 0, 16), T(4, 0, 18), T(4, 0, 18),

        // Move. The operation's other lines, for registers, are where MOVE is.
        T(0, 0, 0), T(2, 0, 4), T(2, 0, 4), T(2, 0, 4), T(2, 0, 4), T(2, 0, 4), T(0, 0, 6), T(4, 0, 6),
        T(0, 0, 0), T(0, 0, 0),
        T(2, 0, 8), T(2, 0, 8), T(2, 0, 10), T(2, 0, 12), T(2, 0, 14),
        T(4, 0, 8), T(4, 0, 10), T(4, 0, 12), T(4, 0, 14),
        T(4, 0, 10), T(4, 0, 12), T(4, 0, 14), T(4, 0, 16),
        T(4, 0, 14), T(4, 0, 16), T(4, 0, 18), T(4, 0, 20),

        // Translate. The manual has a head of 2 for ([d16,An],d16), and 4 with an index, which is the one here.
        T(0, 0, 0), H(4), T(0, 0, 0), T(0, 0, 0), H(4), H(4), H(6), H(4),
        T(0, 0, 0), T(0, 0, 0),
        T(4, 0, 8), T(4, 0, 8), T(4, 0, 12), T(4, 0, 12), T(4, 0, 14),
        H(8), T(6, 0, 12), T(6, 0, 12), T(6, 0, 14),
        T(6, 0, 10), T(6, 0, 14), T(6, 0, 14), T(6, 0, 16),
        T(6, 0, 16), T(6, 0, 20), T(6, 0, 20), T(6, 0, 22)
    ];

    // A head, a tail and the clocks.
    private static int T(int head, int tail, int clocks) => head | (tail << 8) | (clocks << 16);

    // Clocks that are all head, and the operation's head after them.
    private static int H(int clocks) => T(clocks, 0, clocks) | (1 << 24);
}
