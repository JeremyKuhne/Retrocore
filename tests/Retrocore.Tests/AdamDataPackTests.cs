// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The Digital Data Pack's tracks: laid out from a <c>.ddp</c> image as MAME lays them, bi-phase mark flux changes,
///  and read back into the image, with what was recorded over them.
/// </summary>
[TestClass]
public sealed class AdamDataPackTests
{
    /// <summary>
    ///  Every block reads back from its track to its place in the image.
    /// </summary>
    [TestMethod]
    public void TracksReadBackToTheImage()
    {
        byte[] image = Image();
        AdamDataPack pack = new(image);
        pack.IsDirty.Should().BeFalse();
        pack.ToImage().Should().Equal(image);
        for (int track = 0; track < 2; track++)
        {
            List<(int Place, byte[] Data)> blocks = AdamDataPack.Decode(pack.Track(track));
            blocks.Select(block => block.Place).Should().Equal(Enumerable.Range(0, 131));
            foreach ((int place, byte[] data) in blocks)
            {
                int offset = AdamDataPack.ImageBlock(track, place) * AdamDataPack.BlockSize;
                data.Should().Equal(image.AsSpan(offset, AdamDataPack.BlockSize).ToArray());
            }
        }
    }

    /// <summary>
    ///  The image's blocks are where MAME puts them: track A blocks 128-255, track B 64-127 then 0-63, and places
    ///  128-130 copies of 125-127.
    /// </summary>
    [TestMethod]
    public void BlocksAreWhereMamePutsThem()
    {
        AdamDataPack.ImageBlock(0, 0).Should().Be(128);
        AdamDataPack.ImageBlock(0, 127).Should().Be(255);
        AdamDataPack.ImageBlock(0, 129).Should().Be(254);
        AdamDataPack.ImageBlock(1, 0).Should().Be(64);
        AdamDataPack.ImageBlock(1, 63).Should().Be(127);
        AdamDataPack.ImageBlock(1, 64).Should().Be(0);
        AdamDataPack.ImageBlock(1, 130).Should().Be(63);
    }

    /// <summary>
    ///  A cell's flux changes at its start, and a 1's again 31 units in: the leader's zeros change every 70 units, and
    ///  the first block's sync byte, $16, has its 1s at its fourth, sixth and seventh cells.
    /// </summary>
    [TestMethod]
    public void BitsAreBiPhaseMark()
    {
        AdamDataPack pack = new(Image());
        AdamTapeTrack track = pack.Track(0);
        track.IsNegative(0).Should().BeFalse("MAME's first track starts positive");
        track.IsNegative(69).Should().BeFalse();
        track.IsNegative(70).Should().BeTrue();
        track.IsNegative(140).Should().BeFalse();

        int sync = 2753 * 8 * AdamTapeTrack.CellLength;
        bool start = track.IsNegative(sync + (3 * 70));
        track.IsNegative(sync + (3 * 70) + 30).Should().Be(start);
        track.IsNegative(sync + (3 * 70) + 31).Should().Be(!start, "a 1 changes within its cell");
        track.IsNegative(sync + (4 * 70)).Should().Be(start, "and again at the next cell's start");
        track.IsNegative(sync + (4 * 70) + 31).Should().Be(start, "a 0 doesn't");
        track.IsNegative(sync).Should().Be(track.IsNegative(sync - 1) ^ true);
    }

    /// <summary>
    ///  Recording over a block's data, as a block's bits in place of the old, reads back into the image as the new
    ///  data, and the rest of the track as it was.
    /// </summary>
    [TestMethod]
    public void RecordedBlocksReadBack()
    {
        byte[] image = Image();
        AdamDataPack pack = new(image);

        byte[] data = new byte[AdamDataPack.BlockSize];
        for (int index = 0; index < data.Length; index++) { data[index] = (byte)(index * 7); }

        // Track B's place 3 is the image's block 67.
        Record(pack, 1, 3, data);
        AdamTapeTrack track = pack.Track(1);
        pack.IsDirty.Should().BeTrue();
        AdamDataPack.Decode(track).Select(block => block.Place).Should().Equal(Enumerable.Range(0, 131));
        byte[] read = pack.ToImage();
        read.AsSpan(67 * AdamDataPack.BlockSize, AdamDataPack.BlockSize).ToArray().Should().Equal(data);
        int block = 67 * AdamDataPack.BlockSize;
        read.AsSpan(0, block).ToArray().Should().Equal(image.AsSpan(0, block).ToArray());
        read.AsSpan(block + AdamDataPack.BlockSize).ToArray().Should()
            .Equal(image.AsSpan(block + AdamDataPack.BlockSize).ToArray());
    }

    /// <summary>
    ///  Records a block over the one at a place on a track, from its sync byte to its sum, as the firmware would.
    /// </summary>
    /// <param name="pack">The pack.</param>
    /// <param name="track">The track: 0 is track A, 1 track B.</param>
    /// <param name="place">The block's place on the track, below 128.</param>
    /// <param name="data">The block's 1K.</param>
    internal static void Record(AdamDataPack pack, int track, int place, byte[] data)
    {
        int blockLength = (10 + 21 + 1 + 1024 + 21 + 3 + 922 + 2) * 8 * AdamTapeTrack.CellLength;
        int start = (2753 * 8 * AdamTapeTrack.CellLength) + (place * blockLength);
        bool negative = pack.Track(track).IsNegative(start);
        AdamTapeEncoder encoder = new(negative);
        byte[] header = [0x16, 0x48, 0x45, 0x00, (byte)place, 0xFF, (byte)(0xFF - place), 0x00, 0x80, 0xF4];
        foreach (byte value in header) { encoder.Byte(value); }
        for (int index = 0; index < 21; index++) { encoder.Byte(0); }
        encoder.Byte(0x16);
        int sum = 0;
        foreach (byte value in data)
        {
            encoder.Byte(value);
            sum += value;
        }

        for (int index = 0; index < 21; index++) { encoder.Byte(0); }
        encoder.Byte(0x16);
        encoder.Byte((sum >> 8) & 0xFF);
        encoder.Byte(sum & 0xFF);
        int length = (10 + 21 + 1 + 1024 + 21 + 3) * 8 * AdamTapeTrack.CellLength;
        pack.Write(track, start, start + length, negative, [.. encoder.Changes.Select(change => start + change)]);
    }

    /// <summary>
    ///  Only a 256K image is a pack.
    /// </summary>
    [TestMethod]
    public void ImagesAre256K()
    {
        Action small = () => _ = new AdamDataPack(new byte[1024]);
        small.Should().Throw<ArgumentException>().WithMessage("A data pack image is 262144 bytes*");
    }

    // An image whose blocks differ, each byte from its block and place.
    private static byte[] Image()
    {
        byte[] image = new byte[AdamDataPack.ImageSize];
        for (int index = 0; index < image.Length; index++) { image[index] = (byte)((index * 13) ^ (index >> 10)); }
        return image;
    }
}
