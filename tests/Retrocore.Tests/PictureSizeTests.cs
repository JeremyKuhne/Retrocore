// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Tests for <see cref="PictureSize"/>.
/// </summary>
[TestClass]
public sealed class PictureSizeTests
{
    /// <summary>
    ///  A PNG, a GIF and a JPEG picture say how large they are.
    /// </summary>
    [TestMethod]
    public void PicturesSayTheirSize()
    {
        Read(LibraryExtras.ToPng(new byte[3 * 2 * 4], 3, 2)).Should().Be((3, 2));
        Read([.. "GIF89a"u8, 0x40, 0x01, 0xC8, 0x00, 0, 0, 0, 0x2C, 0, 0, 0, 0, 8, 0, 8, 0, 0]).Should().Be((320, 200));

        // Two colors, a comment, and a first image that goes past the screen, which readers make larger for it.
        Read([.. "GIF89a"u8, 1, 0, 1, 0, 0x80, 0, 0, 1, 2, 3, 4, 5, 6, 0x21, 0xFE, 2, 7, 7, 0, 0x2C, 1, 0, 2, 0, 0x30, 0x75, 0x30, 0x75, 0]).Should().Be((30001, 30002));

        // APP0, a fill byte, a Huffman table, then a progressive frame of 480 lines of 640.
        Read([0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 1, 2, 0xFF, 0xFF, 0xC4, 0, 3, 9, 0xFF, 0xC2, 0, 11, 8, 0x01, 0xE0, 0x02, 0x80, 1, 1, 0x11, 0])
            .Should().Be((640, 480));
    }

    /// <summary>
    ///  What is cut short, or has no size, says none.
    /// </summary>
    [TestMethod]
    public void DamagedPicturesHaveNoSize()
    {
        Read([]).Should().BeNull();
        Read("GIF89a"u8.ToArray()).Should().BeNull();
        Read([.. "GIF89a"u8, 1, 0, 1, 0, 0, 0, 0, 0x3B]).Should().BeNull();
        Read([.. "GIF89a"u8, 1, 0, 1, 0, 0, 0, 0, 0x21, 0xFE, 200, 1]).Should().BeNull();
        Read(LibraryExtras.ToPng(new byte[4], 1, 1)[..20]).Should().BeNull();
        Read([0xFF, 0xD8, 0xFF, 0xE0, 0, 0]).Should().BeNull();
        Read([0xFF, 0xD8, 0xFF, 0xE0, 0xFF, 0xFF, 1]).Should().BeNull();
        Read([0xFF, 0xD8, 0xFF, 0xDA, 0, 4, 1, 2]).Should().BeNull();
        Read([.. "GIF89a"u8, 0, 0, 0, 0, 0, 0, 0, 0x2C, 0, 0, 0, 0, 0, 0, 0, 0, 0]).Should().BeNull();
    }

    private static (int Width, int Height)? Read(byte[] bytes)
    {
        using MemoryStream stream = new(bytes);
        return PictureSize.Read(stream);
    }
}
