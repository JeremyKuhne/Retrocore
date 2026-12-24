// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The deleted files of Macintosh volumes: found by what is left in the catalog and by the tags of their blocks, and put
///  back.
/// </summary>
[TestClass]
public sealed class MacDeletedFileTests
{
    private const int BlockSize = DiskCopyImage.SectorSize;

    /// <summary>
    ///  A file that Apple's ROM wrote and deleted comes back: by the catalog's old record where the ROM leaves it, which
    ///  is where it was a node's last one, and else by its blocks' tags.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Plus's driver keeps the sectors that pass while it waits for the one to write, and takes their tags for that
    ///   one's, so on its HFS disk the tags alone don't always do.
    ///  </para>
    /// </remarks>
    /// <param name="id">The machine.</param>
    /// <param name="disk">The disk that it starts from and has the file on.</param>
    /// <param name="isLast">Whether the file is the catalog's last.</param>
    [TestMethod]
    [DataRow("macplus", "system-1.1.img", false)]
    [DataRow("macse", "system-6.0.8-system-tools.img", false)]
    [DataRow("macplus", "system-6.0.8-system-tools.img", true)]
    [DataRow("macse", "system-6.0.8-system-tools.img", true)]
    [DataRow("mac512k", "system-1.1.img", false)]
    public void WhatTheRomDeletesComesBack(string id, string disk, bool isLast)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(id));
        DiskCopyImage image = MacRoms.LoadDiskOrSkip(disk);
        MacRomContractChecker checker = new(machine, MacRomSources.Assembled(id), []);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data, [], image.FormatByte));
        checker.RunFor(50 * MacintoshMachine.ClocksPerSecond);
        checker.RunTo("GetOSEvent::Done");
        MacFileCalls calls = new(machine, checker);
        uint directory = 0;
        int hierarchical = 0;
        if (isLast)
        {
            // A new directory's number is above every other, so what is in it comes last.
            calls.SetName("Folder");
            Call(0xA260, selector: 6);
            directory = calls.Long(MacFileCalls.Block + 48);
            hierarchical = MacFileCalls.Hierarchical;
        }

        byte[] expected = Bytes(1200, 3);
        calls.Bytes(0x6_1000, expected);
        calls.SetName("Letter");
        Call(0xA008 | hierarchical);
        foreach (int open in (int[])[0xA000, 0xA00A])
        {
            Call(open | hierarchical);
            int file = calls.Word(MacFileCalls.Block + 24);
            Call(0xA003, file, 1200);
            Call(0xA001, file);
        }

        Call(0xA009 | hierarchical);
        Call(0xA013);

        // The drive puts the last sectors that were written in the disk when it is asked for.
        DiskCopyImage changed = machine.Bus.Drives.Internal.Medium.Should().BeOfType<DiskCopyImage>().Subject;

        // Without the tags, only the last of the catalog is left.
        byte[] raw = changed.Data.ToArray();
        DeletedFile[] bare = [.. Open(raw, "img").Deleted().Where(file => file.Name == "Letter")];
        bare.Should().HaveCount(isLast ? 1 : 0);
        if (isLast)
        {
            bare[0].Path.Should().Be("System Folder/Folder/Letter");
            bare[0].Doubt.Should().BeNull();
            bare[0].Length.Should().Be(1200);
            Same(raw, "img", bare[0], expected);
        }

        IRecoverableVolume tagged = Open(changed.ToImage(), "dc42");
        DeletedFile found = tagged.Deleted().Last();
        if (!isLast)
        {
            found.Name.Should().StartWith("Deleted ");
            found.Doubt.Should().Contain("tags");
            found.Length.Should().Be(1536);
        }

        Same(changed.ToImage(), "dc42", found, expected);

        void Call(int trap, int file = 0, uint length = 0, uint selector = 0)
        {
            for (uint offset = 0; offset < 80; offset += 2) { calls.SetWord(MacFileCalls.Block + offset, 0); }
            calls.SetWord(MacFileCalls.Block + 24, file);
            calls.SetLong(MacFileCalls.Block + 32, 0x6_1000);
            calls.SetLong(MacFileCalls.Block + 36, length);
            if ((trap & 0xFF) != 0x60) { calls.SetLong(MacFileCalls.Block + 48, length == 0 ? directory : 0); }
            calls.Call(trap, selector).Should().Be(0);
        }
    }

    /// <summary>
    ///  A file on a DiskCopy image comes back by its blocks' tags, with both its forks, unless another has one of its
    ///  blocks.
    /// </summary>
    /// <param name="fileSystem"><c>MFS</c> or <c>HFS</c>.</param>
    /// <param name="kilobytes">The disk's size.</param>
    [TestMethod]
    [DataRow("MFS", 400)]
    [DataRow("HFS", 800)]
    public void TagsBringAFileBack(string fileSystem, int kilobytes)
    {
        byte[] blank = MacVolumeChangeTests.Blank(fileSystem, kilobytes);
        byte[] image = DiskCopyImage.Create("Disk", blank, [], 0x22).ToImage();
        MacFileAttributes attributes = new(Encoding.ASCII.GetBytes("APPLTEST\x20\0\0\0\0\0\0\0"), Bytes(600, 9), 1000, 2000);
        image = Open(image).Write("One", Bytes(1100, 1), new(Macintosh: attributes));
        image = Open(image).Write("Two", Bytes(3000, 2));
        Open(image).Deleted().Should().BeEmpty();
        uint number = BinaryPrimitives.ReadUInt32BigEndian(blank.AsSpan((2 * BlockSize) + 30));
        image = Open(image).Delete("One");
        DeletedFile file = Open(image).Deleted().Should().ContainSingle().Which;
        file.Name.Should().Be($"Deleted {number}");
        file.Length.Should().Be(4 * BlockSize);
        file.Sectors.Should().Be(6);
        file.Doubt.Should().Contain("tags");
        Same(image, "dc42", file, Bytes(1100, 1));
        byte[] recovered = Open(image).Recover(file, "One again");
        Open(recovered).Export("One again").Contents.AsSpan(128 + (4 * BlockSize), 600).SequenceEqual(Bytes(600, 9)).Should().BeTrue();
        Action taken = () => Open(image).Recover(file, "two");
        taken.Should().Throw<IOException>();

        // The image without its tags has nothing to go by, and with a new file in its blocks there is no whole one.
        Open(DiskCopyImage.Load(image).Data.ToArray(), "img").Deleted().Should().BeEmpty();
        image = Open(image).Write("Three", Bytes(100, 3));
        Open(image).Deleted().Should().BeEmpty();
        Action gone = () => Open(image).Recover(file);
        gone.Should().Throw<IOException>();
    }

    /// <summary>
    ///  An old record of the catalog brings its file back with all that it had, to the directory that it was in or else
    ///  the root, unless another file has one of its blocks, and the latest record of a file is the one that counts.
    /// </summary>
    [TestMethod]
    public void AnOldRecordBringsAFileBack()
    {
        byte[] image = MacVolumeChangeTests.Blank("HFS", 400);
        image = ((IDirectoryVolume)Open(image, "img")).MakeDirectory("In");
        MacFileAttributes attributes = new(Encoding.ASCII.GetBytes("APPLTEST\x20\0\0\0\0\0\0\0"), Bytes(600, 9), 1000, 2000);
        byte[] written = Open(image, "img").Write("In/One", Bytes(1100, 1), new(Macintosh: attributes));

        // The key is 10 bytes here, with its length, and the record 102.
        int key = written.AsSpan().LastIndexOf("\u0003One"u8) - 6;
        byte[] record = written.AsSpan(key, 112).ToArray();
        byte[] deleted = Open(written, "img").Delete("In/One");
        Open(deleted, "img").Deleted().Should().BeEmpty();
        int free = (key / BlockSize * BlockSize) + 388;
        byte[] left = With(deleted, free, record);
        DeletedFile file = Open(left, "img").Deleted().Should().ContainSingle().Which;
        file.Should().Be(new DeletedFile("In/One", "One", "APPL TEST", 1100, 6, file.Place));
        Same(left, "img", file, Bytes(1100, 1));
        IRecoverableVolume recovered = Open(Open(left, "img").Recover(file), "img");
        recovered.Export("In/One").Contents.Should().Equal(Open(written, "img").Export("In/One").Contents);

        // Its directory has gone, or is no directory's number.
        byte[] lost = [.. record];
        lost[5] = 99;
        file = Open(With(deleted, free, lost), "img").Deleted().Should().ContainSingle().Which;
        file.Path.Should().Be("One");
        file.Doubt.Should().Contain("root");
        Same(With(deleted, free, lost), "img", file, Bytes(1100, 1));

        // One that is older, with another length, doesn't count wherever it is.
        byte[] older = [.. record];
        BinaryPrimitives.WriteUInt32BigEndian(older.AsSpan(10 + 48), 1500);
        BinaryPrimitives.WriteUInt32BigEndian(older.AsSpan(10 + 26), 7);
        byte[] two = With(With(deleted, free + BlockSize, older), free, record);
        Open(two, "img").Deleted().Should().ContainSingle().Which.Length.Should().Be(1100);
        two = With(With(deleted, free + BlockSize, record), free, older);
        Open(two, "img").Deleted().Should().ContainSingle().Which.Length.Should().Be(1100);

        // More blocks than its three runs have were in the extents, which are gone; and a block can be another's.
        byte[] longer = [.. record];
        BinaryPrimitives.WriteUInt32BigEndian(longer.AsSpan(10 + 30), 4096);
        Open(With(deleted, free, longer), "img").Deleted().Should().BeEmpty();
        byte[] taken = Open(deleted, "img").Write("In/New", Bytes(10, 5));
        Open(With(taken, free, record), "img").Deleted().Should().BeEmpty();

        // The tags tell that another file, which is deleted too, was in its blocks after it: a doubt.
        byte[] tagged = DiskCopyImage.Create("Disk", deleted, [], 0x02).ToImage();
        tagged = Open(tagged).Write("In/New", Bytes(10, 5));
        tagged = Open(tagged).Delete("In/New");
        DiskCopyImage disk = DiskCopyImage.Load(tagged);
        tagged = DiskCopyImage.Create("Disk", With(disk.Data.ToArray(), free, record), disk.Tags, 0x02).ToImage();
        IReadOnlyList<DeletedFile> both = Open(tagged).Deleted();
        both.Select(deleted => deleted.Name).Should().Equal("One", both[1].Name);
        both[0].Doubt.Should().Contain("last written for something else").And.Contain("Another deleted file had some of the same sectors");
        both[1].Name.Should().StartWith("Deleted ");

        // So does the byte of a shared file with its own clump size, which the ROM has in the tags too.
        disk = DiskCopyImage.Load(tagged);
        byte[] tags = disk.Tags.ToArray();
        for (int at = 4; at < tags.Length; at += 12)
        {
            if (tags[at] == 1) { tags[at] = 0x51; }
        }

        tagged = DiskCopyImage.Create("Disk", disk.Data, tags, 0x02).ToImage();
        Open(tagged).Deleted().Should().BeEquivalentTo(both);
    }

    /// <summary>
    ///  An old record that has a block twice, lacks some of its runs or has no blocks is not listed, one that the tags show
    ///  to be an older version has a doubt, and the scan takes a catalog that ends inside a node.
    /// </summary>
    [TestMethod]
    public void OddOldRecordsAreRefusedOrDoubted()
    {
        byte[] blank = MacVolumeChangeTests.Blank("HFS", 400);
        MacFileAttributes attributes = new(Encoding.ASCII.GetBytes("APPLTEST\x20\0\0\0\0\0\0\0"), Bytes(600, 9), 1000, 2000);
        byte[] image = DiskCopyImage.Create("Disk", blank, [], 0x02).ToImage();
        image = Open(image).Write("One", Bytes(1100, 1), new(Macintosh: attributes));
        byte[] written = DiskCopyImage.Load(image).Data.ToArray();
        int key = written.AsSpan().LastIndexOf("\u0003One"u8) - 6;
        byte[] record = written.AsSpan(key, 112).ToArray();
        int free = (key / BlockSize * BlockSize) + 340;
        DiskCopyImage deleted = DiskCopyImage.Load(Open(image).Delete("One"));
        byte[] raw = deleted.Data.ToArray();

        // The resource fork's first block is the data fork's.
        byte[] odd = [.. record];
        odd.AsSpan(10 + 74, 2).CopyTo(odd.AsSpan(10 + 86));
        Open(With(raw, free, odd), "img").Deleted().Should().BeEmpty();

        // A thread that the record says there is went with the file.
        odd = [.. record];
        odd[10 + 2] |= 2;
        byte[] left = With(raw, free, odd);
        left = Open(left, "img").Recover(Open(left, "img").Deleted().Single());
        left[left.AsSpan().LastIndexOf("\u0003One"u8) + 4 + 2].Should().Be(0);

        left = With(raw, free, record);
        left[(2 * BlockSize) + 148]--;
        Open(left, "img").Deleted().Should().ContainSingle();

        // Without all of its runs, or with a length of nothing, the record leaves the file to the tags.
        odd = [.. record];
        BinaryPrimitives.WriteUInt32BigEndian(odd.AsSpan(10 + 30), 8192);
        Found(odd).Name.Should().StartWith("Deleted ");
        odd = [.. record];
        odd.AsSpan(10 + 26, 18).Clear();
        odd.AsSpan(10 + 74, 24).Clear();
        Found(odd).Name.Should().StartWith("Deleted ");
        DeletedFile whole = Found(record);
        (whole.Name, whole.Doubt).Should().Be(("One", null));

        // One from when the file had a block less has a doubt.
        odd = [.. record];
        BinaryPrimitives.WriteUInt32BigEndian(odd.AsSpan(10 + 26), 900);
        BinaryPrimitives.WriteUInt32BigEndian(odd.AsSpan(10 + 30), 1024);
        BinaryPrimitives.WriteUInt16BigEndian(odd.AsSpan(10 + 76), 1);
        DeletedFile shorter = Found(odd);
        (shorter.Name, shorter.Length).Should().Be(("One", 900));
        shorter.Doubt.Should().Contain("an older version");

        // So does one when other free blocks have later tags of the file, for no more than the record has.
        byte[] tags = deleted.Tags.ToArray();
        for (int at = tags.Length - 12 - (40 * 12); at >= 0; at -= 12)
        {
            if (!tags.AsSpan(at, 4).SequenceEqual(record.AsSpan(10 + 20, 4))) { continue; }
            Span<byte> later = tags.AsSpan(at + (40 * 12), 12);
            tags.AsSpan(at, 12).CopyTo(later);
            later[10]++;
        }

        deleted = DiskCopyImage.Create("Disk", deleted.Data, tags, 0x02);
        DeletedFile before = Found(record);
        (before.Name, before.Length).Should().Be(("One", 1100));
        before.Doubt.Should().Contain("an older version");

        DeletedFile Found(byte[] old) => Open(DiskCopyImage.Create("Disk", With(raw, free, old), deleted.Tags, 0x02).ToImage())
            .Deleted().Should().ContainSingle().Which;
    }

    private static byte[] With(byte[] image, int at, byte[] bytes)
    {
        byte[] changed = [.. image];
        changed.AsSpan(at, bytes.Length).ContainsAnyExcept((byte)0).Should().BeFalse();
        bytes.CopyTo(changed, at);
        return changed;
    }

    private static byte[] Bytes(int count, int seed) =>
        [.. Enumerable.Range(0, count).Select(index => (byte)((index * 7) + (index >> 8) + seed))];

    private static void Same(byte[] image, string extension, DeletedFile file, byte[] expected)
    {
        byte[] recovered = Open(image, extension).Recover(file);
        IRecoverableVolume volume = Open(recovered, extension);
        volume.Problems.Should().BeEmpty();
        string path = file.Path[..(file.Path.LastIndexOf('/') + 1)] + file.Name;
        volume.Read(path)[..expected.Length].Should().Equal(expected);
        volume.Deleted().Should().NotContain(other => other.Place == file.Place);
        MacVolumeChangeTests.Check(extension == "dc42" ? DiskCopyImage.Load(recovered).Data.ToArray() : recovered);
    }

    private static IRecoverableVolume Open(byte[] image, string extension = "dc42") =>
        MediaRecognizer.Read(image, extension).Single().Volumes.OfType<IRecoverableVolume>().Single();
}
