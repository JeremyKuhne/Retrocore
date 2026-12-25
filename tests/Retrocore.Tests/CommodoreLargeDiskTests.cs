// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files of the disks of a 1581, with its partitions, and of an 8050 and an 8250.
/// </summary>
[TestClass]
public sealed class CommodoreLargeDiskTests
{
    private const int TrackSectors = 40;
    private const int SectorSize = 256;

    /// <summary>
    ///  A sector that is written through the map changes nothing else on the disk.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">Its extension.</param>
    [TestMethod]
    [DataRow("commodore-1581", ".d81")]
    [DataRow("commodore-8050", ".d80")]
    [DataRow("commodore-8250", ".d82")]
    public void AWrittenSectorChangesNothingElse(string kind, string extension)
    {
        byte[] image = Blank(kind, extension).Write("FILE", Bytes(5000));
        ISectorVolume volume = (ISectorVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
        SectorMap map = volume.Map();
        map.Sectors.Where(use => use.Problem is not null).Should().BeEmpty();
        int place = Enumerable.Range(0, map.Sectors.Count).First(index => map.Sectors[index].Files.Contains("FILE"));
        byte[] written = [.. volume.ReadSector(place).Select(value => (byte)~value)];
        byte[] changed = volume.WriteSector(place, written);
        changed.AsSpan(place * 256, 256).SequenceEqual(written).Should().BeTrue();
        written.Length.Should().Be(256);
        Enumerable.Range(0, image.Length).Count(at => image[at] != changed[at]).Should().Be(256);
    }

    /// <summary>
    ///  Files are written until the disk is full, read back, deleted and recovered, and nothing is ever wrong with the disk.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="blocks">The blocks that it has for files, as the drive's own new disk lists them.</param>
    [TestMethod]
    [DataRow("commodore-1581", ".d81", 3160)]
    [DataRow("commodore-1581", ".dmk", 3160)]
    [DataRow("commodore-1581", ".imd", 3160)]
    [DataRow("commodore-8050", ".d80", 2052)]
    [DataRow("commodore-8250", ".d82", 4133)]
    public void FilesFillTheDisk(string id, string extension, int blocks)
    {
        IRecoverableVolume volume = Blank(id, extension);
        volume.Name.Should().Be("WORK");
        volume.Space.Should().Be(new VolumeSpace(blocks, blocks, 254, "blocks"));
        byte[] large = Bytes(1500 * 254);
        volume = Open(volume.Write("LARGE", large), extension);
        byte[] rest = Bytes((blocks - 1500) * 254);
        volume.Invoking(each => each.Write("REST", [.. rest, 1])).Should().Throw<IOException>().WithMessage("*full*");
        volume = Open(volume.Write("REST", rest), extension);
        volume.Space?.Free.Should().Be(0);
        volume.Read("LARGE").Should().Equal(large);
        volume.Read("REST").Should().Equal(rest);
        volume.Map().Sectors.Count(use => use.Files.Count != 0).Should().Be(blocks);

        volume = Open(volume.Delete("LARGE"), extension);
        volume.Space?.Free.Should().Be(1500);
        DeletedFile deleted = volume.Deleted().Should().ContainSingle().Subject;
        volume = Open(volume.Recover(deleted), extension);
        volume.Read("LARGE").Should().Equal(large);
        Open(volume.SetLocked("LARGE", locked: true), extension).List()[0].Locked.Should().BeTrue();
    }

    /// <summary>
    ///  A new disk has the bytes that the drive's DOS writes.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="sector">A sector.</param>
    /// <param name="at">A place in it.</param>
    /// <param name="bytes">What is there, in hexadecimal.</param>
    [TestMethod]
    [DataRow("commodore-1581", ".d81", "40/0", 0, "28 03 44 00 57 4F 52 4B A0")]
    [DataRow("commodore-1581", ".d81", "40/0", 24, "A0 33 44 A0 A0 00")]
    [DataRow("commodore-1581", ".d81", "40/1", 0, "28 02 44 BB")]
    [DataRow("commodore-1581", ".d81", "40/1", 6, "C0 00 00 00 00 00 00 00 00 00 28 FF FF FF FF FF 28")]
    [DataRow("commodore-1581", ".d81", "40/1", 250, "24 F0 FF FF FF FF")]
    [DataRow("commodore-1581", ".d81", "40/2", 0, "00 FF 44 BB")]
    [DataRow("commodore-1581", ".d81", "40/3", 0, "00 FF 00")]
    [DataRow("commodore-8050", ".d80", "39/0", 0, "26 00 43 00 00 00 57 4F 52 4B A0")]
    [DataRow("commodore-8050", ".d80", "39/0", 26, "A0 32 43 A0 A0 A0 A0 00")]
    [DataRow("commodore-8050", ".d80", "38/0", 0, "26 03 43 00 01 33 1D FF FF FF 1F")]
    [DataRow("commodore-8050", ".d80", "38/0", 191, "1B F6 FF FF 1F 1B FC FF FF 1F")]
    [DataRow("commodore-8050", ".d80", "38/3", 0, "27 01 43 00 33 4E 1B FF FF FF 07")]
    [DataRow("commodore-8250", ".d82", "38/3", 0, "26 06 43 00 33 65 1B FF FF FF 07")]
    [DataRow("commodore-8250", ".d82", "38/9", 0, "27 01 43 00 97 9B 17 FF FF 7F 00")]
    public void ANewDiskIsAsTheDriveMakesIt(string id, string extension, string sector, int at, string bytes)
    {
        RawDisk disk = RawDisk.Open(NewImage.Create(Kind(id), extension, "WORK"), extension);
        byte[] expected = System.Convert.FromHexString(bytes.Replace(" ", ""));
        disk.ReadSector(disk.Find(sector)).AsSpan(at, expected.Length).ToArray().Should().Equal(expected);
    }

    /// <summary>
    ///  A directory grows past its first sector, and is all read.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="most">The files that its directory's track has room for.</param>
    [TestMethod]
    [DataRow("commodore-1581", ".d81", 296)]
    [DataRow("commodore-8050", ".d80", 224)]
    public void TheDirectoryGrows(string id, string extension, int most)
    {
        IRecoverableVolume volume = Blank(id, extension);
        for (int file = 0; file < most; file++)
        {
            volume = Reading(volume.Write($"F{file}", [(byte)file]), extension);
        }

        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.List().Should().HaveCount(most);
        volume.Read("F100").Should().Equal(100);
        volume.Invoking(full => full.Write("MORE", [1])).Should().Throw<IOException>().WithMessage("*directory is full*");
    }

    /// <summary>
    ///  A partition with a directory is a volume of its own, whose files change without the rest of the disk, and in the
    ///  disk's own it is one entry with all of its sectors.
    /// </summary>
    [TestMethod]
    public void APartitionHasFilesOfItsOwn()
    {
        byte[] image = Partitioned();
        List<IMediaVolume> volumes = Volumes(image, 2);
        IRecoverableVolume root = (IRecoverableVolume)volumes[0];
        IRecoverableVolume inner = (IRecoverableVolume)volumes[1];
        VolumeCheck.Check(root).Should().BeEmpty();
        VolumeCheck.Check(inner).Should().BeEmpty();
        root.Space?.Free.Should().Be(3160 - 120);
        MediaFile entry = root.List().Should().ContainSingle().Subject;
        (entry.Name, entry.Type, entry.Sectors, entry.Problem).Should().Be(("PART", "CBM", 120, null));
        root.Read("PART").Should().Equal(image[(9 * TrackSectors * SectorSize)..(12 * TrackSectors * SectorSize)]);

        inner.Name.Should().Be("INSIDE");
        inner.Space.Should().Be(new VolumeSpace(80, 80, 254, "blocks"));
        byte[] contents = Bytes(80 * 254);
        inner.Invoking(full => full.Write("FILE", [.. contents, 1])).Should().Throw<IOException>().WithMessage("*full*");
        byte[] changed = inner.Write("FILE", contents);
        volumes = Volumes(changed, 2);
        volumes[1].Read("FILE").Should().Equal(contents);
        volumes[1].Space?.Free.Should().Be(0);
        volumes[0].Space?.Free.Should().Be(3160 - 120);
        ((ISectorVolume)volumes[1]).Map().Sectors.Count(use => use.Kind == SectorKind.Outside).Should().Be(77 * TrackSectors);
        int[] outside = [.. Enumerable.Range(0, changed.Length).Where(at => at / (TrackSectors * SectorSize) is < 9 or > 11)];
        outside.Should().OnlyContain(at => changed[at] == image[at]);

        // Deleting it frees its sectors, and it is not written over as a file.
        root.Invoking(volume => volume.Write("PART", [1], overwrite: true)).Should().Throw<NotSupportedException>().WithMessage("*partition*");
        IMediaVolume alone = Volumes(root.Delete("PART"), 1)[0];
        alone.Space?.Free.Should().Be(3160);
        alone.List().Should().BeEmpty();
    }

    /// <summary>
    ///  A partition that several entries lead to is one volume, and in a format that is only read no volume can be changed.
    /// </summary>
    [TestMethod]
    public void APartitionIsReadOnce()
    {
        byte[] image = Partitioned();
        Span<byte> directory = image.AsSpan(Offset(40, 3), SectorSize);
        directory[2..32].CopyTo(directory[34..]);
        Volumes(image, 2);

        IReadOnlyList<IMediaVolume> read = CommodoreVolumes.Read(image, Drive1581Layout.Disk, _ => false, save: null);
        read.Should().HaveCount(2).And.NotContain(volume => volume is IEditableVolume);
    }

    /// <summary>
    ///  A partition that has no directory is only its sectors, and one that says it leaves the disk has a problem.
    /// </summary>
    [TestMethod]
    public void APartitionWithoutADirectoryIsItsSectors()
    {
        byte[] image = Partitioned(blocks: 119);
        IMediaVolume volume = Volumes(image, 1)[0];
        volume.Read("PART").Should().HaveCount(119 * SectorSize);

        image = Partitioned(track: 79);
        Volumes(image, 1)[0].List()[0].Problem.Should().Contain("leave the disk");
    }

    /// <summary>
    ///  A large relative file's side sectors are in groups, which a sector of their own leads to. All are the file's, and are
    ///  free once it is deleted.
    /// </summary>
    [TestMethod]
    public void ARelativeFilesSideSectorsAreInGroups()
    {
        IRecoverableVolume blank = Blank("commodore-1581", ".d81");
        IRecoverableVolume volume = Open(blank.Write("DATA", Bytes(254 * 3), new("SEQ")), ".d81");
        byte[] image = volume.Write("SIDES", Bytes(254 * 3), new("SEQ"));

        // The second file's three sectors become the first's: one that leads to two groups of one each.
        Span<byte> directory = image.AsSpan(Offset(40, 3), SectorSize);
        (byte track, byte sector) = (directory[32 + 3], directory[32 + 4]);
        Span<byte> super = image.AsSpan(Offset(track, sector), SectorSize);
        (byte secondTrack, byte secondSector) = (super[0], super[1]);
        Span<byte> second = image.AsSpan(Offset(secondTrack, secondSector), SectorSize);
        (byte thirdTrack, byte thirdSector) = (second[0], second[1]);
        super.Clear();
        ((byte[])[secondTrack, secondSector, 0xFE, secondTrack, secondSector, thirdTrack, thirdSector]).CopyTo(super);
        second.Clear();
        directory[2] = 0x84;
        directory[0x15] = track;
        directory[0x16] = sector;
        directory[0x17] = 100;
        directory[0x1E] = 6;
        directory[32 + 2] = 0;

        volume = Open(image, ".d81");
        volume.Map().Sectors.Count(use => use.Files.Contains("DATA")).Should().Be(6);
        volume = Open(volume.Delete("DATA"), ".d81");
        volume.Space?.Free.Should().Be(3160);
        volume.Deleted().Should().ContainSingle(file => file.Name == "DATA" && file.Type == "REL");
    }

    /// <summary>
    ///  A disk of the 1581 is the same in each format that holds it, with its sides where the drive's heads are.
    /// </summary>
    [TestMethod]
    public void ADiskConverts()
    {
        byte[] image = Blank("commodore-1581", ".d81").Write("FILE", Bytes(20000));
        MediaReading reading = MediaRecognizer.Read(image, ".d81")[0];
        IReadOnlyList<ConvertedImage> others = ImageConverter.All(image, ".d81", reading);
        others.Select(other => other.Format).Should().Equal("DMK", "IMD", "HFE");
        foreach (ConvertedImage other in others)
        {
            other.Image.Losses.Should().BeEmpty();
            FloppyDisk disk = other.Format switch
            {
                "DMK" => DmkFormat.Read(other.Image.Bytes),
                "IMD" => ImdFormat.Read(other.Image.Bytes),
                _ => HfeFormat.Read(other.Image.Bytes)
            };

            disk.Track(39, 1).Select(sector => (sector.Track, sector.Side, sector.Sector))
                .Should().Equal(Enumerable.Range(1, 10).Select(sector => ((byte)39, (byte)0, (byte)sector)));

            MediaReading read = MediaRecognizer.Read(other.Image.Bytes, other.Extension).Should().ContainSingle().Subject;
            read.Volumes.Should().ContainSingle().Which.Read("FILE").Should().Equal(Bytes(20000));
            ConvertedImage back = ImageConverter.Convert(other.Image.Bytes, other.Extension, read, "D81");
            back.Image.Losses.Should().BeEmpty();
            back.Image.Bytes.Should().Equal(image);
        }
    }

    /// <summary>
    ///  What a D81 cannot hold of a disk is named, and the disk reads whichever side its sectors are on.
    /// </summary>
    [TestMethod]
    public void LossesAreNamed()
    {
        FloppyDisk made = D81Format.Read(NewImage.Create(Kind("commodore-1581"), ".d81", "WORK"));
        FloppyDisk disk = new();
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in made.Tracks())
        {
            foreach (FloppySector sector in sectors.Where(sector => cylinder != 5 || sector.Sector != 3))
            {
                disk.Add(cylinder, 1 - side, sector);
            }
        }

        disk.Add(7, 0, new(7, 0, 11, new byte[512], doubleDensity: true));
        byte[] dmk = DmkFormat.Write(disk);
        MediaRecognizer.Read(dmk, ".dmk")[0].Volumes.Should().ContainSingle().Which.Name.Should().Be("WORK");
        D81Format.Encode(DmkFormat.Read(dmk)).Losses.Should().Equal(
            "Sectors that are missing or have no data, which are written as zeros, on track 5.",
            "Sectors on the other side from a 1581's, on tracks 0-79.",
            "Sectors that a 1581's disk does not have, on track 7.");
    }

