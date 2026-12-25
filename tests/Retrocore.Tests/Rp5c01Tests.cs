// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The RP5C01 as the <i>MSX2 Technical Handbook</i> describes it (chapter 5, section 6): its four blocks. What it shares
///  with the RP5C15 is in <see cref="Rp5c15Tests"/>.
/// </summary>
[TestClass]
public class Rp5c01Tests
{
    /// <summary>
    ///  Each block keeps the bits that the handbook's tables give its registers, and the memory's blocks all four.
    /// </summary>
    [TestMethod]
    public void EachBlockKeepsItsBits()
    {
        Rp5c01 clock = new();
        for (int block = 0; block < 4; block++)
        {
            clock.Write(0xD, (byte)block);
            for (int register = 0; register <= 0xC; register++) { clock.Write(register, 0xFF); }
        }

        Digits(clock, 0).Should().Equal([0xF, 0x7, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0xF, 0x1, 0xF, 0xF]);
        Digits(clock, 1).Should().Equal([0, 0, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0, 0x1, 0x3, 0]);
        Digits(clock, 2).Should().AllBeEquivalentTo((byte)0xF).And.HaveCount(13);
        Digits(clock, 3).Should().AllBeEquivalentTo((byte)0xF).And.HaveCount(13);
        clock.Write(0xD, 0xFE);
        clock.Read(0xD).Should().Be(0xE);
        clock.Read(0xE).Should().Be(0, "the test register is write only");
        clock.Read(0xF).Should().Be(0, "and the reset register");
    }

    /// <summary>
    ///  The memory is apart from the clock, whose counting, setting and alarm reset leave it, and loads and reads back.
    /// </summary>
    [TestMethod]
    public void MemoryStaysAsTheClockCounts()
    {
        Rp5c01 clock = new();
        byte[] digits = [.. Enumerable.Range(0, Rp5c01.MemorySize).Select(index => (byte)(index & 0xF))];
        clock.LoadMemory(digits);
        clock.SetTime(new(1986, 12, 31, 23, 59, 59, DateTimeKind.Unspecified), 1980);
        clock.Write(0xF, 0x1);
        clock.Advance(RicohClock.CrystalHertz);
        clock.Memory.ToArray().Should().Equal(digits);
        Digits(clock, 2).Should().Equal(digits[..13]);
        Digits(clock, 3).Should().Equal(digits[13..]);
        Digits(clock, 0).Should().Equal([0, 0, 0, 0, 0, 0, 4, 1, 0, 1, 0, 7, 0], "1987 started");
        Action few = () => clock.LoadMemory(new byte[13]);
        few.Should().Throw<ArgumentException>().WithMessage("*26*");
    }

    private static byte[] Digits(Rp5c01 clock, int block)
    {
        clock.Write(0xD, (byte)(0x8 | block));
        return [.. Enumerable.Range(0, 13).Select(clock.Read)];
    }
}
