// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The memory address interface board's PROMs for an encoded keyboard, A91 and A90 (<c>MADR.A91</c>,
///  <c>MADR.A90</c>), built from the keyboard's codes and the board's schematic. Each is byte-identical to its dump.
///  The machine's keyboard, the Microswitch one, sends KBDAD's words over sixteen lines, a word at a time, and doesn't
///  use these PROMs.
/// </summary>
/// <remarks>
///  <para>
///   The sheet is the extended memory board's "Keyboard Logic" (drawing 216645B, sheet 13, <c>216645B_AIM_XM.pdf</c>
///   in the plans repository). The encoded keyboard sends an 8-bit code, R0 to R7 on A0 to A7 of both PROMs (3601s,
///   256 x 4), with a strobe and the key's status. The board keeps a bit for each of 64 keys in eight 9334 addressable
///   latches: A91's O1 to O3, O1 the low bit, choose the latch, and A90's O1 to O3, O1 the high bit, the bit in it.
///   Sheets 14 and 15 take KBDAD's four words from them. Latch n holds bits 2n and 2n + 1 of the words: its bits 0 to
///   3 are bit 2n of words 3 to 0, and its bits 4 to 7 are bit 2n + 1 of words 1, 2, 3 and 0. O4 goes nowhere and is
///   always 1, as are all the outputs for codes above 77B.
///  </para>
///  <para>
///   No document gives the codes; they are read from the dumps, through the sheets. They follow the keyboard's columns,
///   as 1, Q, A and SHIFT or 5, T, G and V, four codes to a column, which confirms the reading. The keys are named by
///   their bits in figure 6 of the <i>Alto Hardware Manual</i> (May 1979), where the ADL keyboard has three function
///   keys more than <see cref="AltoKey"/>. The sheet's names for the SHIFT keys are the other way round from the
///   figure's.
///  </para>
/// </remarks>
public static class AltoEncodedKeyboardProms
{
    /// <summary>
    ///  The latch selection PROM's file in the Alto II XM dump.
    /// </summary>
    public const string LatchFile = "MADR.A91.BIN";

    /// <summary>
    ///  The bit selection PROM's file in the Alto II XM dump.
    /// </summary>
    public const string BitFile = "MADR.A90.BIN";

    // The function keys that only the ADL keyboard has: FL3, FL4 and FR5 in figure 6.
    private const AltoKey FunctionLeft3 = (AltoKey)0x2F;
    private const AltoKey FunctionLeft4 = (AltoKey)0x3E;
    private const AltoKey FunctionRight5 = (AltoKey)0x3F;

    // The keys by their codes, four to a column of the keyboard.
    private static readonly AltoKey[] s_keys =
    [
        AltoKey.Four, AltoKey.R, AltoKey.F, AltoKey.C,
        AltoKey.Delete, AltoKey.LineFeed, FunctionLeft3, FunctionLeft4,
        AltoKey.Five, AltoKey.T, AltoKey.G, AltoKey.V,
        AltoKey.Escape, AltoKey.Tab, AltoKey.Control, AltoKey.Lock,
        AltoKey.Six, AltoKey.Y, AltoKey.H, AltoKey.B,
        AltoKey.Two, AltoKey.W, AltoKey.S, AltoKey.Z,
        AltoKey.One, AltoKey.Q, AltoKey.A, AltoKey.LeftShift,
        AltoKey.Three, AltoKey.E, AltoKey.D, AltoKey.X,
        AltoKey.Plus, AltoKey.BlankTop, AltoKey.Return, AltoKey.RightShift,
        AltoKey.Seven, AltoKey.U, AltoKey.J, AltoKey.N,
        AltoKey.LeftBracket, AltoKey.RightBracket, FunctionRight5, AltoKey.Space,
        AltoKey.Eight, AltoKey.I, AltoKey.K, AltoKey.M,
        AltoKey.BlankBottom, AltoKey.Backslash, AltoKey.LeftArrow, AltoKey.BlankMiddle,
        AltoKey.Zero, AltoKey.P, AltoKey.Semicolon, AltoKey.Period,
        AltoKey.Nine, AltoKey.O, AltoKey.L, AltoKey.Comma,
        AltoKey.Minus, AltoKey.Backspace, AltoKey.Quote, AltoKey.Slash,
    ];

    // The latch's bit for an even and an odd bit of each word.
    private static ReadOnlySpan<byte> EvenBits => [3, 2, 1, 0];

    private static ReadOnlySpan<byte> OddBits => [7, 4, 5, 6];

    /// <summary>
    ///  Gets the keys by their codes, 0 to 77B.
    /// </summary>
    public static ReadOnlySpan<AltoKey> Keys => s_keys;

    /// <summary>
    ///  Builds the latch selection PROM, A91.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildLatch() => Build(static key => ((int)key & 0xF) >> 1);

    /// <summary>
    ///  Builds the bit selection PROM, A90.
    /// </summary>
    /// <returns>The PROM's 256 bytes.</returns>
    public static byte[] BuildBit() => Build(
        static key =>
        {
            int word = (int)key >> 4;
            int bit = ((int)key & 1) == 0 ? EvenBits[word] : OddBits[word];
            return ((bit & 1) << 2) | (bit & 2) | (bit >> 2);
        });

    private static byte[] Build(Func<AltoKey, int> outputs)
    {
        byte[] prom = new byte[256];
        prom.AsSpan().Fill(0xF);
        for (int code = 0; code < s_keys.Length; code++)
        {
            prom[code] = (byte)(0x8 | outputs(s_keys[code]));
        }

        return prom;
    }
}