    /// <summary>
    ///  A sector that a D81's codes mark damaged is named, spoils its file, and is damaged on the disk.
    /// </summary>
    [TestMethod]
    public void ADamagedSectorIsNamed()
    {
        byte[] codes = [.. Enumerable.Repeat((byte)1, 3200)];
        codes[(38 * TrackSectors) + 1] = 5;
        byte[] image = [.. Blank("commodore-1581", ".d81").Write("FILE", Bytes(1000)), .. codes];
        MediaReading reading = MediaRecognizer.Read(image, ".d81")[0];
        reading.Format.Should().Be("D81");
        reading.Notes.Should().ContainSingle().Which.Should().StartWith("Track 39, sector 1 is marked damaged");
        reading.Volumes[0].List()[0].Problem.Should().Contain("did not read");
        D81Format.Read(image).Track(38, 1).Where(sector => sector.CrcError).Should().ContainSingle().Which.Sector.Should().Be(1);

        // A sector that is written is good again.
        RawDisk disk = RawDisk.Open(image, ".d81");
        byte[] mended = disk.WriteSector(disk.Find("39/1"), new byte[SectorSize]);
        MediaRecognizer.Read(mended, ".d81")[0].Notes.Should().BeEmpty();
    }

    /// <summary>
    ///  A disk formats again as itself, and an 800K image that is no 1581's has sectors by its extension.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("commodore-1581", ".d81")]
    [DataRow("commodore-1581", ".dmk")]
    [DataRow("commodore-8050", ".d80")]
    [DataRow("commodore-8250", ".d82")]
    public void ADiskIsFormattedAgain(string id, string extension)
    {
        byte[] image = Blank(id, extension).Write("FILE", Bytes(5000));
        ImageFormatter.Kinds(image, extension)[0].Id.Should().Be(id);
        IRecoverableVolume again = Open(ImageFormatter.Format(image, extension), extension);
        again.List().Should().BeEmpty();
        again.Name.Should().Be("WORK");

        if (extension == ".dmk") { return; }
        RawDisk empty = RawDisk.Open(new byte[image.Length], extension);
        empty.Format.Should().Be(extension[1..].ToUpperInvariant());
        empty.Sectors.Should().HaveCount(image.Length / SectorSize);
        if (id == "commodore-1581")
        {
            // The disk's own name cannot be typed for a new one, and a partition's is not the disk's.
            byte[] partitioned = Partitioned();
            "MY DISK"u8.CopyTo(partitioned.AsSpan(Offset(40, 0) + 4));
            Open(ImageFormatter.Format(partitioned, extension), extension).Name.Should().Be("BLANK");
        }

        string[] kinds = id == "commodore-1581" ? [id, "cpm-c128-1581"] : [id];
        ImageFormatter.Kinds(new byte[image.Length], extension).Select(kind => kind.Id).Should().Equal(kinds);
    }

