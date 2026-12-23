// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    private const uint One = 0x1_0000;
    private const uint OneFraction = 0x4000_0000;

    /// <summary>
    ///  Calls the routines for fixed point numbers and fractions.
    /// </summary>
    public void UseNumbers()
    {
        // Each kind of number, positive, negative, 0, and out of range.
        uint[] numbers =
        [
            0, 1, 0xFFFF_FFFF, One, 0xFFFF_0000, One / 2, 0xFFFF_8000, 0x0002_8000, 0xFFFD_8000, OneFraction, 0xC000_0000,
            0x7FFF_FFFF, 0x8000_0000, 0x1234_5678, 0xEDCB_A988
        ];

        uint product = _calls.Words(0, 0, 0, 0);
        uint number = _calls.Bytes(new byte[10]);
        foreach (uint first in numbers)
        {
            foreach (uint second in numbers)
            {
                Call("LongMul", first, second, product);
                long expected = (long)(int)first * (int)second;
                (((long)_calls.LongAt(product) << 32) | _calls.LongAt(product + 4)).Should().Be(expected);
                Long("FixMul", first, second);
                Long("FixRatio", (int)(first >> 16), (int)(second >> 16));
                if (!_hasLargeRom) { continue; }
                Long("FracMul", first, second);
                Long("FracDiv", first, second);
                Long("FixDiv", first, second);
                Long("FixAtan2", first, second);
            }

            Word("LoWord", first).Should().Be((short)first);
            Word("HiWord", first).Should().Be((short)(first >> 16));
            Word("FixRound", first);
            if (!_hasLargeRom) { continue; }
            Long("FracSqrt", first);
            Long("FracSin", first);
            Long("FracCos", first);
            Long("Fix2Long", first);
            Long("Frac2Fix", first);
            Long("Long2Fix", first);
            Long("Fix2Frac", first);

            // The two that make a floating point number leave its address on the stack: ADDQ.L #4,A7.
            foreach ((string make, string read) in ((string, string)[])[("Fix2X", "X2Fix"), ("Frac2X", "X2Frac")])
            {
                int high = (int)(first >> 16);
                _calls.Code(0x2F3C, (int)(number >> 16), (int)number, 0x2F3C, high, (int)first, Trap(make), 0x588F);
                Long(read, number).Should().Be(first, $"{read} of what {make} made");
            }
        }

        Long("FixMul", 3 * One / 2, 5 * One).Should().Be(15 * One / 2);
        Long("FixRatio", 1, 3).Should().Be(0x5555);
        Word("FixRound", 0xFFFF_0000)
            .Should().Be(machine.Model.IsSE ? (short)-1 : (short)-2, "the earlier ROMs' answer isn't what one expects");

        Word("FixRound", 3 * One / 2).Should().Be(2);
        if (!_hasLargeRom) { return; }
        Long("FixDiv", One, 4 * One).Should().Be(One / 4);
        Long("FixDiv", One, 0u).Should().Be(0x7FFF_FFFF);
        Long("FixDiv", 0xFFFF_0000, 0u).Should().Be(0x8000_0000);
        Long("FracSqrt", OneFraction / 4).Should().Be(OneFraction / 2);
        Long("FracCos", 0u).Should().Be(OneFraction);
        Long("FracSin", 0x1_921Fu).Should().BeCloseTo(OneFraction, 0x1000);
        Long("FixAtan2", One, One).Should().BeCloseTo(0xC90F, 1);

        // Others of its answers that aren't what one expects.
        Long("FracMul", 0x8000_0000u, 0x8000_0000u).Should().Be(0, "-2 by -2 isn't found to be too large");
        Long("Frac2Fix", 0x3FFF_FFFFu)
            .Should().Be(machine.Model.IsSE ? One : 0, "the Macintosh Plus's ROM loses the rounding");
    }
}
