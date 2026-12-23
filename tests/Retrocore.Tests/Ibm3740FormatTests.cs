// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The images of an 8-inch single-density disk's data, 77 tracks of 26 sectors of 128 bytes.
/// </summary>
[TestClass]
public class Ibm3740FormatTests
{
    /// <summary>
    ///  An image reads as numbered sectors in order, and writes back as it was, without losses.
    /// </summary>
    [TestMethod]
    public void AnImageRoundTrips()
    {
        byte[] image = new byte[Ibm3740Format.Length];
        new Random(1977).NextBytes(image);
        FloppyDisk disk = Ibm3740Format.Read(image);
        disk.Cylinders.Should().Be(77);
        disk.Sides.Should().Be(1);
        FloppySector last = disk.Track(76, side: 0)[25];
        last.Sector.Should().Be(26);
        last.Data.SequenceEqual(image.AsSpan(256_256 - 128)).Should().BeTrue();

        EncodedImage written = Ibm3740Format.Encode(disk);
        written.Losses.Should().BeEmpty();
        written.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  An image of another length is refused.
    /// </summary>
    [TestMethod]
    public void AnotherLengthIsRefused() =>
        FluentActions.Invoking(() => Ibm3740Format.Read(new byte[Ibm3740Format.Length - 1])).Should().Throw<InvalidDataException>();

    /// <summary>
    ///  What the image has no room for is told: a deleted mark, a bad CRC, another track's number, a missing sector.
    /// </summary>
    [TestMethod]
    public void LossesAreTold()
    {
        FloppyDisk disk = Ibm3740Format.Read(new byte[Ibm3740Format.Length]);
        disk.Write(disk.Track(1, side: 0)[0], new byte[128], dataAddressMark: 0xF8);
        disk.Write(disk.Track(2, side: 0)[0], new byte[128], dataAddressMark: 0xFB, crcError: true);
        disk.Format(3, side: 0, [.. disk.Track(4, side: 0)]);
        disk.Format(5, side: 0, [.. disk.Track(5, side: 0).Skip(1)]);
        EncodedImage written = Ibm3740Format.Encode(disk);
        written.Bytes.Should().HaveCount(Ibm3740Format.Length);
        written.Losses.Should().HaveCount(4);
    }
}