    /// <summary>
    ///  An 8050's disk that an 8250 formatted has two more sectors of the table of what is free, which are its own.
    /// </summary>
    [TestMethod]
    public void AnotherDrivesTableIsFollowed()
    {
        byte[] image = NewImage.Create(Kind("commodore-8050"), ".d80", "WORK");
        RawDisk disk = RawDisk.Open(image, ".d80");
        byte[] map = disk.ReadSector(disk.Find("38/3"));
        ((byte[])[38, 6]).CopyTo(map, 0);
        map[5] = 101;
        disk = RawDisk.Open(disk.WriteSector(disk.Find("38/3"), map), ".d80");
        byte[] third = new byte[SectorSize];
        ((byte[])[38, 9, (byte)'C', 0, 101, 151]).CopyTo(third, 0);
        disk = RawDisk.Open(disk.WriteSector(disk.Find("38/6"), third), ".d80");
        ((byte[])[39, 1, (byte)'C', 0, 151, 155]).CopyTo(third, 0);
        image = disk.WriteSector(disk.Find("38/9"), third);
        IRecoverableVolume volume = Reading(image, ".d80");
        volume.Space?.Total.Should().Be(2050);
        volume.Map().Sectors.Count(use => use.Kind == SectorKind.Directory).Should().Be(29 + 4);
    }

