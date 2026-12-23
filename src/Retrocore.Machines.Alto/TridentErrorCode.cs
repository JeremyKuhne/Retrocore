// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Trident controller's error correcting code, a Fire code, a word at a time ("Error Correcting Code", sheet 15 of
///  drawing 216468, and section 6 of Bates's <i>Trident disk for the Alto</i>).
/// </summary>
/// <remarks>
///  <para>
///   A write divides the block by X^32 + X^23 + X^21 + X^11 + X^2 + 1, which is (X^11 + X^2 + 1)(X^21 + 1), and appends
///   the 32-bit remainder. A read divides the block, with those two words, by the factors apart, so both remainders are 0
///   when it is good. Both start at the block's sync bit.
///  </para>
/// </remarks>
internal struct TridentErrorCode
{
    private const uint WritePolynomial = 0x00A0_0805;
    private const uint ReadPolynomial = 0x5;

    private uint _written;
    private uint _remainder11;
    private uint _remainder21;

    /// <summary>
    ///  Gets the two words that a write appends, the first in the high half.
    /// </summary>
    public readonly uint Written => _written;

    /// <summary>
    ///  Gets the two words that a read gives, the first in the high half: the remainder by X^11 + X^2 + 1 (times X^11)
    ///  in the high 11 bits, and that by X^21 + 1 in the rest.
    /// </summary>
    public readonly uint Read => (_remainder11 << 21) | _remainder21;

    /// <summary>
    ///  Divides a word that is written, its high-order bit first.
    /// </summary>
    /// <param name="word">The word.</param>
    public void Write(int word)
    {
        for (int bit = 15; bit >= 0; bit--)
        {
            uint feedback = (_written >> 31) ^ ((uint)(word >> bit) & 1);
            _written = (_written << 1) ^ (feedback * WritePolynomial);
        }
    }

    /// <summary>
    ///  Divides a word that is read, its high-order bit first.
    /// </summary>
    /// <param name="word">The word.</param>
    public void Check(int word)
    {
        for (int bit = 15; bit >= 0; bit--)
        {
            uint data = (uint)(word >> bit) & 1;
            uint feedback = (_remainder11 >> 10) ^ data;
            _remainder11 = ((_remainder11 << 1) & 0x7FF) ^ (feedback * ReadPolynomial);
            _remainder21 = ((_remainder21 << 1) & 0x1F_FFFF) | ((_remainder21 >> 20) ^ data);
        }
    }
}
