// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  IBM PC disk images: the disk's sectors alone (<see cref="PcDiskFormat"/>), the files on them, and the empty disks
///  that are made.
/// </summary>
[TestClass]
public class PcDiskFormatTests
{
    private const int SectorSize = 512;

    /// <summary>
    ///  The length gives the geometry, and each track's side 0 comes before its side 1.
    /// </summary>
    /// <param name="cylinders">The cylinders.</param>
    /// <param name="sides">The sides.</param>
    /// <param name="sectors">The sectors on a track.</param>
    [TestMethod]
    [DataRow(40, 1, 8)]
    [DataRow(40, 1, 9)]
    [DataRow(40, 2, 8)]
    [DataRow(40, 2, 9)]
    [DataRow(80, 2, 9)]
    [DataRow(80, 2, 15)]
    [DataRow(80, 2, 18)]
    public void LengthGivesTheGeometry(int cylinders, int sides, int sectors)
    {
        byte[] image = Image(cylinders, sides, sectors);
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadPc(image, ".img");
        format.Should().Be("PC");
        (disk.Cylinders, disk.Sides, disk.Track(0, 0).Count).Should().Be((cylinders, sides, sectors));

        FloppySector last = disk.Track(3, sides - 1)[sectors - 1];
        (last.Track, last.Side, last.Sector, last.DoubleDensity).Should().Be(((byte)3, (byte)(sides - 1), (byte)sectors, true));
        BinaryPrimitives.ReadUInt16LittleEndian(last.Data).Should().Be((ushort)((((3 * sides) + sides) * sectors) - 1));

        EncodedImage encoded = PcDiskFormat.Encode(disk);
        encoded.IsLossless.Should().BeTrue();
        encoded.Bytes.Should().Equal(image);
        (FloppyDisk imd, string imdFormat) = Trs80DiskImage.ReadPc(ImdFormat.Encode(disk).Bytes, ".img");
        imdFormat.Should().Be("IMD");
        PcDiskFormat.Encode(imd).Bytes.Should().Equal(image);
        (FloppyDisk dmk, string dmkFormat) = Trs80DiskImage.ReadPc(DmkFormat.Write(disk), ".dmk");
        dmkFormat.Should().Be("DMK");
        PcDiskFormat.Encode(dmk).Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  A boot sector whose parameters fit the length is believed: one side of 80 tracks is as long as two of 40. Bytes
    ///  of another length are no such disk.
    /// </summary>
    [TestMethod]
    public void BootSectorGivesTheGeometry()
    {
        byte[] image = Image(80, 1, 9);
        PcDiskFormat.Read(image).Cylinders.Should().Be(40);
        Describe(image, 720, 9, 1);
        FloppyDisk disk = PcDiskFormat.Read(image);
        (disk.Cylinders, disk.Sides).Should().Be((80, 1));
        PcDiskFormat.Encode(disk).Bytes.Should().Equal(image);

        // A boot sector copied from a larger disk isn't believed, and doesn't make the image one when it is saved.
        byte[] smaller = Image(40, 2, 8);
        Describe(smaller, 720, 9, 2);
        PcDiskFormat.Encode(PcDiskFormat.Read(smaller)).Bytes.Should().Equal(smaller);

        // The last tracks that a disk lacks are zeros in its image.
        byte[] half = Image(40, 2, 9);
        Describe(half, 1440, 9, 2);
        EncodedImage whole = PcDiskFormat.Encode(PcDiskFormat.Read(half));
        whole.Bytes.Length.Should().Be(720 * 1024);
        whole.IsLossless.Should().BeFalse();

        PcDiskFormat.IsImage(new byte[200 * 1024]).Should().BeFalse();
        Action read = () => PcDiskFormat.Read(new byte[200 * 1024]);
        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  What a copy-protected disk has past the tracks and sectors of FORMAT's is listed as lost.
    /// </summary>
    [TestMethod]
    public void MoreThanTheDiskIsLost()
    {
        byte[] image = Image(40, 2, 9);
        FloppyDisk disk = PcDiskFormat.Read(image);
        disk.Add(40, 0, new(40, 0, 1, new byte[SectorSize], doubleDensity: true));
        disk.Add(5, 1, new(5, 1, 10, new byte[SectorSize], doubleDensity: true));
        EncodedImage encoded = PcDiskFormat.Encode(disk);
        encoded.Bytes.Should().Equal(image);
        encoded.Losses.Should().HaveCount(2);
        encoded.Losses.Should().ContainMatch("Tracks past 39*").And.ContainMatch("Sectors other than 1-9*");
    }

    /// <summary>
    ///  An empty disk has the fields that FORMAT gives it, reads as an IBM PC's under any extension but the Atari ST's,
    ///  takes files, and is made again as itself.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="media">The kind of disk, as its tables say it.</param>
    /// <param name="clusters">The clusters for files.</param>
    /// <param name="cluster">The bytes in one.</param>
    /// <remarks>
    ///  <para>
    ///   The clusters are what CHKDSK's sizes for these disks come to: 160,256, 179,712, 322,560, 362,496, 730,112,
    ///   1,213,952 and 1,457,664 bytes.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [DataRow("msdos-160", 0xFE, 313, 512)]
    [DataRow("msdos-180", 0xFC, 351, 512)]
    [DataRow("msdos-320", 0xFF, 315, 1024)]
    [DataRow("msdos", 0xFD, 354, 1024)]
    [DataRow("msdos-720", 0xF9, 713, 1024)]
    [DataRow("msdos-1200", 0xF9, 2371, 512)]
    [DataRow("msdos-1440", 0xF0, 2847, 512)]
    public void EmptyDisks(string id, int media, int clusters, int cluster)
    {
        NewImageKind kind = NewImage.Kinds.Single(kind => kind.Id == id);
        byte[] image = NewImage.Create(kind, ".img");
        (image[0], image[0x15], image[SectorSize], image[510], image[511]).Should().Be((0xEB, (byte)media, (byte)media, 0x55, 0xAA));
        foreach (string? extension in (string?[])[".img", ".ima", null])
        {
            MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject;
            reading.Format.Should().Be("PC");
            IMediaVolume volume = reading.Volumes.Should().ContainSingle().Subject;
            volume.FileSystem.Should().Be("FAT12");
            volume.Space.Should().Be(new VolumeSpace(clusters, clusters, cluster, "clusters"));
        }

        foreach (string extension in kind.Extensions)
        {
            byte[] made = NewImage.Create(kind, extension);
            IEditableVolume volume = (IEditableVolume)MediaRecognizer.Read(made, extension)[0].Volumes[0];
            byte[] written = volume.Write("HELLO.TXT", new byte[3000]);
            MediaRecognizer.Read(written, extension)[0].Volumes[0].List().Should().ContainSingle().Which.Name.Should().Be("HELLO.TXT");

            // An HFE image is laid out again for each kind, which is slow, and is formatted as a DMK is.
            if (extension == ".hfe") { continue; }
            if (extension == ".img") { ImageFormatter.Kinds(written, extension)[0].Should().Be(kind); }
            byte[] formatted = ImageFormatter.Format(written, extension);
            IMediaVolume empty = MediaRecognizer.Read(formatted, extension)[0].Volumes[0];
            empty.List().Should().BeEmpty();
            empty.Space.Should().Be(volume.Space);
        }
    }

    /// <summary>
    ///  A disk of MS-DOS 1, whose boot sector has only a program, reads by its table's first byte, and takes files in
    ///  an image of its sectors and in one of its tracks.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("msdos-160", ".img")]
    [DataRow("msdos-160", ".imd")]
    [DataRow("msdos-320", ".img")]
    [DataRow("msdos-320", ".dmk")]
    public void EarlyDisksRead(string id, string extension)
    {
        byte[] sectors = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == id), ".img");
        sectors.AsSpan(0, SectorSize).Fill(0x90);
        FloppyDisk disk = PcDiskFormat.Read(sectors);
        byte[] image = extension switch
        {
            ".imd" => ImdFormat.Encode(disk).Bytes,
            ".dmk" => DmkFormat.Write(disk),
            _ => sectors
        };

        IEditableVolume volume = (IEditableVolume)Read(image).Volumes.Should().ContainSingle().Subject;
        byte[] written = volume.Write("A.COM", [1, 2, 3]);
        Read(written).Volumes[0].Read("A.COM").Should().Equal(1, 2, 3);

        MediaReading Read(byte[] bytes) => MediaRecognizer.Read(bytes, extension).Should().ContainSingle().Subject;
    }