    /// <summary>
    ///  An 8250's table is its own, even where a damaged link does not lead to all of it.
    /// </summary>
    [TestMethod]
    public void ADamaged8250sTableIsKept()
    {
        RawDisk disk = RawDisk.Open(NewImage.Create(Kind("commodore-8250"), ".d82", "WORK"), ".d82");
        byte[] map = disk.ReadSector(disk.Find("38/3"));
        ((byte[])[39, 1]).CopyTo(map, 0);
        IRecoverableVolume volume = Open(disk.WriteSector(disk.Find("38/3"), map), ".d82");
        volume.Map().Sectors.Count(use => use.Kind == SectorKind.Directory).Should().Be(29 + 4);
    }

    // A 1581's disk with a partition of some tracks, which when it can have a directory has an empty one.
    private static byte[] Partitioned(byte track = 10, int blocks = 120)
    {
        byte[] image = NewImage.Create(Kind("commodore-1581"), ".d81", "ROOT");
        byte[] header = image[Offset(40, 0)..Offset(40, 4)];
        Span<byte> directory = image.AsSpan(Offset(40, 3), SectorSize);
        directory[2] = 0x85;
        directory[3] = track;
        directory[4] = 0;
        directory.Slice(5, 16).Fill(0xA0);
        "PART"u8.CopyTo(directory[5..]);
        directory[0x1E] = (byte)blocks;
        directory[0x1F] = (byte)(blocks >> 8);
        for (int index = 0; index < blocks; index++)
        {
            int at = ((track - 1) * TrackSectors) + index;
            if (at >= 3200) { break; }
            Span<byte> map = Map(image, 40, (at / TrackSectors) + 1);
            map[0]--;
            map[1 + (at % TrackSectors / 8)] &= (byte)~(1 << (at % 8));
        }

        if (blocks != 120 || track != 10) { return image; }

        // Its own first track has the same as track 40, and says that nothing outside of it is free.
        header.CopyTo(image, Offset(track, 0));
        image[Offset(track, 0)] = track;
        image[Offset(track, 1)] = track;
        "INSIDE"u8.CopyTo(image.AsSpan(Offset(track, 0) + 4));
        for (int each = 1; each <= 80; each++)
        {
            Span<byte> map = Map(image, track, each);
            map.Clear();
            if (each < track || each > track + 2) { continue; }
            map[0] = (byte)(each == track ? 36 : 40);
            map[1..].Fill(0xFF);
            if (each == track) { map[1] = 0xF0; }
        }

        return image;
    }

