// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The MFM tracks of 720K and 1440K disks.
/// </summary>
[TestClass]
public sealed class Mfm35TrackTests
{
    /// <summary>
    ///  A track that is laid out from one disk's blocks puts them in another, wherever the revolution starts.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    /// <param name="sectors">The sectors on a track of it.</param>
    [TestMethod]
    [DataRow(Disk35Format.Mfm720, 9)]
    [DataRow(Disk35Format.Mfm1440, 18)]
    public void ReadsBackItsSectors(Disk35Format format, int sectors)
    {
        Disk35Disk disk = Patterned(format);
        int count = Mfm35Track.BitsOn(format);
        byte[] bits = Mfm35Track.Build(disk, track: 41, side: 1);
        Disk35Disk copy = Disk35Disk.Blank(format);

        // The start falls in the third sector's data.
        Mfm35Track.ReadSectors(Turned(bits, count, by: 28_000), count, copy, track: 41, side: 1).Should().Be(sectors);
        uint first = (uint)(((41 * 2) + 1) * sectors);
        byte[] expected = new byte[512];
        byte[] block = new byte[512];
        for (uint i = 0; i < disk.BlockCount; i++)
        {
            Array.Clear(expected);
            if (i >= first && i < first + sectors) { disk.ReadBlock(i, expected); }
            copy.ReadBlock(i, block);
            block.Should().Equal(expected, $"block {i}");
        }
    }

    /// <summary>
    ///  A sector whose data was damaged is left out, and so are those of another track.
    /// </summary>
    [TestMethod]
    public void LeavesOutWhatIsNotASector()
    {
        const Disk35Format Format = Disk35Format.Mfm1440;
        Disk35Disk disk = Patterned(Format);
        int count = Mfm35Track.BitsOn(Format);
        byte[] bits = Mfm35Track.Build(disk, track: 3, side: 0);
        Disk35Disk copy = Disk35Disk.Blank(Format);
        Mfm35Track.ReadSectors(bits, count, copy, track: 4, side: 0).Should().Be(0);
        copy.IsDirty.Should().BeFalse();
        bits[4_000] ^= 0x10;
        Mfm35Track.ReadSectors(bits, count, copy, track: 3, side: 0).Should().Be(17);
    }

    /// <summary>
    ///  The marks lack a clock bit, as the format has them: three $A1s ($4489) before each field, and three $C2s ($5224)
    ///  before the index mark.
    /// </summary>
    [TestMethod]
    public void MarksLackAClock()
    {
        byte[] bits = Mfm35Track.Build(Patterned(Disk35Format.Mfm720), track: 0, side: 0);
        Count(bits, 0x5224_5224_5224).Should().Be(1);
        Count(bits, 0x4489_4489_4489).Should().Be(18);
    }

    private static int Count(byte[] bits, ulong pattern)
    {
        int found = 0;
        ulong last = 0;
        for (int i = 0; i < bits.Length * 8; i++)
        {
            last = ((last << 1) | (uint)((bits[i >> 3] >> (7 - (i & 7))) & 1)) & 0xFFFF_FFFF_FFFF;
            if (last == pattern) { found++; }
        }

        return found;
    }

    private static byte[] Turned(byte[] bits, int count, int by)
    {
        byte[] turned = new byte[bits.Length];
        for (int i = 0; i < count; i++)
        {
            int from = (i + by) % count;
            if ((bits[from >> 3] & (0x80 >> (from & 7))) != 0) { turned[i >> 3] |= (byte)(0x80 >> (i & 7)); }
        }

        return turned;
    }

    private static Disk35Disk Patterned(Disk35Format format)
    {
        byte[] image = new byte[Disk35Disk.BlocksOf(format) * 512];
        new Random(5).NextBytes(image);
        return Disk35Disk.Load(image);
    }
}
