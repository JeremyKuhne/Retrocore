// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Atari ST disk images: the disk's sectors alone (<see cref="StDiskFormat"/>) and MSA's packed tracks
///  (<see cref="MsaFormat"/>).
/// </summary>
[TestClass]
public class StDiskFormatTests
{
    private const int SectorSize = 512;

    /// <summary>
    ///  The length gives the geometry, and each track's side 0 comes before its side 1.
    /// </summary>
    /// <param name="cylinders">The cylinders.</param>
    /// <param name="sides">The sides.</param>
    /// <param name="sectors">The sectors on a track.</param>
    [TestMethod]
    [DataRow(80, 1, 9)]
    [DataRow(80, 2, 9)]
    [DataRow(82, 2, 10)]
    [DataRow(80, 2, 11)]
    [DataRow(86, 1, 8)]
    [DataRow(80, 2, 18)]
    public void LengthGivesTheGeometry(int cylinders, int sides, int sectors)
    {
        byte[] image = Image(cylinders, sides, sectors);
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadAtariSt(image, ".st");
        format.Should().Be("ST");
        (disk.Cylinders, disk.Sides, disk.Track(0, 0).Count).Should().Be((cylinders, sides, sectors));

        FloppySector last = disk.Track(3, sides - 1)[sectors - 1];
        (last.Track, last.Side, last.Sector, last.DoubleDensity).Should().Be(
            ((byte)3, (byte)(sides - 1), (byte)sectors, true));

        int number = (((3 * sides) + sides) * sectors) - 1;
        ((last.Data[0] << 8) | last.Data[1]).Should().Be(number);

        RoundTrips(disk, "ST").Should().Equal(image);
        FloppyDisk msa = MsaFormat.Read(RoundTrips(disk, "MSA"));
        RoundTrips(msa, "ST").Should().Equal(image);
    }

    /// <summary>
    ///  A boot sector whose parameters fit the length is believed, so a disk of 40 cylinders reads, and saves as it
    ///  was; without it the length is no ST disk's.
    /// </summary>
    [TestMethod]
    public void BootSectorGivesTheGeometry()
    {
        byte[] image = Image(40, 1, 9);
        StDiskFormat.IsImage(image).Should().BeFalse();
        Action read = () => StDiskFormat.Read(image);
        read.Should().Throw<InvalidDataException>();

        (image[0x13], image[0x14], image[0x18], image[0x19], image[0x1A], image[0x1B]) = (0x68, 0x01, 9, 0, 1, 0);
        FloppyDisk disk = StDiskFormat.Read(image);
        (disk.Cylinders, disk.Sides).Should().Be((40, 1));
        RoundTrips(disk, "ST").Should().Equal(image);
        RoundTrips(MsaFormat.Read(RoundTrips(disk, "MSA")), "ST").Should().Equal(image);
    }

    /// <summary>
    ///  MSA's bytes are as its description has them: the header, and a run, a <c>$E5</c> and other bytes of a track.
    /// </summary>
    [TestMethod]
    public void MsaPacksRuns()
    {
        byte[] image = new byte[80 * 9 * SectorSize];
        byte[] start = [1, 2, 2, 2, 3, 3, 3, 3, 0xE5, 4];
        start.CopyTo(image, 0);
        byte[] msa = RoundTrips(StDiskFormat.Read(image), "MSA");
        msa.AsSpan(0, 30).ToArray().Should().Equal(
            0x0E, 0x0F, 0, 9, 0, 0, 0, 0, 0, 79,
            0, 17, 1, 2, 2, 2, 0xE5, 3, 0, 4, 0xE5, 0xE5, 0, 1, 4, 0xE5, 0, 0x11, 0xF6,
            0);

        msa.Length.Should().Be(10 + 19 + (79 * 6));
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadAtariSt(msa, ".dat");
        format.Should().Be("MSA");
        RoundTrips(disk, "ST").Should().Equal(image);
    }

    /// <summary>
    ///  MSA keeps a disk of fewer than 80 tracks as it is, whatever its boot sector says.
    /// </summary>
    [TestMethod]
    public void MsaKeepsFewerTracks()
    {
        FloppyDisk disk = new();
        for (byte track = 0; track < 40; track++)
        {
            for (byte sector = 1; sector <= 9; sector++)
            {
                disk.Add(track, 0, new(track, 0, sector, new byte[SectorSize], doubleDensity: true));
            }
        }

        byte[] msa = RoundTrips(disk, "MSA");
        msa[9].Should().Be(39);
        MsaFormat.Read(msa).Cylinders.Should().Be(40);
    }