    private static Span<byte> Map(byte[] image, int directory, int track) =>
        image.AsSpan(Offset(directory, track > 40 ? 2 : 1) + 16 + ((track - 1) % 40 * 6), 6);

    private static int Offset(int track, int sector) => (((track - 1) * TrackSectors) + sector) * SectorSize;

    private static byte[] Bytes(int count) => [.. Enumerable.Range(0, count).Select(value => (byte)((value * 7) + (value >> 8)))];

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static IRecoverableVolume Blank(string id, string extension) => Open(NewImage.Create(Kind(id), extension, "WORK"), extension);

    private static List<IMediaVolume> Volumes(byte[] image, int count) =>
        MediaRecognizer.Read(image, ".d81").Should().ContainSingle().Subject.Volumes.Should().HaveCount(count).And.Subject.ToList();

    private static IRecoverableVolume Reading(byte[] image, string extension) => (IRecoverableVolume)MediaRecognizer.Read(image, extension)
        .Should().ContainSingle().Subject.Volumes.Should().ContainSingle().Subject;

    // Reads a disk that has nothing wrong with it.
    private static IRecoverableVolume Open(byte[] image, string extension)
    {
        IRecoverableVolume volume = Reading(image, extension);
        VolumeCheck.Check(volume).Should().BeEmpty();
        return volume;
    }
}
