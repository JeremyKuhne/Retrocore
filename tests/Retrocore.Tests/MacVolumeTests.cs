// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's volumes, MFS and HFS, list and read their files' two forks, in each image that holds them.
/// </summary>
[TestClass]
public class MacVolumeTests
{
    private const int BlockSize = 512;
    private const int AllocationSize = 1024;
    private const int FirstAllocationBlock = 16;
    private const uint Modified = 0xA1B2C3D4;

    private static readonly byte[] s_long = [.. Enumerable.Range(0, 9 * AllocationSize).Select(index => (byte)(index * 7))];

    /// <summary>
    ///  An MFS volume lists its files with the Finder's types, and follows a fork through the block map.
    /// </summary>
    [TestMethod]
    public void MfsReads()
    {
        IMediaVolume volume = Single(Mfs(), "img", "Macintosh blocks");
        volume.FileSystem.Should().Be("MFS");
        volume.Name.Should().Be("Café");
        volume.Space.Should().Be(new VolumeSpace(80, 100, AllocationSize, "blocks"));
        volume.Problems.Should().BeEmpty();
        DateTime modified = new DateTime(1904, 1, 1).AddSeconds(Modified);
        volume.List().Should().Equal(
            new MediaFile("Paint", "Paint", "APPL MPNT", 1500, Sectors: 3, Locked: true, Modified: modified, ResourceLength: 3),
            new MediaFile("In/Out", "In:Out", "TEXT EDIT", 2, Sectors: 1, Hidden: true, Modified: modified, ResourceLength: 0));

        volume.Read("paint").Should().Equal(s_long[..1500]);
        HostFile text = volume.Export("In:Out");
        text.Name.Should().Be("In%2FOut");
        text.Contents.Should().Equal("Hi"u8.ToArray());
        Action directory = () => volume.List("Paint");
        directory.Should().Throw<FileNotFoundException>();
        Action missing = () => volume.Read("None");
        missing.Should().Throw<FileNotFoundException>();
    }