    /// <summary>
    ///  A track that packing would make longer is stored as it is.
    /// </summary>
    [TestMethod]
    public void MsaLeavesWhatDoesNotPack()
    {
        byte[] image = new byte[80 * 9 * SectorSize];
        for (int i = 0; i < 9 * SectorSize; i++) { image[i] = (byte)((i & 1) == 0 ? 0xE5 : i); }
        byte[] msa = RoundTrips(StDiskFormat.Read(image), "MSA");
        ((msa[10] << 8) | msa[11]).Should().Be(9 * SectorSize);
        RoundTrips(MsaFormat.Read(msa), "ST").Should().Equal(image);
    }

    /// <summary>
    ///  An MSA image of some of a disk's tracks gives those, and one that is damaged is refused.
    /// </summary>
    [TestMethod]
    public void MsaTracksAndDamage()
    {
        byte[] msa = [0x0E, 0x0F, 0, 9, 0, 0, 0, 2, 0, 2, 0, 4, 0xE5, 7, 0x12, 0];
        FloppyDisk disk = MsaFormat.Read(msa);
        disk.Track(1, 0).Count.Should().Be(0);
        disk.Track(2, 0).Count.Should().Be(9);
        disk.Track(2, 0)[8].Data[511].Should().Be(7);

        (int At, byte Value)[] damage = [(0, 1), (3, 40), (5, 2), (7, 3), (9, 200), (11, 5), (14, 0x11), (14, 0x13)];
        foreach ((int at, byte value) in damage)
        {
            byte[] damaged = [.. msa];
            damaged[at] = value;
            Action read = () => MsaFormat.Read(damaged);
            read.Should().Throw<InvalidDataException>();
        }

        Action cut = () => MsaFormat.Read(msa.AsSpan(0, 13));
        cut.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  What the images can't hold is listed, and a disk with nothing on it saves as 80 tracks of zeros.
    /// </summary>
    [TestMethod]
    public void LossesAreListed()
    {
        FloppyDisk disk = StDiskFormat.Read(Image(80, 1, 9));
        disk.Add(5, 0, new(5, 0, 66, new byte[SectorSize], doubleDensity: true));
        disk.Format(7, 0, [new(7, 0, 1, new byte[1024], doubleDensity: true)]);
        EncodedImage encoded = StDiskFormat.Encode(disk);
        encoded.Bytes.Length.Should().Be(80 * 9 * SectorSize);
        encoded.Losses.Count.Should().Be(3);
        encoded.Losses.Should().Contain(loss => loss.StartsWith("Sectors other than 1-9", StringComparison.Ordinal));

        // Five sectors to a track are too few for a file with no header, which gets eight; MSA keeps them.
        FloppyDisk small = MsaFormat.Read([0x0E, 0x0F, 0, 5, 0, 0, 0, 0, 0, 0, 0, 4, 0xE5, 7, 0x0A, 0]);
        encoded = StDiskFormat.Encode(small);
        encoded.IsLossless.Should().BeFalse();
        StDiskFormat.Read(encoded.Bytes).Track(0, 0).Count.Should().Be(8);
        RoundTrips(small, "MSA").Length.Should().Be(16);

        encoded = StDiskFormat.Encode(new FloppyDisk());
        encoded.IsLossless.Should().BeFalse();
        encoded.Bytes.Length.Should().Be(80 * 9 * SectorSize);
    }

    /// <summary>
    ///  A high-density disk of another number of sectors than 18 saves as it is if its boot sector says how many, and
    ///  otherwise with 18, which reads back, and the rest listed as lost.
    /// </summary>
    [TestMethod]
    public void HighDensityNeedsABootSector()
    {
        byte[] image = Image(80, 2, 20);
        StDiskFormat.IsImage(image).Should().BeFalse();
        ((byte[])[0x80, 0x0C]).CopyTo(image, 0x13);
        ((byte[])[20, 0, 2, 0]).CopyTo(image, 0x18);
        FloppyDisk disk = StDiskFormat.Read(image);
        RoundTrips(disk, "ST").Should().Equal(image);

        FloppySector blank = new(0, 0, 1, new byte[SectorSize], doubleDensity: true);
        disk.Format(0, 0, [blank, .. disk.Track(0, 0).Skip(1)]);
        EncodedImage encoded = StDiskFormat.Encode(disk);
        encoded.IsLossless.Should().BeFalse();
        StDiskFormat.Read(encoded.Bytes).Track(79, 1).Count.Should().Be(18);
        RoundTrips(MsaFormat.Read(RoundTrips(disk, "MSA")), "MSA").Should().Equal(RoundTrips(disk, "MSA"));
    }

    /// <summary>
    ///  A disk whose boot sector gives another shape is saved in the boot sector's if that holds it, and otherwise the
    ///  save says that the image reads back in another shape.
    /// </summary>
    [TestMethod]
    public void BootSectorOfAnotherShape()
    {
        // Side 0 of a 40-track double-sided disk.
        byte[] image = Image(40, 2, 9);
        ((byte[])[0xD0, 0x02]).CopyTo(image, 0x13);
        ((byte[])[9, 0, 2, 0]).CopyTo(image, 0x18);
        FloppyDisk whole = StDiskFormat.Read(image);
        whole.Cylinders.Should().Be(40);
        FloppyDisk side = new();
        for (int cylinder = 0; cylinder < 40; cylinder++) { side.Format(cylinder, 0, [.. whole.Track(cylinder, 0)]); }

        EncodedImage encoded = StDiskFormat.Encode(side);
        encoded.Losses.Should().ContainSingle().Which.Should().StartWith("Sectors 1-9 missing");
        FloppyDisk back = StDiskFormat.Read(encoded.Bytes);
        back.Track(39, 0)[8].Data.ToArray().Should().Equal(whole.Track(39, 0)[8].Data.ToArray());
        back.Track(39, 1)[8].Data.ToArray().Should().OnlyContain(value => value == 0);

        // In a 1024-byte sector it is no boot sector, and is lost.
        byte[] boot = [.. whole.Track(0, 0)[0].Data, .. new byte[SectorSize]];
        side.Format(0, 0, [new(0, 0, 1, boot, doubleDensity: true)]);
        encoded = StDiskFormat.Encode(side);
        encoded.Bytes.Length.Should().Be(80 * 9 * SectorSize);
        StDiskFormat.Read(encoded.Bytes).Track(39, 0)[8].Data.ToArray()
            .Should().Equal(whole.Track(39, 0)[8].Data.ToArray());

        // The same boot sector on 81 tracks of one side, which are longer, and on 80, which are as long.
        image = Image(81, 1, 9);
        ((byte[])[0xD0, 0x02]).CopyTo(image, 0x13);
        ((byte[])[9, 0, 2, 0]).CopyTo(image, 0x18);
        FloppyDisk long81 = StDiskFormat.Read(image);
        StDiskFormat.Encode(long81).IsLossless.Should().BeTrue();
        FloppyDisk single = new();
        for (int cylinder = 0; cylinder < 80; cylinder++)
        {
            single.Format(cylinder, 0, [.. long81.Track(cylinder, 0)]);
        }

        encoded = StDiskFormat.Encode(single);
        encoded.Losses.Should().ContainSingle().Which.Should().StartWith("The disk's shape");
    }

    private static byte[] RoundTrips(FloppyDisk disk, string format)
    {
        FloppyImageCodec? codec = FloppyImageCodec.For($".{format.ToLowerInvariant()}", ["st", "msa"]);
        EncodedImage encoded = (codec ?? throw new AssertFailedException("There is no codec.")).Encode(disk.Snapshot());
        encoded.IsLossless.Should().BeTrue();
        FloppyImageCodec.ForImage(format, encoded.Bytes)?.Format.Should().Be(format);
        return encoded.Bytes;
    }

    // An image whose sectors each start with their number, high byte first, and end with other bytes.
    private static byte[] Image(int cylinders, int sides, int sectors)
    {
        byte[] image = new byte[cylinders * sides * sectors * SectorSize];
        for (int i = 0; i < image.Length; i++)
        {
            int sector = i / SectorSize;
            image[i] = (i % SectorSize) switch
            {
                0 => (byte)(sector >> 8),
                1 => (byte)sector,
                > 500 => (byte)(i * 7),
                _ => 0x5A
            };
        }

        return image;
    }
}
