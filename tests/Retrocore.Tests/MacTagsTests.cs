// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The tags of a Macintosh's DiskCopy images after a change to their files.
/// </summary>
[TestClass]
public sealed class MacTagsTests
{
    private const int BlockSize = DiskCopyImage.SectorSize;
    private const int TagSize = DiskCopyImage.TagSize;
    private const ulong VolumesOwn = 0x0000_0001_FFFF_FFFF;

    /// <summary>
    ///  The tags that Apple's ROMs give a file, its resource fork and the catalog are those that the volume gives them.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="name">The disk that it starts from and writes the file to.</param>
    [TestMethod]
    [DataRow("macplus", "system-1.1.img")]
    [DataRow("macplus", "system-6.0.8-system-tools.img")]
    [DataRow("macse", "system-6.0.8-system-tools.img")]
    [DataRow("mac512k", "system-1.1.img")]
    public void TagsAreTheRoms(string id, string name)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(id));
        DiskCopyImage image = MacRoms.LoadDiskOrSkip(name);
        MacRomContractChecker checker = new(machine, MacRomSources.Assembled(id), []);
        DiskCopyImage disk = DiskCopyImage.Create("", image.Data, [], image.FormatByte);
        machine.Bus.Drives.Internal.Insert(disk);
        checker.RunFor(50 * MacintoshMachine.ClocksPerSecond);
        checker.RunTo("GetOSEvent::Done");
        MacFileCalls calls = new(machine, checker);
        calls.SetName("Letter");
        Call(0xA008);
        foreach (int open in (int[])[0xA000, 0xA00A])
        {
            Call(open);
            int file = calls.Word(MacFileCalls.Block + 24);

            // The second write goes on in a block that the first one began.
            foreach (uint length in (uint[])[1200, 700]) { Call(0xA003, file, length); }
            Call(0xA001, file);
        }

        Call(0xA013);

        // The drive puts the last sectors that were written in the disk when it is asked for.
        machine.Bus.Drives.Internal.Medium.Should().BeSameAs(disk);
        byte[] data = disk.Data.ToArray();
        MacVolume volume = HfsVolume.IsVolume(data) ? HfsVolume.Read(data) : MfsVolume.Read(data);
        Dictionary<int, ulong> owners = volume.TagOwners();
        int files = 0;
        int tables = 0;
        for (int block = 0; block < disk.Tags.Length / TagSize; block++)
        {
            // The first ROM gives the volume's own blocks no file here, and the Plus with this system none to an HFS
            // volume's information.
            ulong tag = Owner(disk.Tags, block);
            if (tag >> 32 == 0) { continue; }
            owners.Should().ContainKey(block);
            if (tag >> 32 == 1)
            {
                // The SE has the disk's block where the Plus has $FFFFFFFF.
                owners[block].Should().Be(VolumesOwn);
                tag.Should().Be(id == "macse" ? (1UL << 32) | (uint)block : VolumesOwn);
                tables++;
                continue;
            }

            // Bit 7 is for a fork that has changed since the volume was last written, which the byte of a file that is
            // written whole doesn't tell.
            (tag & ~0x8000_0000UL).Should().Be(owners[block], $"block {block}");
            files++;
        }

        files.Should().Be(volume is HfsVolume ? 13 : 8);
        tables.Should().Be((id, volume) switch
        {
            ("mac512k", _) => 0,
            ("macplus", HfsVolume) => 1,
            ("macse", _) => 2,
            _ => 3
        });

        void Call(int trap, int file = 0, uint length = 0)
        {
            for (uint offset = 0; offset < 80; offset += 2) { calls.SetWord(MacFileCalls.Block + offset, 0); }
            calls.SetWord(MacFileCalls.Block + 24, file);
            calls.SetLong(MacFileCalls.Block + 32, 0x1000);
            calls.SetLong(MacFileCalls.Block + 36, length);
            calls.Call(trap).Should().Be(0);
        }
    }

    /// <summary>
    ///  Each block that a change writes has the tags of what it is now, and the others keep theirs, those of a file that
    ///  is deleted too.
    /// </summary>
    /// <param name="fileSystem"><c>MFS</c> or <c>HFS</c>.</param>
    /// <param name="kilobytes">The disk's size.</param>
    [TestMethod]
    [DataRow("MFS", 400)]
    [DataRow("HFS", 800)]
    public void ChangedBlocksHaveNewTags(string fileSystem, int kilobytes)
    {
        byte[] blank = MacVolumeChangeTests.Blank(fileSystem, kilobytes);
        byte[] start = new byte[blank.Length / BlockSize * TagSize];
        for (int index = 0; index < start.Length; index++) { start[index] = (byte)((index * 7) | 1); }
        DiskCopyImage before = DiskCopyImage.Create("Disk", blank, start, 0x22);
        MacFileAttributes attributes = new(Encoding.ASCII.GetBytes("APPLTEST\x20\0\0\0\0\0\0\0"), Filled(600, 3), 1000, 2000);
        DiskCopyImage written = Change(before, volume => volume.Write("One", Filled(1100, 1), new(Macintosh: attributes)));
        uint first = BinaryPrimitives.ReadUInt32BigEndian(blank.AsSpan((2 * BlockSize) + 30));
        CheckTags(before, written);
        int[] data = Blocks(written, 1);
        int[] resources = Blocks(written, 3);
        data.Should().HaveCount(3);
        resources.Should().HaveCount(2);
        for (int place = 0; place < data.Length; place++)
        {
            Owner(written.Tags, data[place]).Should().Be(((ulong)first << 32) | 0x0100_0000 | (uint)place);
        }

        for (int place = 0; place < resources.Length; place++)
        {
            Owner(written.Tags, resources[place]).Should().Be(((ulong)first << 32) | 0x0300_0000 | (uint)place);
        }

        // The information, the map of blocks after it on HFS, and the rest of the volume's own.
        Owner(written.Tags, 2).Should().Be(VolumesOwn);
        Owner(written.Tags, 0).Should().Be(Owner(start, 0));
        uint date = BinaryPrimitives.ReadUInt32BigEndian(written.Tags[((data[0] * TagSize) + 8)..]);
        if (fileSystem == "HFS")
        {
            date.Should().Be(BinaryPrimitives.ReadUInt32BigEndian(blank.AsSpan((2 * BlockSize) + 70)));
            BinaryPrimitives.ReadUInt32BigEndian(written.Data[((2 * BlockSize) + 70)..]).Should().Be(date + 1);
        }
        else
        {
            uint now = MacText.WriteTime(DateTime.Now);
            date.Should().BeInRange(now - 600, now);
        }

        DiskCopyImage two = Change(written, volume => volume.Write("Two", Filled(700, 5)));
        CheckTags(written, two);
        DiskCopyImage deleted = Change(two, volume => volume.Delete("One"));
        CheckTags(two, deleted);
        foreach (int block in data.Concat(resources))
        {
            deleted.Tags.Slice(block * TagSize, TagSize).SequenceEqual(written.Tags.Slice(block * TagSize, TagSize)).Should().BeTrue();
        }

        // The same bytes in the same blocks are another file's now.
        DiskCopyImage again = Change(deleted, volume => volume.Write("One", Filled(1100, 1), new(Macintosh: attributes)));
        CheckTags(deleted, again);
        Blocks(again, 1).Should().Equal(data);
        Owner(again.Tags, data[0]).Should().Be(((ulong)(first + 2) << 32) | 0x0100_0000);
    }

    /// <summary>
    ///  A deleted file's blocks keep their tags where they are before a flat volume's directory, which can be anywhere
    ///  among the files' blocks.
    /// </summary>
    [TestMethod]
    public void BlocksBeforeADirectoryAreFiles()
    {
        byte[] volume = MacVolumeChangeTests.Blank("MFS", 400);
        Span<byte> information = volume.AsSpan(2 * BlockSize, BlockSize);
        const int Directory = 40;
        int first = BinaryPrimitives.ReadUInt16BigEndian(information[28..]);
        int size = BinaryPrimitives.ReadInt32BigEndian(information[20..]) / BlockSize;
        int count = BinaryPrimitives.ReadUInt16BigEndian(information[16..]) / size;
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], Directory);
        BinaryPrimitives.WriteUInt16BigEndian(
            information[34..],
            (ushort)(BinaryPrimitives.ReadUInt16BigEndian(information[34..]) - count));

        // The map has 12 bits for each block, all set for the directory's; an even number of them from an even one.
        int start = (Directory - first) / size;
        (start & 1).Should().Be(0);
        (count & 1).Should().Be(0);
        information.Slice(64 + (start * 3 / 2), count * 3 / 2).Fill(0xFF);

        DiskCopyImage blank = DiskCopyImage.Create("Disk", volume, [], 0x02);
        DiskCopyImage written = Change(blank, volume => volume.Write("One", Filled(1100, 1)));
        int[] blocks = Blocks(written, 1);
        blocks.Should().HaveCount(3).And.OnlyContain(block => block >= first && block < Directory);
        Owner(written.Tags, Directory).Should().Be(VolumesOwn);
        DiskCopyImage deleted = Change(written, volume => volume.Delete("One"));
        Owner(deleted.Tags, Directory).Should().Be(VolumesOwn);
        foreach (int block in blocks) { Owner(deleted.Tags, block).Should().Be(Owner(written.Tags, block)); }
    }

    /// <summary>
    ///  A file in more runs than its record has goes on being counted, and a tree's blocks are the tree's.
    /// </summary>
    [TestMethod]
    public void ScatteredFilesAreCountedThrough()
    {
        DiskCopyImage disk = DiskCopyImage.Create("Disk", MacVolumeChangeTests.Blank("HFS", 400), [], 0x02);
        for (int file = 0; Free(disk) > 2; file++)
        {
            disk = Change(disk, volume => volume.Write($"File {file}", Filled(500, 1)));
        }

        for (int file = 0; file < 40; file += 2) { disk = Change(disk, volume => volume.Delete($"File {file}")); }
        DiskCopyImage before = disk;
        byte[] contents = [.. Enumerable.Range(0, 24).SelectMany(place => Filled(BlockSize, (byte)(100 + place)))];
        disk = Change(disk, volume => volume.Write("Scattered", contents));
        CheckTags(before, disk);
        ulong[] tags = [.. Enumerable.Range(0, 24).Select(place => Owner(disk.Tags, Blocks(disk, (byte)(100 + place)).Single()))];
        tags.Select(tag => (int)(tag & 0xFFFF)).Should().Equal(Enumerable.Range(0, 24));
        tags.Select(tag => tag >> 16).Distinct().Should().HaveCount(1);
        HashSet<ulong> files = [.. Enumerable.Range(0, disk.Tags.Length / TagSize).Select(block => Owner(disk.Tags, block) >> 32)];
        files.Should().Contain(3).And.Contain(4);

        static int Free(DiskCopyImage disk) => Open(disk.ToImage()).Space?.Free ?? 0;
    }

    /// <summary>
    ///  A damaged file's blocks keep their places when those before them are outside the volume.
    /// </summary>
    [TestMethod]
    public void BlocksAfterALostRunKeepTheirPlaces()
    {
        DiskCopyImage blank = DiskCopyImage.Create("Disk", MacVolumeChangeTests.Blank("HFS", 400), [], 0x02);
        DiskCopyImage written = Change(blank, volume => volume.Write("Scattered", Filled(2000, 1)));
        int[] blocks = Blocks(written, 1);
        blocks.Should().HaveCount(4);

        // The file's record follows its name, and has its data's runs from byte 74: two blocks from one here.
        int record = written.Data.IndexOf("\u0009Scattered"u8) + 10;
        int run = record + 74;
        int first = BinaryPrimitives.ReadUInt16BigEndian(written.Data[run..]);
        BinaryPrimitives.ReadUInt16BigEndian(written.Data[(run + 2)..]).Should().Be(2);
        int sector = run / BlockSize;
        byte[] contents = written.Data.Slice(sector * BlockSize, BlockSize).ToArray();
        Span<byte> runs = contents.AsSpan(run % BlockSize, 8);
        BinaryPrimitives.WriteUInt16BigEndian(runs, 60_000);
        BinaryPrimitives.WriteUInt16BigEndian(runs[2..], 1);
        BinaryPrimitives.WriteUInt16BigEndian(runs[4..], (ushort)(first + 1));
        BinaryPrimitives.WriteUInt16BigEndian(runs[6..], 1);
        DiskCopyImage damaged = DiskCopyImage.Load(((ISectorVolume)Open(written.ToImage())).WriteSector(sector, contents));
        foreach (int block in blocks) { Owner(damaged.Tags, block).Should().Be(Owner(written.Tags, block)); }
        Owners(damaged)[blocks[2]].Should().Be(Owner(written.Tags, blocks[2]));
    }

    /// <summary>
    ///  A block that a damaged volume has in two places keeps its tags: one of a file whose blocks go around for ever,
    ///  and one of two files, until a repair gives one of them its own copy, which has new tags.
    /// </summary>
    [TestMethod]
    public void BlocksInTwoPlacesKeepTheirTags()
    {
        DiskCopyImage blank = DiskCopyImage.Create("Disk", MacVolumeChangeTests.Blank("MFS", 400), [], 0x02);
        DiskCopyImage one = Change(blank, volume => volume.Write("One", Filled(1100, 1)));
        DiskCopyImage two = Change(one, volume => volume.Write("Two", Filled(700, 5)));

        // The first file has the blocks 2 and 3, and the second one 4: the map has 3, 1 for the end, and 1.
        byte[] contents = two.Data.Slice(2 * BlockSize, BlockSize).ToArray();
        contents.AsSpan(64, 5).SequenceEqual((ReadOnlySpan<byte>)[0x00, 0x30, 0x01, 0x00, 0x10]).Should().BeTrue();
        contents[66] = 0x02;
        DiskCopyImage damaged = WithInformation(two, contents);
        Open(damaged.ToImage()).Problems.Should().NotBeEmpty();
        CheckFiles(damaged);
        CheckFiles(WithInformation(damaged, two.Data.Slice(2 * BlockSize, BlockSize).ToArray()));

        // Block 3 goes on in block 4. Nothing reports that until a file is changed.
        contents[66] = 0x04;
        damaged = WithInformation(two, contents);
        Open(damaged.ToImage()).Problems.Should().BeEmpty();
        CheckFiles(damaged);

        // The second file has a copy of its block in block 5.
        DiskCopyImage repaired = Change(damaged, volume => ((IRepairableVolume)volume).Separate("Two"));
        int[] copies = Blocks(repaired, 5);
        copies.Should().HaveCount(4);
        Owner(repaired.Tags, copies[2]).Should().Be(Owner(two.Tags, copies[0]));
        Owner(repaired.Tags, copies[3]).Should().Be(Owner(two.Tags, copies[1]));

        // The first file still has the block, as its third: the fifth of the disk's blocks that it has.
        Owner(repaired.Tags, copies[0]).Should().Be(Owner(two.Tags, Blocks(two, 1)[0]) + 4);

        void CheckFiles(DiskCopyImage disk)
        {
            foreach (int block in Blocks(two, 1).Concat(Blocks(two, 5)))
            {
                Owner(disk.Tags, block).Should().Be(Owner(two.Tags, block));
            }
        }

        static DiskCopyImage WithInformation(DiskCopyImage disk, byte[] contents) =>
            Change(disk, volume => ((ISectorVolume)volume).WriteSector(2, contents));
    }

    /// <summary>
    ///  An image without tags stays without them, and a sector that is changed by hand has new ones, unless the volume
    ///  doesn't read after it.
    /// </summary>
    [TestMethod]
    public void OtherChangesKeepTheImage()
    {
        byte[] volume = MacVolumeChangeTests.Blank("HFS", 400);
        byte[] image = DiskCopyImage.Create("Disk", volume, [], 0x02).ToImage();
        byte[] bare = image[..(DiskCopyImage.HeaderSize + volume.Length)];
        bare.AsSpan(0x44, 4).Clear();
        byte[] changed = Open(bare).Write("New", [1, 2, 3]);
        changed.Should().HaveCount(bare.Length);
        Open(changed).Read("New").Should().Equal(1, 2, 3);

        DiskCopyImage written = DiskCopyImage.Load(Open(image).Write("New", [1, 2, 3]));
        int block = Blocks(written, 1, length: 1).Single(index => written.Data[(index * BlockSize) + 1] == 2);
        byte[] other = Filled(written.Tags.Length, 0x77);
        written = DiskCopyImage.Create("Disk", written.Data, other, 0x02);
        ISectorVolume sectors = (ISectorVolume)Open(written.ToImage());
        DiskCopyImage edited = DiskCopyImage.Load(sectors.WriteSector(block, Filled(BlockSize, 4)));
        CheckTags(written, edited);
        Owner(edited.Tags, block).Should().NotBe(Owner(other, block));
        edited.Tags[..(block * TagSize)].SequenceEqual(written.Tags[..(block * TagSize)]).Should().BeTrue();
        DiskCopyImage broken = DiskCopyImage.Load(sectors.WriteSector(2, new byte[BlockSize]));
        broken.Tags.SequenceEqual(written.Tags).Should().BeTrue();
    }

    // Whether each block's tags are its owner's when it changed, and else what they were.
    private static void CheckTags(DiskCopyImage before, DiskCopyImage after)
    {
        Dictionary<int, ulong> old = Owners(before);
        Dictionary<int, ulong> owners = Owners(after);
        for (int block = 0; block < after.Tags.Length / TagSize; block++)
        {
            bool isSame = before.Data.Slice(block * BlockSize, BlockSize).SequenceEqual(after.Data.Slice(block * BlockSize, BlockSize));
            if (!owners.TryGetValue(block, out ulong owner) || (isSame && old.TryGetValue(block, out ulong other) && other == owner))
            {
                after.Tags.Slice(block * TagSize, TagSize).SequenceEqual(before.Tags.Slice(block * TagSize, TagSize)).Should().BeTrue();
            }
            else
            {
                Owner(after.Tags, block).Should().Be(owner, $"block {block}");
            }
        }
    }

    private static Dictionary<int, ulong> Owners(DiskCopyImage disk) =>
        (HfsVolume.IsVolume(disk.Data) ? (MacVolume)HfsVolume.Read(disk.Data) : MfsVolume.Read(disk.Data)).TagOwners();

    private static ulong Owner(ReadOnlySpan<byte> tags, int block) => BinaryPrimitives.ReadUInt64BigEndian(tags[(block * TagSize)..]);

    // The disk's blocks that start with a value.
    private static int[] Blocks(DiskCopyImage disk, byte value, int length = 16)
    {
        byte[] data = disk.Data.ToArray();
        return
        [
            .. Enumerable.Range(0, data.Length / BlockSize)
                .Where(block => !data.AsSpan(block * BlockSize, length).ContainsAnyExcept(value))
        ];
    }

    private static byte[] Filled(int length, byte value)
    {
        byte[] bytes = new byte[length];
        bytes.AsSpan().Fill(value);
        return bytes;
    }

    private static DiskCopyImage Change(DiskCopyImage disk, Func<IEditableVolume, byte[]> change) =>
        DiskCopyImage.Load(change(Open(disk.ToImage())));

    private static IEditableVolume Open(byte[] image) =>
        MediaRecognizer.Read(image, "dc42").Single().Volumes.OfType<IEditableVolume>().Single();
}
