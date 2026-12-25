// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using Retrocore.Media.Alto;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's file systems on Trident packs. <see cref="AltoTridentSoftwareTests"/> has Xerox's own TFU read and write them.
/// </summary>
[TestClass]
public class AltoTridentVolumeTests
{
    /// <summary>
    ///  Files of every length around a page's go on a new T-80 pack, read back, and leave it as it was when they are deleted.
    /// </summary>
    [TestMethod]
    public void FilesGoOnANewPack()
    {
        byte[] image = New(".dsk80");
        image.Should().HaveCount(TridentModel.T80.ImageBytes);
        MediaReading reading = MediaRecognizer.Read(image, ".dsk80").Should().ContainSingle().Subject;
        reading.Format.Should().Be("Trident T-80");
        IEditableVolume volume = Open(image);
        volume.Problems.Should().BeEmpty();
        volume.Name.Should().BeEmpty();

        // As TFU leaves one: page 0, 26 pages of directory and 5 of descriptor.
        const int Free = 36675 - 1 - 26 - 5;
        volume.Space.Should().Be(new VolumeSpace(Free, 36675, 2048, "pages"));
        volume.List().Select(file => (file.Name, file.Length)).Should().Equal(("SysDir", 50000), ("DiskDescriptor", 6634));

        int free = Free;
        int[] lengths = [0, 2047, 2048, 2049, 70_001];
        foreach (int length in lengths)
        {
            volume = Open(volume.Write($"File-{length}", Contents(length)));
            free -= (length / 2048) + 2;
        }

        foreach (int length in lengths) { volume.Read($"file-{length}").Should().Equal(Contents(length)); }
        volume = Open(volume.Write("File-70001", Contents(3), overwrite: true));
        volume = Open(volume.Rename("File-70001", "Short"));
        volume.Read("Short").Should().Equal(Contents(3));
        volume.Space?.Free.Should().Be(free + 34);
        foreach (string name in new string[] { "File-0", "File-2047", "File-2048", "File-2049", "Short" })
        {
            volume = Open(image = volume.Delete(name));
        }

        volume.Space?.Free.Should().Be(Free);

        // The descriptor counts the free pages, and has the last serial number and the places of its own pages.
        TridentPages pages = TridentPages.Systems(image)[0];
        int first = (36675 / 2) + 2;
        ushort[] words = [.. Enumerable.Range(0, 28).Select(word => pages.Word(first, word))];
        words[..10].Should().Equal(1, 815, 5, 9, 0, 106, 0, 2293, 0, Free);
        words[16..].Should().Equal(2, 80, 0, (ushort)first, (ushort)(first + 1), (ushort)(first + 2), (ushort)(first + 3), 0, 0, 815, 0, 0);
        pages.Word(first + 1, 0).Should().Be(0xFFFF);
        pages.Word(first + 1, 1).Should().Be(0xFFE0);
        pages.Word(first + 3, 2292 - 2048).Should().Be(0x1FFF, "the pack ends in the table's last word");
    }

    /// <summary>
    ///  A T-300's pack has two file systems, whose files are apart.
    /// </summary>
    [TestMethod]
    public void ALargePackHasTwoFileSystems()
    {
        byte[] image = New(".dsk300");
        IReadOnlyList<IMediaVolume> volumes = Volumes(image, "Trident T-300");
        volumes.Select(volume => volume.Name).Should().Equal("File system 0", "File system 1");
        volumes.Should().OnlyContain(volume => volume.Space == new VolumeSpace(65493 - 1 - 26 - 6, 65493, 2048, "pages"));

        image = ((IEditableVolume)volumes[1]).Write("Second", Contents(5000));
        volumes = Volumes(image, "Trident T-300");
        image = ((IEditableVolume)volumes[0]).Write("First", Contents(3000));
        volumes = Volumes(image, "Trident T-300");
        volumes[0].List().Select(file => file.Name).Should().Equal("SysDir", "DiskDescriptor", "First");
        volumes[1].List().Select(file => file.Name).Should().Equal("SysDir", "DiskDescriptor", "Second");
        volumes[0].Read("First").Should().Equal(Contents(3000));
        volumes[1].Read("Second").Should().Equal(Contents(5000));

        // The second's leader page is at cylinder 383, head 0, sector 1, which its next page's label has.
        TridentPack pack = TridentPack.FromImage(image);
        ushort[] words = pack.ReadWords(pack.Index(383, 0, 3));
        words[..2].Should().Equal(383, 2);
        words[2..12].Should().Equal(0x8000, 100, 1, 0, 2048, 1, 383, 1, 383, 3);
        words[(12 + 20)..(12 + 24)].Should().NotContain((ushort)0xFFFF);
        TridentPages.Systems(image)[1].Word((65493 / 2) + 2, 24).Should().Be(383);
    }