    /// <summary>
    ///  An Atari ST's disk of the same size stays the Atari's, and an IBM PC's in a file with the Atari's extension is
    ///  taken for one.
    /// </summary>
    [TestMethod]
    public void AtariDisksStayAtaris()
    {
        byte[] atari = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "atarist"), ".st");
        MediaRecognizer.Read(atari, ".st")[0].Format.Should().Be("ST");
        MediaRecognizer.Read(atari)[0].Format.Should().Be("ST");
        byte[] pc = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-720"), ".img");
        MediaRecognizer.Read(pc, ".st")[0].Format.Should().Be("ST");

        byte[] tracks = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "atarist"), ".dmk");
        ImageFormatter.Kinds(tracks, ".dmk")[0].Id.Should().Be("atarist");
    }

    /// <summary>
    ///  An Atari ST's disk with more tracks than an IBM PC's is still read by its tracks in a file with the PC's extension.
    /// </summary>
    /// <param name="cylinders">The cylinders.</param>
    /// <param name="sectors">The sectors on a track.</param>
    [TestMethod]
    [DataRow(82, 9)]
    [DataRow(80, 10)]
    public void LongerAtariDisksRead(int cylinders, int sectors)
    {
        byte[] atari = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "atarist"), ".st");
        byte[] image = [.. atari, .. new byte[(cylinders * 2 * sectors * SectorSize) - atari.Length]];
        image[0x18] = (byte)sectors;
        MediaRecognizer.Read(image, ".img")[0].Format.Should().Be("ST");
    }

    /// <summary>
    ///  Images convert to an IBM PC's and back, whether or not a file system reads on the disk, and a Kaypro's disk is
    ///  still written as its own.
    /// </summary>
    [TestMethod]
    public void ImagesConvert()
    {
        // A game's disk that starts without MS-DOS.
        byte[] image = Image(40, 2, 9);
        MediaReading reading = MediaRecognizer.Read(image, ".img").Should().ContainSingle().Subject;
        RawDisk.Open(image, ".img").Format.Should().Be("PC");
        ImageConverter.All(image, ".img", reading).Select(target => target.Format).Should().Contain(["DMK", "IMD", "HFE"]).And.NotContain("IMG");
        byte[] dmk = ImageConverter.Convert(image, ".img", reading, "dmk").Image.Bytes;
        ConvertedImage back = ImageConverter.Convert(dmk, ".dmk", MediaRecognizer.Read(dmk, ".dmk")[0], "img");
        (back.Format, back.Extension).Should().Be(("PC", "img"));
        back.Image.Bytes.Should().Equal(image);
        ImageConverter.Convert(dmk, ".dmk", MediaRecognizer.Read(dmk, ".dmk")[0], ".ima").Image.Bytes.Should().Equal(image);

        // A track more than an IBM PC's is lost, and the rest is still written as one.
        FloppyDisk longer = PcDiskFormat.Read(image);
        longer.Add(40, 0, new(40, 0, 1, new byte[SectorSize], doubleDensity: true));
        dmk = DmkFormat.Write(longer);
        ConvertedImage cut = ImageConverter.Convert(dmk, ".dmk", MediaRecognizer.Read(dmk, ".dmk")[0], "img");
        cut.Format.Should().Be("PC");
        cut.Image.Bytes.Should().Equal(image);
        cut.Image.Losses.Should().ContainSingle();

        byte[] kaypro = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-kaypro4"), ".dmk");
        ImageConverter.Convert(kaypro, ".dmk", MediaRecognizer.Read(kaypro, ".dmk")[0], "img").Format.Should().Be("IMG");
    }

    /// <summary>
    ///  A drive that saves <c>.ima</c> files saves an <c>.img</c> as an IBM PC's, and another as a Kaypro's.
    /// </summary>
    [TestMethod]
    public void ExtensionsHaveCodecs()
    {
        FloppyImageCodec.For(".img", ["img", "ima", "dmk"])?.Format.Should().Be("PC");
        FloppyImageCodec.For(".ima", ["img", "ima", "dmk"])?.Format.Should().Be("PC");
        FloppyImageCodec.For(".img", ["img", "dmk"])?.Format.Should().Be("IMG");
        byte[] image = Image(80, 2, 15);
        MediumSnapshot snapshot = PcDiskFormat.Read(image).Snapshot();
        FloppyImageCodec.ForImage("PC", image)?.Encode(snapshot).Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  The disks that Tandy's MS-DOS wrote read, with the sizes that it gives them.
    /// </summary>
    /// <param name="name">The image.</param>
    /// <param name="total">The clusters.</param>
    /// <param name="file">A file it has.</param>
    [TestMethod]
    [TestCategory("Integration")]
    [DataRow("msdos320-disk1.img", 354, "COMMAND.COM")]
    [DataRow("msdos-gwbasic-720k.img", 713, "COMMAND.COM")]
    public void TandysDisksRead(string name, int total, string file)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_TANDY1000_MEDIA");
        if (folder is null)
        {
            Assert.Inconclusive("Set RETROCORE_TANDY1000_MEDIA to the folder with the disk images.");
        }

        byte[] image = File.ReadAllBytes(Path.Join(folder, name));
        MediaReading reading = MediaRecognizer.Read(image, ".img").Should().ContainSingle().Subject;
        reading.Format.Should().Be("PC");
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Subject;
        volume.Space?.Total.Should().Be(total);
        volume.Problems.Should().BeEmpty();
        volume.List().Should().Contain(entry => entry.Name == file);
    }

    // Sectors that start with their place on the disk, and no shape in the first.
    private static byte[] Image(int cylinders, int sides, int sectors)
    {
        byte[] image = new byte[cylinders * sides * sectors * SectorSize];
        for (int index = 0; index < image.Length / SectorSize; index++)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(index * SectorSize), (ushort)index);
        }

        return image;
    }

    private static void Describe(byte[] image, int total, int sectors, int sides)
    {
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x13), (ushort)total);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x18), (ushort)sectors);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x1A), (ushort)sides);
    }
}
