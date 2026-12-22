// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The text on a TI-99/4A's screen (<see cref="Ti99ScreenText"/>), with a GROM 0 whose two character sets the tests
///  make: each character's pattern is its code, in the first set with a row of dots above it.
/// </summary>
[TestClass]
public class Ti99ScreenTextTests
{
    private static byte[] Grom()
    {
        byte[] grom = new byte[Tmc0430.Size];
        for (int code = ' ' + 1; code <= '~'; code++)
        {
            grom[0x06B4 + ((code - ' ') * 7)] = (byte)code;
            if (code > '_') { continue; }
            grom[0x04B4 + ((code - ' ') * 8)] = 0xFF;
            grom[0x04B4 + ((code - ' ') * 8) + 1] = (byte)code;
        }

        return grom;
    }

    private static Tms9918 Video(params (int Register, byte Value)[] registers)
    {
        Tms9918 video = new(Tms9918Model.Tms9918A);
        foreach ((int register, byte value) in registers)
        {
            video.WriteControl(value);
            video.WriteControl((byte)(0x80 | register));
        }

        return video;
    }

    /// <summary>
    ///  A name is the character whose pattern it shows, in either set, whatever its code: TI BASIC's are
    ///  <c>&gt;60</c> above ASCII. Another pattern is its code's character, or a space.
    /// </summary>
    [TestMethod]
    public void NamesAreTheCharactersTheirPatternsShow()
    {
        Tms9918 video = Video((1, 0xC0), (2, 0x02), (4, 0x01));
        Span<byte> patterns = video.Memory.Slice(0x0800, 0x0800);
        patterns[(('a' + 0x60) * 8) + 1] = (byte)'a';
        patterns['B' * 8] = 0xFF;
        patterns[('B' * 8) + 1] = (byte)'B';
        patterns['C' * 8] = 0x3C;
        patterns[0x05 * 8] = 0x3C;
        Span<byte> names = video.Memory[0x0800..];
        byte[] shown = ['a' + 0x60, (byte)'B', (byte)'C', 0x05, (byte)'D'];
        shown.CopyTo(names[(23 * 32)..]);

        string[]? rows = new Ti99ScreenText(Grom()).Rows(video);
        rows.Should().NotBeNull();
        rows.Should().HaveCount(24);
        rows[23].Should().Be("aBC".PadRight(32), "a name with a blank pattern shows nothing, whatever its code");
        rows[0].Should().Be(new string(' ', 32));
    }

    /// <summary>
    ///  Text mode has 40 columns; the bitmap and multicolor modes have no text.
    /// </summary>
    [TestMethod]
    public void TheModeGivesTheColumns()
    {
        Ti99ScreenText text = new(Grom());
        text.Rows(Video((1, 0xD0)))?[0].Length.Should().Be(40);
        text.Rows(Video((0, 0x02), (1, 0xC0))).Should().BeNull();
        text.Rows(Video((1, 0xC8))).Should().BeNull();
    }
}