    /// <summary>
    ///  Every sector of a pack reads and writes, in the order of its addresses.
    /// </summary>
    [TestMethod]
    public void SectorsAreReadAndWritten()
    {
        byte[] image = new TridentPack(TridentModel.T80).ToImage();
        MediaRecognizer.Read(image, ".dsk80").Should().ContainSingle().Which.Volumes.Should().BeEmpty();
        RawDisk disk = RawDisk.Open(image, ".dsk80");
        disk.Format.Should().Be("Trident T-80");
        disk.Sectors.Should().HaveCount(36675);
        byte[] contents = Contents(2048);
        TridentPack pack = TridentPack.FromImage(disk.WriteSector(9, contents));

        // The first sector of head 1 is the second from the index mark.
        ushort[] words = pack.ReadWords(pack.Index(0, 1, 1));
        words[12].Should().Be((ushort)((contents[0] << 8) | contents[1]));
        RawDisk.Open(pack.ToImage(), ".dsk80").ReadSector(9).Should().Equal(contents);
    }

    /// <summary>
    ///  A descriptor of another disk stops changes, and one of fewer cylinders than the pack's makes the file system smaller.
    /// </summary>
    [TestMethod]
    public void TheDescriptorSaysWhatThePackIs()
    {
        byte[] image = New(".dsk80");
        TridentPages pages = TridentPages.Systems(image)[0];
        int descriptor = (36675 / 2) + 2;
        pages.SetWord(descriptor, 25, 500);
        Open(image).Space?.Total.Should().Be(500 * 45);

        (int, ushort)[] changes = [(2, 19), (3, 12), (16, 1), (24, 383), (25, 0), (7, 0)];
        foreach ((int word, ushort value) in changes)
        {
            ushort before = pages.Word(descriptor, word);
            pages.SetWord(descriptor, word, value);
            IEditableVolume volume = Open(image);
            volume.Problems.Should().ContainSingle($"word {word}");
            volume.Invoking(each => each.Write("A", [1])).Should().Throw<InvalidDataException>();
            pages.SetWord(descriptor, word, before);
        }
    }

    /// <summary>
    ///  A file system of some of the pack's tracks can end inside its table's last word, where the bits past its end are set.
    ///  No page past it is given to a file, and a file that has one is not changed.
    /// </summary>
    [TestMethod]
    public void AFileSystemEndsInItsTable()
    {
        byte[] image = New(".dsk80");
        TridentPages pages = TridentPages.Systems(image)[0];
        const int Descriptor = (36675 / 2) + 2;

        // The descriptor's own pages are in the middle, so the end is after them: 20,001 pages in 1,251 words.
        pages.SetWord(Descriptor, 25, 445);
        pages.SetWord(Descriptor, 7, 1251);
        pages.SetWord(Descriptor + 2, 1250 - 1024, 0x7FFF);
        IEditableVolume volume = Open(image);
        volume.Space?.Total.Should().Be(20001);
        volume.Space?.Free.Should().Be(20001 - 1 - 26 - 5);

        // Its last page is taken, and then its table's last word is full.
        volume = Open(image = volume.Write("Big", Contents(((20001 - 1 - 26 - 5 - 1) * 2048) - 1)));
        volume.Space.Should().Be(new VolumeSpace(0, 20001, 2048, "pages"));
        volume.Invoking(each => each.Write("More", [1])).Should().Throw<IOException>();

        TridentPages.Systems(image)[0].SetWord(Descriptor, 25, 440);
        volume = Open(image);
        volume.Space?.Total.Should().Be(440 * 45);
        volume.List().Single(file => file.Name == "Big").Problem.Should().Be("It has pages past the file system's end.");
        volume.Invoking(each => each.Delete("Big")).Should().Throw<InvalidDataException>();
    }

    private static byte[] New(string extension) => NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "alto-trident"), extension);

    private static IEditableVolume Open(byte[] image) => (IEditableVolume)Volumes(image, "Trident T-80").Should().ContainSingle().Subject;

    private static IReadOnlyList<IMediaVolume> Volumes(byte[] image, string format)
    {
        MediaReading reading = MediaRecognizer.Read(image, "").Should().ContainSingle().Subject;
        reading.Format.Should().Be(format);
        return reading.Volumes;
    }

    private static byte[] Contents(int length)
    {
        byte[] contents = new byte[length];
        new Random(length).NextBytes(contents);
        return contents;
    }
}