    /// <summary>
    ///  An exact copy is MacBinary II: the header's fields, then the two forks, each filled to 128 bytes.
    /// </summary>
    [TestMethod]
    public void CopiesAreMacBinary()
    {
        HostFile copy = Single(Mfs(), "img", "Macintosh blocks").Export("Paint");
        copy.Name.Should().Be("Paint.bin");
        byte[] bytes = copy.Contents;
        bytes.Should().HaveCount(128 + 1536 + 128);
        bytes[..2].Should().Equal(0, 5);
        Encoding.ASCII.GetString(bytes, 2, 5).Should().Be("Paint");
        Encoding.ASCII.GetString(bytes, 65, 8).Should().Be("APPLMPNT");

        // The flags' bytes apart, the icon's place and window, and the lock.
        bytes[73].Should().Be(0x21);
        bytes[101].Should().Be(0x43);
        bytes[75..81].Should().Equal(1, 2, 3, 4, 5, 6);
        bytes[81].Should().Be(1);
        BinaryPrimitives.ReadInt32BigEndian(bytes.AsSpan(83)).Should().Be(1500);
        BinaryPrimitives.ReadInt32BigEndian(bytes.AsSpan(87)).Should().Be(3);
        BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(91)).Should().Be(Modified - 1);
        BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(95)).Should().Be(Modified);
        bytes[122..124].Should().Equal(129, 129);
        bytes[128..1628].Should().Equal(s_long[..1500]);
        bytes[(128 + 1536)..(128 + 1536 + 4)].Should().Equal(9, 8, 7, 0);

        // The CRC of a header and its own CRC is 0.
        int crc = 0;
        foreach (byte value in bytes[..126])
        {
            crc ^= value << 8;
            for (int bit = 0; bit < 8; bit++) { crc = ((crc << 1) ^ ((crc & 0x8000) != 0 ? 0x1021 : 0)) & 0xFFFF; }
        }

        crc.Should().Be(0);
        BinaryPrimitives.ReadUInt16BigEndian(bytes.AsSpan(124)).Should().NotBe(0);
    }

    /// <summary>
    ///  A fork whose blocks end too soon marks its file, and leaves the others.
    /// </summary>
    [TestMethod]
    public void MfsDamageStaysInItsFile()
    {
        byte[] image = Mfs();

        // The map says that the block after the data fork's first is a free one.
        SetMap(image, 2, 0);
        IMediaVolume volume = Single(image, "img", "Macintosh blocks");
        volume.List()[0].Problem.Should().StartWith("Its data fork doesn't read:");
        Action read = () => volume.Read("Paint");
        read.Should().Throw<InvalidDataException>();
        volume.Read("In:Out").Should().Equal("Hi"u8.ToArray());

        // A map that leads back ends with the fork's length, and a wrong count of files is the volume's problem.
        SetMap(image, 2, 2);
        image[(2 * BlockSize) + 13] = 3;
        volume = Single(image, "img", "Macintosh blocks");
        volume.Read("Paint").Should().HaveCount(1500);
        volume.Problems.Should().HaveCount(2);
        volume.Problems[0].Should().Contain("3 files");
        volume.Problems[1].Should().Be("Paint has a block twice.");

        // An image that ends within the volume's information has no volume.
        MediaRecognizer.Read(Mfs()[..(3 * BlockSize - 1)], "img")[0].Volumes.Should().BeEmpty();

        // Any one byte of the volume's information, map or directory, wrong, throws nothing.
        byte[] whole = Mfs();
        for (int index = 2 * BlockSize; index < 5 * BlockSize; index++) { Try(whole, index); }
    }

    /// <summary>
    ///  An HFS volume lists its directories, in the catalog's order, and reads a file from more extents than its record
    ///  has.
    /// </summary>
    [TestMethod]
    public void HfsReads()
    {
        IMediaVolume volume = Single(Hfs(), "img", "Macintosh blocks");
        volume.FileSystem.Should().Be("HFS");
        volume.Name.Should().Be("Disk");
        volume.Space.Should().Be(new VolumeSpace(60, 100, AllocationSize, "blocks"));
        volume.Problems.Should().BeEmpty();
        volume.List().Select(file => (file.Path, file.Type, file.IsDirectory))
            .Should().Equal(("Folder", "DIR", true), ("Top", "TEXT EDIT", false));

        volume.List("folder").Select(file => (file.Path, file.Length, file.ResourceLength, file.Sectors))
            .Should().Equal(("Folder/Long", 9L * AllocationSize, 0L, 9));

        volume.Read("Folder/Long").Should().Equal(s_long);
        volume.Read("top").Should().Equal("Hi"u8.ToArray());
        Action directory = () => volume.Read("Folder");
        directory.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  The same volume reads in a DiskCopy image and in both kinds of partitioned disk.
    /// </summary>
    [TestMethod]
    public void EveryContainerReads()
    {
        byte[] volume = Hfs();
        byte[] floppy = new byte[800 * BlockSize];
        volume.CopyTo(floppy, 0);
        Single(DiskCopyImage.Create("Disk", floppy, [], 0x02).ToImage(), "dc42", "DiskCopy 4.2").Name.Should().Be("Disk");

        // Raw blocks take the other formats, whatever their extension.
        foreach (string extension in (ReadOnlySpan<string>)["img", "po"])
        {
            MediaReading raw = MediaRecognizer.Read(floppy, extension).Should().ContainSingle().Which;
            DiskCopyImage copy = DiskCopyImage.Load(ImageConverter.Convert(floppy, extension, raw, "dc42").Image.Bytes);
            copy.Name.Should().Be("Disk");
            copy.Data.ToArray().Should().Equal(floppy);
            byte[] contained = ImageConverter.Convert(floppy, extension, raw, "2mg").Image.Bytes;
            Single(contained, "2mg", "2MG").Read("Top").Should().Equal("Hi"u8.ToArray());
        }

        // So do a 720K and a 1.4 MB disk.
        foreach (int blocks in (ReadOnlySpan<int>)[1440, 2880])
        {
            byte[] mfm = new byte[blocks * BlockSize];
            volume.CopyTo(mfm, 0);
            MediaReading raw = MediaRecognizer.Read(mfm, "img").Should().ContainSingle().Which;
            byte[] copy = ImageConverter.Convert(mfm, "img", raw, "dc42").Image.Bytes;
            Single(copy, "dc42", "DiskCopy 4.2").Read("Top").Should().Equal("Hi"u8.ToArray());
            MediaReading reading = MediaRecognizer.Read(copy, "dc42").Should().ContainSingle().Which;
            ImageConverter.Convert(copy, "dc42", reading, "po").Image.Bytes.Should().Equal(mfm);
        }

        // A change to a file leaves the rest of the DiskCopy image, such as its name.
        byte[] large = new byte[2880 * BlockSize];
        NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "mac800"), ".img", "Work").CopyTo(large, 0);
        large = ImageConverter.Convert(large, "img", MediaRecognizer.Read(large, "img")[0], "dc42").Image.Bytes;
        byte[] changed = ((IEditableVolume)Single(large, "dc42", "DiskCopy 4.2")).Write("New", "Hi"u8);
        changed.Length.Should().Be(large.Length);
        changed.AsSpan(0, 5).ToArray().Should().Equal("\u0004Work"u8.ToArray());
        Single(changed, "dc42", "DiskCopy 4.2").Read("New").Should().Equal("Hi"u8.ToArray());

        // What only starts as a Macintosh's hard disk does is still ProDOS's.
        byte[] proDos = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "prodos"), ".po", "WORK", 800);
        "ER"u8.CopyTo(proDos);
        byte[] wrapped = TwoImgContainer.Create((uint)(proDos.Length / BlockSize)).Wrap(proDos, locked: false);
        MediaRecognizer.Read(wrapped, "2mg")[0].Volumes.Should().ContainSingle().Which.Name.Should().Be("WORK");
        byte[] copied = DiskCopyImage.Create("WORK", proDos, [], 0x24).ToImage();
        MediaRecognizer.Read(copied, "dc42")[0].Volumes.Should().ContainSingle().Which.Name.Should().Be("WORK");

        const int Start = 8;
        byte[] disk = new byte[(Start * BlockSize) + volume.Length + BlockSize];
        disk[0] = (byte)'E';
        disk[1] = (byte)'R';
        volume.CopyTo(disk, Start * BlockSize);
        for (int block = 1; block <= 2; block++)
        {
            Span<byte> entry = disk.AsSpan(block * BlockSize);
            "PM"u8.CopyTo(entry);
            BinaryPrimitives.WriteInt32BigEndian(entry[4..], 2);
            BinaryPrimitives.WriteInt32BigEndian(entry[8..], block == 1 ? 1 : Start);
            BinaryPrimitives.WriteInt32BigEndian(entry[12..], block == 1 ? 2 : volume.Length / BlockSize);
        }

        Single(disk, "hda", "Macintosh blocks").Read("Folder/Long").Should().Equal(s_long);

        Span<byte> old = disk.AsSpan(BlockSize);
        old[..(2 * BlockSize)].Clear();
        "TS"u8.CopyTo(old);
        BinaryPrimitives.WriteInt32BigEndian(old[2..], Start);
        BinaryPrimitives.WriteInt32BigEndian(old[6..], volume.Length / BlockSize);
        "TFS1"u8.CopyTo(old[10..]);
        Single(disk, "hda", "Macintosh blocks").Read("Top").Should().Equal("Hi"u8.ToArray());

        // A second entry for the same blocks isn't read again.
        old.Slice(2, 12).CopyTo(old[14..]);
        MediaReading twice = MediaRecognizer.Read(disk, "hda")[0];
        twice.Volumes.Should().ContainSingle();
        twice.Notes.Should().Equal("Partition 2 is over another, so it is not read.");

        // A partition past the image's end leaves the others.
        BinaryPrimitives.WriteInt32BigEndian(old[14..], int.MaxValue);
        BinaryPrimitives.WriteInt32BigEndian(old[18..], 1);
        Single(disk, "hda", "Macintosh blocks").Name.Should().Be("Disk");
    }

    /// <summary>
    ///  Extents that are missing mark their file, a directory that leads back to itself ends, and a catalog that
    ///  doesn't read opens no volume, whichever of its bytes is wrong.
    /// </summary>
    [TestMethod]
    public void HfsDamageIsReported()
    {
        // The extents tree says that it has no leaves.
        byte[] image = Hfs();
        image.AsSpan(Place(0) + 24, 4).Clear();
        IMediaVolume volume = Single(image, "img", "Macintosh blocks");
        volume.List("Folder")[0].Problem.Should().Contain("Its blocks end before it does.");
        volume.List()[1].Problem.Should().BeNull();

        // The catalog's first leaf leads back to itself.
        image = Hfs();
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(Place(2) + BlockSize), 1);
        MediaRecognizer.Read(image, "img").Should().ContainSingle().Which.Volumes.Should().BeEmpty();

        // A directory whose name is lost gets one to be found by.
        image = Hfs();
        int folder = image.AsSpan().IndexOf("\u0006Folder"u8);
        image[folder] = 0;
        volume = Single(image, "img", "Macintosh blocks");
        Files(volume, "").Select(file => file.Path).Should().Equal("(no name)/Long", "Top");

        // A directory with the root's number, whose own files are then in none.
        image = Hfs();
        folder = image.AsSpan().IndexOf("\u0006Folder"u8);
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(folder + 8 + 6), 2);
        volume = Single(image, "img", "Macintosh blocks");
        volume.List("Folder").Should().BeEmpty();
        volume.Problems.Should().Equal(
            "1 files and directories are in no directory, so they are not listed.",
            "'Folder' has a number of another's, or of the system's.");

        // Any one byte of the volume's information or the trees, wrong, throws nothing.
        byte[] whole = Hfs();
        for (int index = 2 * BlockSize; index < 3 * BlockSize; index++) { Try(whole, index); }
        for (int index = Place(0); index < Place(4); index++) { Try(whole, index); }
    }

    /// <summary>
    ///  Every file on Apple's disks reads, and each resource fork's header leads to its map.
    /// </summary>
    /// <param name="name">The disk's image.</param>
    /// <param name="fileSystem">Its file system.</param>
    /// <param name="files">How many files it has, or 0 for the count in an HFS volume's information.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("system-1.1.img", "MFS", 10)]
    [DataRow("system-tools-2.0.img", "HFS", 0)]
    [DataRow("utilities-2.0.1.img", "HFS", 0)]
    [DataRow("system-6.0.8-system-tools.img", "HFS", 0)]
    [DataRow("system-6.0.8-printing-tools.img", "HFS", 0)]
    [DataRow("system-6.0.8-utilities-1.img", "HFS", 0)]
    [DataRow("system-6.0.8-utilities-2.img", "HFS", 0)]
    public void ApplesDisksRead(string name, string fileSystem, int files)
    {
        byte[] image = MacRoms.LoadDiskOrSkip(name).Data.ToArray();
        if (files == 0) { files = BinaryPrimitives.ReadInt32BigEndian(image.AsSpan((2 * BlockSize) + 84)); }
        IMediaVolume volume = Single(image, "img", "Macintosh blocks");
        volume.FileSystem.Should().Be(fileSystem);
        volume.Problems.Should().BeEmpty();
        List<MediaFile> all = [.. Files(volume, "")];
        all.Should().HaveCount(files);
        foreach (MediaFile file in all)
        {
            file.Problem.Should().BeNull(file.Path);
            volume.Read(file.Path).Should().HaveCount((int)(file.Length ?? -1));
            if (file.ResourceLength is null or 0) { continue; }
            byte[] copy = volume.Export(file.Path).Contents;
            Span<byte> resources = copy.AsSpan(128 + (((int)(file.Length ?? 0) + 127) / 128 * 128));

            // A resource fork starts with the places of its data and its map, and their lengths. The map follows the data.
            int map = BinaryPrimitives.ReadInt32BigEndian(resources[4..]);
            int end = map + BinaryPrimitives.ReadInt32BigEndian(resources[12..]);
            BinaryPrimitives.ReadInt32BigEndian(resources).Should().Be(256, file.Path);
            end.Should().BeLessThanOrEqualTo((int)(file.ResourceLength ?? 0), file.Path);
            (256 + BinaryPrimitives.ReadInt32BigEndian(resources[8..])).Should().Be(map, file.Path);
        }
    }

    private static IEnumerable<MediaFile> Files(IMediaVolume volume, string directory) => volume.List(directory)
        .SelectMany(file => file.IsDirectory ? Files(volume, file.Path) : [file]);

    private static void Try(byte[] whole, int index)
    {
        byte[] image = [.. whole];
        image[index] ^= 0xFF;
        foreach (IMediaVolume volume in MediaRecognizer.Read(image, "img").SelectMany(reading => reading.Volumes))
        {
            foreach (MediaFile file in Files(volume, "").Where(file => file.Problem is null))
            {
                _ = volume.Export(file.Path);
            }

            // What can be repaired is, and leaves a volume that reads.
            foreach (VolumeRepair repair in VolumeCheck.Check(volume).Select(fault => fault.Repair).OfType<VolumeRepair>())
            {
                try
                {
                    MediaRecognizer.Read(repair.Apply(volume), "img").Should().ContainSingle().Which.Volumes.Should().ContainSingle();
                }
                catch (IOException exception) when (exception.Message == "The volume is locked.") { }
            }
        }
    }

    private static IMediaVolume Single(byte[] image, string extension, string format)
    {
        MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle().Which;
        reading.Format.Should().Be(format);
        reading.Notes.Should().BeEmpty();
        return reading.Volumes.Should().ContainSingle().Which;
    }

    /// <summary>
    ///  Makes an MFS volume with two files: one whose data fork is in blocks 2 and 5 and its resource fork in 3, and one
    ///  in 4.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] Mfs()
    {
        byte[] image = new byte[(FirstAllocationBlock + 200) * BlockSize];
        Span<byte> information = image.AsSpan(2 * BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(information, 0xD2D7);
        BinaryPrimitives.WriteUInt16BigEndian(information[12..], 2);
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], 4);
        BinaryPrimitives.WriteUInt16BigEndian(information[16..], 12);
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], 100);
        BinaryPrimitives.WriteInt32BigEndian(information[20..], AllocationSize);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], FirstAllocationBlock);
        BinaryPrimitives.WriteUInt16BigEndian(information[34..], 80);
        ((ReadOnlySpan<byte>)[4, (byte)'C', (byte)'a', (byte)'f', 0x8E]).CopyTo(information[36..]);
        SetMap(image, 2, 5);
        SetMap(image, 3, 1);
        SetMap(image, 4, 1);
        SetMap(image, 5, 1);
        int length = Entry(image.AsSpan(4 * BlockSize), "Paint", "APPLMPNT\x21\x43\x01\x02\x03\x04\x05\x06", locked: true, 2, 1500, 3, 3);
        Entry(image.AsSpan((4 * BlockSize) + length), "In/Out", "TEXTEDIT\x40\0\0\0\0\0\0\0", locked: false, 4, 2, 0, 0);
        s_long.AsSpan(0, AllocationSize).CopyTo(image.AsSpan(FirstAllocationBlock * BlockSize));
        s_long.AsSpan(AllocationSize, 1500 - AllocationSize).CopyTo(image.AsSpan((FirstAllocationBlock * BlockSize) + (3 * AllocationSize)));
        ((ReadOnlySpan<byte>)[9, 8, 7]).CopyTo(image.AsSpan((FirstAllocationBlock * BlockSize) + AllocationSize));
        "Hi"u8.CopyTo(image.AsSpan((FirstAllocationBlock * BlockSize) + (2 * AllocationSize)));
        return image;

        static int Entry(Span<byte> entry, string name, string finder, bool locked, int data, int length, int resources, int resourceLength)
        {
            entry[0] = (byte)(locked ? 0x81 : 0x80);
            Encoding.Latin1.GetBytes(finder, entry[2..]);
            BinaryPrimitives.WriteInt16BigEndian(entry[22..], (short)data);
            Lengths(entry[24..], length);
            BinaryPrimitives.WriteInt16BigEndian(entry[32..], (short)resources);
            Lengths(entry[34..], resourceLength);
            BinaryPrimitives.WriteUInt32BigEndian(entry[42..], Modified - 1);
            BinaryPrimitives.WriteUInt32BigEndian(entry[46..], Modified);
            entry[50] = (byte)name.Length;
            return (51 + Encoding.Latin1.GetBytes(name, entry[51..]) + 1) & ~1;
        }
    }

    private static void SetMap(byte[] image, int block, int value)
    {
        int bit = (block - 2) * 12;
        for (int index = 0; index < 12; index++, bit++)
        {
            int at = (2 * BlockSize) + 64 + (bit / 8);
            int mask = 0x80 >> (bit % 8);
            image[at] = (byte)((value & (0x800 >> index)) != 0 ? image[at] | mask : image[at] & ~mask);
        }
    }

    // An HFS allocation block's place.
    private static int Place(int block) => (FirstAllocationBlock * BlockSize) + (block * AllocationSize);

    // An HFS volume with the extents tree in block 0, the catalog in 2 and 3, a file in 4, and a file in a directory in
    // nine blocks that are apart, so that two records of the extents tree have the places of its last six.
    private static byte[] Hfs()
    {
        byte[] image = new byte[Place(100)];
        Span<byte> information = image.AsSpan(2 * BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(information, 0x4244);
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], 3);
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], 100);
        BinaryPrimitives.WriteInt32BigEndian(information[20..], AllocationSize);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], FirstAllocationBlock);
        BinaryPrimitives.WriteUInt16BigEndian(information[34..], 60);
        "\u0004Disk"u8.CopyTo(information[36..]);
        BinaryPrimitives.WriteInt32BigEndian(information[130..], 2 * BlockSize);
        Extents(0, 1).CopyTo(information[134..]);
        BinaryPrimitives.WriteInt32BigEndian(information[146..], 4 * BlockSize);
        Extents(2, 2).CopyTo(information[150..]);

        // Blocks 10, 12, 14 and so on.
        for (int part = 0; part < 9; part++)
        {
            s_long.AsSpan(part * AllocationSize, AllocationSize).CopyTo(image.AsSpan(Place(10 + (2 * part))));
        }

        "Hi"u8.CopyTo(image.AsSpan(Place(4)));
        Tree(image.AsSpan(Place(0)), [[ExtentsRecord(3), ExtentsRecord(6)]]);
        Tree(
            image.AsSpan(Place(2)),
            [
                [Record(1, "Disk", Directory(2)), Record(2, "", Thread())],
                [
                    Record(2, "Folder", Directory(16)),
                    Record(2, "Top", File(17, 2, AllocationSize, Extents(4, 1))),
                    Record(16, "", Thread()),
                    Record(16, "Long", File(18, s_long.Length, s_long.Length, Extents(10, 1, 12, 1, 14, 1)))
                ]
            ]);

        return image;

        static byte[] ExtentsRecord(int block) =>
            [7, 0, 0, 0, 0, 18, 0, (byte)block, .. Extents(10 + (2 * block), 1, 12 + (2 * block), 1, 14 + (2 * block), 1)];
    }

    private static byte[] Extents(params ReadOnlySpan<int> values)
    {
        byte[] extents = new byte[12];
        for (int index = 0; index < values.Length; index++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(extents.AsSpan(2 * index), (ushort)values[index]);
        }

        return extents;
    }

    // A catalog record: its key, filled to an even length, and its data.
    private static byte[] Record(int parent, string name, byte[] data)
    {
        int length = 6 + name.Length;
        length += (length + 1) & 1;
        byte[] key = new byte[length + 1];
        key[0] = (byte)length;
        BinaryPrimitives.WriteInt32BigEndian(key.AsSpan(2), parent);
        key[6] = (byte)name.Length;
        Encoding.Latin1.GetBytes(name, key.AsSpan(7));
        return [.. key, .. data];
    }

    private static byte[] Directory(int number)
    {
        byte[] record = new byte[70];
        record[0] = 1;
        BinaryPrimitives.WriteInt32BigEndian(record.AsSpan(6), number);
        return record;
    }

    private static byte[] Thread()
    {
        byte[] record = new byte[46];
        record[0] = 3;
        return record;
    }

    private static byte[] File(int number, int length, int allocated, byte[] extents)
    {
        byte[] record = new byte[102];
        record[0] = 2;
        "TEXTEDIT"u8.CopyTo(record.AsSpan(4));
        BinaryPrimitives.WriteInt32BigEndian(record.AsSpan(20), number);
        BinaryPrimitives.WriteInt32BigEndian(record.AsSpan(26), length);
        BinaryPrimitives.WriteInt32BigEndian(record.AsSpan(30), allocated);
        extents.CopyTo(record, 74);
        return record;
    }

    // A tree: its header node, then its leaves, each leading to the next.
    private static void Tree(Span<byte> tree, byte[][][] leaves)
    {
        tree[8] = 1;
        BinaryPrimitives.WriteInt32BigEndian(tree[24..], 1);
        for (int leaf = 0; leaf < leaves.Length; leaf++)
        {
            Span<byte> node = tree.Slice((leaf + 1) * BlockSize, BlockSize);
            BinaryPrimitives.WriteInt32BigEndian(node, leaf + 1 < leaves.Length ? leaf + 2 : 0);
            node[8] = 0xFF;
            node[9] = 1;
            BinaryPrimitives.WriteUInt16BigEndian(node[10..], (ushort)leaves[leaf].Length);
            int at = 14;
            for (int record = 0; record <= leaves[leaf].Length; record++)
            {
                BinaryPrimitives.WriteUInt16BigEndian(node[(BlockSize - 2 - (2 * record))..], (ushort)at);
                if (record == leaves[leaf].Length) { break; }
                leaves[leaf][record].CopyTo(node[at..]);
                at += leaves[leaf][record].Length;
            }
        }
    }

    private static void Lengths(Span<byte> entry, int length)
    {
        BinaryPrimitives.WriteInt32BigEndian(entry, length);
        BinaryPrimitives.WriteInt32BigEndian(entry[4..], (length + AllocationSize - 1) / AllocationSize * AllocationSize);
    }
}
