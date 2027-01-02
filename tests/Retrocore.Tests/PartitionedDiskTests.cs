// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the edits of hard disks' partitions: Apple's partition map, Atari's root sector and an IBM PC's master boot
///  record.
/// </summary>
[TestClass]
public sealed class PartitionedDiskTests
{
    private const int BlockSize = 512;
    private const int Megabyte = 1024 * 1024 / BlockSize;

    // An Apple map is up to block 63.
    private const int AfterMap = 64;

    /// <summary>
    ///  An Apple disk's partitions are made, deleted, moved, named and copied, and the map accounts for every block.
    /// </summary>
    [TestMethod]
    public void AppleMapIsEdited()
    {
        byte[] image = PartitionedDisk.CreateOn(new byte[20 * Megabyte * BlockSize], ".hda", PartitionScheme.Apple);
        PartitionedDisk disk = Open(image);
        disk.Scheme.Should().Be(PartitionScheme.Apple);
        disk.Partitions.Should().ContainSingle().Which.Role.Should().Be(PartitionRole.Table);
        disk.Free.Should().Equal(new BlockRun(AfterMap, (20 * Megabyte) - AfterMap));

        image = disk.Add(4 * Megabyte, "hfs", "Work");
        image = Open(image).Add(6 * Megabyte, "prodos");
        image = Open(image).Add(length: null, "hfs", "Rest");
        disk = Open(image);
        disk.Free.Should().BeEmpty();
        disk.Partitions.Select(partition => partition.Type).Should().Equal("Apple_partition_map", "Apple_HFS", "Apple_PRODOS", "Apple_HFS");
        disk.Partitions.Select(partition => partition.Volume?.Name).Should().Equal(null, "Work", "PRODOS1", "Rest");
        disk.Partitions[1].Name.Should().Be("Work");
        disk.Advice.Should().ContainSingle().Which.Should().Contain("no driver");

        // The volumes are the reading's, in the map's order, and a change to one leaves the others.
        MediaReading reading = MediaRecognizer.Read(image, ".hda").Single();
        reading.Format.Should().Be("Macintosh blocks");
        reading.Volumes.Should().Equal(disk.Partitions.Skip(1).Select(partition => partition.Volume), (one, other) => one.Name == other?.Name);
        image = ((IEditableVolume)reading.Volumes[1]).Write("HELLO", "Hi"u8);
        Open(image).Partitions[2].Volume?.Read("HELLO").Should().Equal("Hi"u8.ToArray());

        // Deleting the first frees its blocks, whose first are zeros, and the free space has an entry again.
        BlockRun first = disk.Partitions[1].Blocks;
        byte[] copy = Open(image).Get(2);
        image = Open(image).Delete(2);
        disk = Open(image);
        disk.Free.Should().Equal(first);
        disk.Partitions.Select(partition => partition.Number).Should().Equal(1, 2, 3);
        image.AsSpan(first.Start * BlockSize, 8 * BlockSize).ContainsAnyExcept((byte)0).Should().BeFalse();
        Entry(image, 4).Type.Should().Be("Apple_Free");
        disk.Faults.Should().BeEmpty();

        // The ProDOS partition goes to the free space, and back over some of its own blocks.
        image = disk.Move(2, AfterMap);
        image = Open(image).Move(2, AfterMap + 100);
        disk = Open(image);
        disk.Partitions[1].Blocks.Should().Be(new BlockRun(AfterMap + 100, 6 * Megabyte));
        disk.Partitions[1].Volume?.Read("HELLO").Should().Equal("Hi"u8.ToArray());

        // What was copied out goes into a partition of another kind, whose type follows.
        image = disk.Put(2, copy);
        disk = Open(image);
        disk.Partitions[1].Type.Should().Be("Apple_HFS");
        disk.Partitions[1].Volume?.Name.Should().Be("Work");
        disk.Partitions[1].Blocks.Length.Should().Be(6 * Megabyte);

        image = disk.Rename(2, "Another name");
        image = Open(image).SetType(3, "Apple_Unix_SVR2");
        disk = Open(image);
        disk.Partitions[1].Name.Should().Be("Another name");
        disk.Partitions[2].Type.Should().Be("Apple_Unix_SVR2");
        Throws<ArgumentException>(() => disk.Format(3), "*Apple_Unix_SVR2*");
        Throws<ArgumentException>(() => disk.SetType(2, "Apple_PRODOS"), "*Apple_HFS*");
        Throws<ArgumentException>(() => disk.SetType(2, "Apple_Driver"), "*driver*");
        Throws<ArgumentException>(() => disk.Delete(1), "*partition table*");
        Throws<ArgumentException>(() => disk.Delete(9), "*no partition 9*");
        Throws<InvalidDataException>(() => disk.StartFrom(2), "*start code*");
    }

    /// <summary>
    ///  A disk can be made larger or smaller, but not in an image that has something else around it.
    /// </summary>
    [TestMethod]
    public void DiskSizeChanges()
    {
        foreach (PartitionScheme scheme in (PartitionScheme[])[PartitionScheme.Apple, PartitionScheme.Atari])
        {
            byte[] image = PartitionedDisk.Create(new byte[8 * Megabyte * BlockSize], scheme);
            image = Open(image).Add(2 * Megabyte);
            image = Open(image).SetSize(12 * Megabyte);
            image.Should().HaveCount(12 * Megabyte * BlockSize);
            Open(image).Free.Should().ContainSingle().Which.End.Should().Be(12 * Megabyte);
            Throws<IOException>(() => Open(image).SetSize(2 * Megabyte), "*as small as 2,*");
            image = Open(image).SetSize(3 * Megabyte);
            Open(image).Partitions[^1].Volume.Should().NotBeNull();
            Open(image).Faults.Should().BeEmpty();
        }

        byte[] contained = TwoImgContainer.Create(8 * Megabyte).Wrap(new byte[8 * Megabyte * BlockSize], locked: false);
        contained = PartitionedDisk.CreateOn(contained, "2mg", PartitionScheme.Apple);
        contained = Open(contained, "2mg").Add(length: null, "prodos", "disk");
        Open(contained, "2mg").Partitions[^1].Volume?.Name.Should().Be("DISK");
        Throws<NotSupportedException>(() => Open(contained, "2mg").SetSize(9 * Megabyte), "*Convert*");
        Throws<IOException>(() => PartitionedDisk.CreateOn(contained, "2mg", PartitionScheme.Apple), "*already*");
        Open(PartitionedDisk.CreateOn(contained, "2mg", PartitionScheme.Apple, replace: true), "2mg").Partitions.Should().ContainSingle();
    }

    /// <summary>
    ///  The fourth partition of an Atari disk with room left starts an extended one, and those in it are linked again
    ///  when one goes.
    /// </summary>
    [TestMethod]
    public void AtariPartitionsAreChained()
    {
        byte[] image = PartitionedDisk.CreateOn(new byte[60 * Megabyte * BlockSize], ".img", PartitionScheme.Atari);
        Open(image).Partitions.Should().BeEmpty();
        foreach (int size in (int[])[5, 17, 5, 5, 5, 5]) { image = Open(image).Add(size * Megabyte); }
        PartitionedDisk disk = Open(image);
        disk.Partitions.Select(partition => partition.Type).Should().Equal("GEM", "BGM", "GEM", "GEM", "GEM", "GEM");
        disk.Partitions.Select(partition => partition.Drive).Should().Equal("C", "D", "E", "F", "G", "H");
        disk.Partitions.Any(partition => partition.Volume is null || partition.Starts).Should().BeFalse();

        // The first partition follows the root sector and the list of bad ones, and each of the last three a root sector.
        List<BlockRun> blocks = [.. disk.Partitions.Select(partition => partition.Blocks)];
        blocks[0].Start.Should().Be(2);
        blocks[3].Start.Should().Be(blocks[2].End + 1);
        blocks[5].Start.Should().Be(blocks[4].End + 1);
        disk.Damage.Should().BeEmpty();

        // The extended partition's first is not there any more, so every link has another place.
        image = ((IEditableVolume)Volume(disk, 6)).Write("LAST.TXT", "Last"u8);
        image = Open(image).Delete(4);
        disk = Open(image);
        disk.Partitions.Select(partition => partition.Blocks).Should().Equal(blocks[0], blocks[1], blocks[2], blocks[4], blocks[5]);
        Volume(disk, 5).Read("LAST.TXT").Should().Equal("Last"u8.ToArray());

        // Its place is taken by one more of the extended partition, and an ordinary one's by an ordinary one.
        disk.Add(5 * Megabyte).Should().NotBeEmpty();
        image = disk.Add(3 * Megabyte);
        Open(image).Partitions[3].Blocks.Should().Be(new BlockRun(blocks[3].Start, 3 * Megabyte));
        image = Open(image).Delete(2);
        Open(image).Partitions[2].Drive.Should().Be("E");
        image = Open(image).Add(17 * Megabyte);
        disk = Open(image);
        disk.Partitions[2].Blocks.Should().Be(blocks[1]);
        disk.Partitions[2].Type.Should().Be("BGM");
        Volume(disk, 6).Read("LAST.TXT").Should().Equal("Last"u8.ToArray());

        // Each place that there is room says is one where the partition goes, with its root sector before it.
        foreach (Partition partition in disk.Partitions)
        {
            IReadOnlyList<BlockRun> room = disk.Room(partition.Number);
            room.Should().Contain(run => run.Contains(partition.Blocks));
            foreach (int start in room.SelectMany(run => (int[])[run.Start, run.End - partition.Blocks.Length]))
            {
                Open(disk.Move(partition.Number, start)).Partitions.Should().Contain(moved => moved.Blocks == new BlockRun(start, partition.Blocks.Length));
            }
        }

        // No ordinary one has room between the extended partition's.
        BlockRun gap = disk.Partitions[4].Blocks;
        PartitionedDisk holed = Open(disk.Delete(5));
        holed.Room(1).Should().NotContain(run => run.Overlaps(gap));
        holed.Room(5).Should().Contain(run => run.Contains(gap));

        // One in a free run follows a root sector when the extended partition is where it goes.
        BlockRun last = disk.Free[^1];
        Open(disk.Add(length: null, within: last)).Partitions[^1].Blocks.Start.Should().Be(last.Start + 1);
        disk.MostIn("fat", last).Should().Be(last.Length - 1);
        disk.Invoking(disk => disk.Add(length: null, start: last.Start)).Should().Throw<IOException>();
        Throws<IOException>(() => disk.Add(1, within: new(1, 5)), "*");

        // An extended partition is never the disk's only one, and cannot start it.
        Throws<InvalidDataException>(() => disk.StartFrom(6), "*extended*");
        Throws<InvalidDataException>(() => disk.StartFrom(1), "*HINSTALL.PRG*");
        Throws<NotSupportedException>(() => disk.Rename(1, "Name"), "*names*");
        Throws<ArgumentException>(() => disk.SetType(1, "BGM"), "*under 16 MB*");
        foreach (int _ in Enumerable.Range(0, 2)) { image = Open(image).Delete(1); }
        Throws<IOException>(() => Open(image).Delete(1), "*extended*");
        for (int count = 3; count != 0; count--) { image = Open(image).Delete(count + 1); }
        image = Open(image).Delete(1);
        Open(image).Partitions.Should().BeEmpty();
    }

    /// <summary>
    ///  Many edits in a row keep both tables whole, and every file of the partitions that are left.
    /// </summary>
    /// <param name="scheme">The scheme.</param>
    /// <param name="seed">What the edits are chosen from.</param>
    [TestMethod]
    [DataRow(PartitionScheme.Apple, 1)]
    [DataRow(PartitionScheme.Apple, 2)]
    [DataRow(PartitionScheme.Atari, 3)]
    [DataRow(PartitionScheme.Atari, 4)]
    public void ManyEditsKeepTheFiles(PartitionScheme scheme, int seed)
    {
        const int Blocks = 12 * Megabyte;
        Random random = new(seed);
        byte[] image = PartitionedDisk.Create(new byte[Blocks * BlockSize], scheme);
        Dictionary<string, byte[]> files = [];
        Dictionary<string, int> done = [];
        for (int step = 0; step < 150; step++)
        {
            PartitionedDisk disk = Open(image);
            Partition[] volumes = [.. disk.Partitions.Where(partition => partition.Volume is not null)];
            Partition? one = volumes.Length == 0 ? null : volumes[random.Next(volumes.Length)];
            string edit = "add";
            byte[] changed;
            try
            {
                switch (one is null ? 0 : random.Next(5))
                {
                    case 0 or 1:
                        // A file in it says which it is.
                        changed = disk.Add(random.Next(500, 3 * Megabyte), scheme == PartitionScheme.Apple && step % 4 == 0 ? "prodos" : null);
                        Partition added = Open(changed).Partitions.Single(partition => partition.Volume is { } volume && volume.List().Count == 0);
                        byte[] contents = new byte[random.Next(1, 100_000)];
                        random.NextBytes(contents);
                        changed = ((IEditableVolume)(added.Volume ?? throw new InvalidOperationException())).Write($"FILE{step}", contents);
                        files[$"FILE{step}"] = contents;
                        break;
                    case 2:
                        edit = "delete";
                        changed = disk.Delete(one?.Number ?? 0);
                        files.Remove(FileOf(one));
                        break;
                    case 3:
                        edit = "move";
                        changed = disk.Move(one?.Number ?? 0, random.Next(Blocks));
                        break;
                    default:
                        edit = "resize";
                        (int least, int most) = disk.Lengths(one?.Number ?? 0);
                        changed = disk.Resize(one?.Number ?? 0, random.Next(least, most + 1));
                        break;
                }
            }
            catch (Exception exception) when (exception is IOException or NotSupportedException)
            {
                continue;
            }

            done[edit] = done.GetValueOrDefault(edit) + 1;
            image = changed;
            disk = Open(image);
            string what = $"step {step} was {edit}";
            disk.Damage.Should().BeEmpty(what);
            disk.Faults.Should().BeEmpty(what);
            Accounted(disk).Should().Be(Blocks, what);
            volumes = [.. disk.Partitions.Where(partition => partition.Volume is not null)];
            volumes.Select(FileOf).Should().BeEquivalentTo(files.Keys, what);
            foreach (IMediaVolume volume in volumes.Select(partition => partition.Volume).OfType<IMediaVolume>())
            {
                VolumeCheck.Check(volume).Should().BeEmpty(what);
                string name = volume.List().Single().Path;
                volume.Read(name).Should().Equal(files[name], what);
            }
        }

        done.Keys.Should().BeEquivalentTo("add", "delete", "move", "resize");

        static string FileOf(Partition? partition) => partition?.Volume?.List().Single().Path ?? "";
    }

    /// <summary>
    ///  A volume that grows by much gets a longer table of what is free, which moves its files as one piece, and one
    ///  that shrinks keeps them.
    /// </summary>
    /// <param name="scheme">The scheme.</param>
    /// <param name="small">The size to start with, in megabytes.</param>
    /// <param name="large">The size to grow to.</param>
    [TestMethod]
    [DataRow(PartitionScheme.Apple, 2, 31)]
    [DataRow(PartitionScheme.Apple, 40, 60)]
    [DataRow(PartitionScheme.Atari, 2, 15)]
    [DataRow(PartitionScheme.Atari, 17, 31)]
    public void VolumesAreResized(PartitionScheme scheme, int small, int large)
    {
        const int Room = 64 * Megabyte;
        byte[] contents = new byte[700_000];
        new Random(5).NextBytes(contents);
        byte[] image = PartitionedDisk.Create(new byte[Room * BlockSize], scheme);
        image = Open(image).Add(small * Megabyte);
        int number = Open(image).Partitions[^1].Number;
        image = Write(image, "BIG", contents);
        PartitionedDisk disk = Open(image);
        (int least, int most) = disk.Lengths(number);
        least.Should().BeInRange(contents.Length / BlockSize, small * Megabyte);
        most.Should().BeGreaterThanOrEqualTo(large * Megabyte);
        image = disk.Resize(number, large * Megabyte);
        disk = Open(image);
        IMediaVolume volume = Volume(disk, number);
        VolumeSpace space = volume.Space ?? throw new InvalidOperationException();
        ((long)space.Total * space.UnitBytes).Should().BeInRange((long)(large - 1) * 1024 * 1024, large * 1024L * 1024);
        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.Read("BIG").Should().Equal(contents);

        // All of the new room takes a file, and gives it back.
        byte[] fill = new byte[(space.Free * space.UnitBytes) - 100_000];
        fill.AsSpan().Fill(0x5A);
        byte[] full = Write(image, "FILL", fill);
        Volume(Open(full), number).Read("FILL").Should().Equal(fill);
        Volume(Open(full), number).Read("BIG").Should().Equal(contents);
        Throws<IOException>(() => Open(full).Resize(number, small * Megabyte), "*as small as*");

        (least, most) = disk.Lengths(number);
        image = disk.Resize(number, least);
        disk = Open(image);
        disk.Partitions[^1].Blocks.Length.Should().Be(least);
        Volume(disk, number).Read("BIG").Should().Equal(contents);
        VolumeCheck.Check(Volume(disk, number)).Should().BeEmpty();
        Throws<IOException>(() => disk.Resize(number, least - 1), "*the files in it need*");
        Throws<IOException>(() => disk.Resize(number, Room), "*as large as*");

        byte[] Write(byte[] on, string name, byte[] bytes) => ((IEditableVolume)Volume(Open(on), number)).Write(name, bytes);
    }

    /// <summary>
    ///  A damaged table is listed and not changed, and a fault that the table says how to mend is mended.
    /// </summary>
    [TestMethod]
    public void DamagedTablesAreOnlyListed()
    {
        byte[] image = PartitionedDisk.Create(new byte[10 * Megabyte * BlockSize], PartitionScheme.Apple);
        image = Open(image).Add(2 * Megabyte);
        image = Open(image).Add(2 * Megabyte);

        // A map that counts fewer entries than it has loses the free space's.
        byte[] changed = [.. image];
        foreach (int entry in (int[])[1, 2, 3]) { Entry(changed, entry, count: 3); }
        PartitionedDisk disk = Open(changed);
        disk.Damage.Should().BeEmpty();
        disk.Faults.Should().ContainSingle().Which.Should().Contain("leaves out");
        disk.Repair().Should().Equal(image);

        changed = [.. image];
        Entry(changed, 1, count: 40);
        disk = Open(changed);
        disk.Faults.Should().ContainSingle().Which.Should().Contain("40 entries, and it has 4");
        disk.Repair().Should().Equal(image);

        // One that counts too few before a partition would lose that.
        changed = [.. image];
        Entry(changed, 1, count: 2);
        disk = Open(changed);
        disk.Damage.Should().Equal("The map says that it has 2 entries, and it goes on after them.");
        Throws<InvalidDataException>(() => disk.Repair(), "*damaged*");

        // An entry that is gone takes its partition with it.
        changed = [.. image];
        changed.AsSpan(2 * BlockSize, BlockSize).Clear();
        disk = Open(changed);
        disk.Damage.Should().Contain("The map's entry 2 of 4 is lost.");
        Throws<InvalidDataException>(() => disk.Add(100), "*damaged*");
        Throws<InvalidDataException>(() => disk.Repair(), "*damaged*");

        changed = [.. image];
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan((3 * BlockSize) + 8), AfterMap + 10);
        disk = Open(changed);
        disk.Damage.Should().Equal("Partition 3 is over another, so it is not read.");
        disk.Partitions[2].Volume.Should().BeNull();
        MediaRecognizer.Read(changed, "hda").Single().Notes.Should().Equal(disk.Damage);

        changed = [.. image];
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan((3 * BlockSize) + 12), int.MaxValue);
        Open(changed).Damage.Should().Equal("Partition 3 runs past the disk's end.");

        // A disk of larger blocks is listed.
        changed = [.. image];
        BinaryPrimitives.WriteInt16BigEndian(changed.AsSpan(2), 2048);
        disk = Open(changed);
        disk.Damage.Should().BeEmpty();
        disk.EditProblem.Should().Contain("2048");
        Throws<InvalidDataException>(() => disk.Delete(2), "*2048*");

        // Apple's program for the Apple II spells the types otherwise, and has the free space past the disk's end.
        changed = [.. image];
        "Apple PRODOS\0"u8.CopyTo(changed.AsSpan((2 * BlockSize) + 48));
        "Apple_FREE\0"u8.CopyTo(changed.AsSpan((4 * BlockSize) + 48));
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan((4 * BlockSize) + 8), 10 * Megabyte);
        disk = Open(changed);
        disk.EditProblem.Should().BeNull();
        disk.Faults.Should().BeEmpty();
        disk.Partitions.Should().HaveCount(3);
    }

    /// <summary>
    ///  Damage to an Atari's extended partition is listed, and never followed for ever.
    /// </summary>
    [TestMethod]
    public void DamagedChainsAreOnlyListed()
    {
        const int Slots = 0x1C6;
        byte[] image = PartitionedDisk.Create(new byte[20 * Megabyte * BlockSize], PartitionScheme.Atari);
        for (int count = 0; count < 6; count++) { image = Open(image).Add(2 * Megabyte); }
        BlockRun[] blocks = [.. Open(image).Partitions.Select(partition => partition.Blocks)];
        int second = ((blocks[4].Start - 1) * BlockSize) + Slots + 12;

        // The second link of the chain leads to its start.
        byte[] changed = [.. image];
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan(second + 4), 0);
        PartitionedDisk disk = Open(changed);
        disk.Damage.Should().ContainSingle().Which.Should().Contain("in it already");
        disk.Partitions.Should().HaveCount(5);
        Throws<InvalidDataException>(() => disk.Delete(1), "*damaged*");

        changed = [.. image];
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan(second + 4), int.MaxValue);
        Open(changed).Damage.Should().ContainSingle().Which.Should().Contain("past the disk's end");

        // A partition that would be over its own root sector.
        changed = [.. image];
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan(second - 12 + 4), 0);
        Open(changed).Damage.Should().Contain(damage => damage.Contains("no place of its own"));

        // An extended partition before the ordinary ones.
        changed = [.. image];
        byte[] slot = changed[(Slots + 36)..(Slots + 48)];
        changed.AsSpan(Slots, 36).CopyTo(changed.AsSpan(Slots + 12));
        slot.CopyTo(changed, Slots);
        Open(changed).EditProblem.Should().Contain("before the ordinary ones");

        changed = [.. image];
        BinaryPrimitives.WriteInt32BigEndian(changed.AsSpan(Slots + 12 + 4), 100);
        Open(changed).Damage.Should().ContainSingle().Which.Should().Contain("Partition 2 is over another");
    }

    /// <summary>
    ///  A new table leaves nothing of a volume that had all of the disk, and a 2MG takes no Atari's.
    /// </summary>
    [TestMethod]
    public void ANewTableReplacesAWholeVolume()
    {
        byte[] macintosh = MacFormatter.Volume("Whole", 8 * Megabyte);
        byte[] proDos = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "prodos"), ".po", "WHOLE", kilobytes: 8192);
        foreach (byte[] image in (byte[][])[macintosh, proDos])
        {
            foreach (PartitionScheme scheme in (PartitionScheme[])[PartitionScheme.Apple, PartitionScheme.Atari])
            {
                Throws<IOException>(() => PartitionedDisk.CreateOn(image, "img", scheme), "*already*");
                byte[] made = PartitionedDisk.CreateOn(image, "img", scheme, replace: true);
                MediaReading reading = MediaRecognizer.Read(made, "img").Single();
                reading.Volumes.Should().BeEmpty();
                reading.Partitions?.Scheme.Should().Be(scheme);
            }
        }

        byte[] container = NewImage.Create(NewImage.All.Single(kind => kind.Id == "blank-blocks"), ".2mg", kilobytes: 2048);
        Throws<ArgumentException>(() => PartitionedDisk.CreateOn(container, "2mg", PartitionScheme.Atari), "*2MG*");
        Open(PartitionedDisk.CreateOn(container, "2mg", PartitionScheme.Apple), "2mg").Partitions.Should().ContainSingle();
    }

    /// <summary>
    ///  An Atari's disk stays one when it has another system's partitions alone, or none and no list of bad sectors.
    /// </summary>
    [TestMethod]
    public void AnAtariDiskStaysOne()
    {
        const int BadListAt = 0x1F6;
        byte[] image = PartitionedDisk.Create(new byte[20 * Megabyte * BlockSize], PartitionScheme.Atari);
        image = Open(image).Add(2 * Megabyte);
        image = Open(image).Add(2 * Megabyte);
        PartitionedDisk disk = Open(Open(Open(image).SetType(1, "LNX")).Delete(2));
        disk.Partitions.Should().ContainSingle().Which.Type.Should().Be("LNX");

        image.AsSpan(BadListAt, 4).Fill(0xFF);
        Open(Open(Open(image).Delete(2)).Delete(1)).Partitions.Should().BeEmpty();
        image.AsSpan(BadListAt, 8).Clear();
        disk = Open(Open(Open(image).Delete(2)).Delete(1));
        disk.Partitions.Should().BeEmpty();
        Open(disk.Add(Megabyte)).Partitions.Should().ContainSingle();

        // The list of bad sectors stays on the disk.
        image = Open(image).SetSize(5 * Megabyte);
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(BadListAt), (5 * Megabyte) - 2);
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(BadListAt + 4), 2);
        Throws<IOException>(() => Open(image).SetSize((5 * Megabyte) - 1), "*as small as 5,120K*");
        Open(image).SetSize(6 * Megabyte).Should().HaveCount(6 * Megabyte * BlockSize);
        Throws<IOException>(() => Open(image).Add(int.MaxValue), "*no free run*");
        Throws<IOException>(() => Open(image).Add(length: null, start: -5), "*does not fit*");
    }

    /// <summary>
    ///  Volumes that other programs made, with a label or with clusters of another size, are formatted and resized.
    /// </summary>
    /// <param name="clusterSectors">The sectors to a cluster.</param>
    /// <param name="sectors">The volume's sectors.</param>
    /// <param name="tableSectors">The sectors of a table.</param>
    [TestMethod]
    [DataRow(1, 8271, 32)]
    [DataRow(4, 16425, 16)]
    [DataRow(1, 1000, 4)]
    public void OtherFatVolumesAreResized(int clusterSectors, int sectors, int tableSectors)
    {
        const int Label = 8;
        const int Root = 256;
        byte[] volume = new byte[sectors * BlockSize];
        BinaryPrimitives.WriteInt16LittleEndian(volume.AsSpan(0x0B), BlockSize);
        volume[0x0D] = (byte)clusterSectors;
        volume[0x0E] = 1;
        volume[0x10] = 2;
        BinaryPrimitives.WriteInt16LittleEndian(volume.AsSpan(0x11), Root);
        BinaryPrimitives.WriteInt16LittleEndian(volume.AsSpan(0x13), (short)sectors);
        BinaryPrimitives.WriteInt16LittleEndian(volume.AsSpan(0x16), (short)tableSectors);
        byte[] media = [0xF8, 0xFF, 0xFF, 0xFF];
        media.CopyTo(volume, BlockSize);
        media.CopyTo(volume, (1 + tableSectors) * BlockSize);
        int root = (1 + (2 * tableSectors)) * BlockSize;
        "BOOT       "u8.CopyTo(volume.AsSpan(root));
        volume[root + 11] = Label;

        byte[] image = PartitionedDisk.Create(new byte[20 * Megabyte * BlockSize], PartitionScheme.Atari);
        image = Open(image).Add(sectors);
        image = Open(image).Put(1, volume);
        Volume(Open(image), 1).Name.Should().Be("BOOT");
        Volume(Open(Open(image).Format(1)), 1).Name.Should().BeEmpty();

        byte[] fill = new byte[(Volume(Open(image), 1).Space ?? throw new InvalidOperationException()).Free * clusterSectors * BlockSize];
        new Random(7).NextBytes(fill);
        image = ((IEditableVolume)Volume(Open(image), 1)).Write("FILL", fill);
        foreach (int more in (int[])[1, 2, 3, 4, 5, 9, 100, 16000])
        {
            image = Open(image).Resize(1, sectors + more);
            Volume(Open(image), 1).Read("FILL").Should().Equal(fill);
            VolumeCheck.Check(Volume(Open(image), 1)).Should().BeEmpty();
        }

        Volume(Open(image), 1).Space?.Free.Should().BeGreaterThan(15000 / clusterSectors);

        // A file whose first cluster is marked free, as it is after a crash, is not cut off.
        image = ((IEditableVolume)Volume(Open(image), 1)).Write("LAST", new byte[100]);
        PartitionedDisk disk = Open(image);
        int boot = disk.Partitions[0].Blocks.Start * BlockSize;
        int tables = BinaryPrimitives.ReadInt16LittleEndian(image.AsSpan(boot + 0x16)) * BlockSize;
        int entry = image.AsSpan().IndexOf("LAST       "u8);
        int cluster = BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(entry + 26));
        image.AsSpan(boot + BlockSize + (cluster * 2), 2).Clear();
        image.AsSpan(boot + BlockSize + tables + (cluster * 2), 2).Clear();
        int smaller = disk.Lengths(1).Least - 8;
        Throws<InvalidDataException>(() => Open(image).Resize(1, smaller), "*'LAST' does not read*");
    }

    /// <summary>
    ///  A volume with 12-bit entries keeps its size, and its partition can lose what is after it.
    /// </summary>
    [TestMethod]
    public void NarrowVolumesKeepTheirSize()
    {
        byte[] floppy = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "atarist-1440"), ".st");
        byte[] image = PartitionedDisk.Create(new byte[20 * Megabyte * BlockSize], PartitionScheme.Atari);
        image = Open(image).Add(2 * Megabyte);
        image = Open(image).Put(1, floppy);
        Open(image).Lengths(1).Should().Be((floppy.Length / BlockSize, 2 * Megabyte));
        Throws<NotSupportedException>(() => Open(image).Resize(1, 3 * Megabyte), "*another size*");
        Open(image).Resize(1, 2 * Megabyte).Should().Equal(image);
        image = Open(image).Resize(1, floppy.Length / BlockSize);
        Open(image).Get(1).Should().Equal(floppy);
        Throws<ArgumentException>(() => Open(image).Add(Megabyte, name: "Name", formatted: false), "*no name*");
    }

    /// <summary>
    ///  A volume with a slash in its name, or with a file in its last block, is formatted and keeps its size.
    /// </summary>
    [TestMethod]
    public void OddMacintoshVolumes()
    {
        const int NameAt = (2 * BlockSize) + 36;
        byte[] image = PartitionedDisk.Create(new byte[10 * Megabyte * BlockSize], PartitionScheme.Apple);
        image = Open(image).Add(Megabyte, name: "Backup");
        int start = Open(image).Partitions[1].Blocks.Start * BlockSize;
        "\u0004A/90"u8.CopyTo(image.AsSpan(start + NameAt));
        PartitionedDisk disk = Open(image);
        disk.Partitions[1].Volume?.Name.Should().Contain("90");
        Volume(Open(Open(image).Format(2)), 2).Name.Should().Be("Untitled");

        // Less data than the partition has room for is never more than it has room for.
        const int DataLengthAt = (2 * BlockSize) + 84;
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(DataLengthAt), Megabyte - 2);
        image = Open(image).Resize(2, Megabyte / 2);
        BinaryPrimitives.ReadInt32BigEndian(image.AsSpan(DataLengthAt)).Should().Be(Megabyte / 2);

        // A volume without the two blocks after its last, which has a file.
        byte[] volume = MacFormatter.Volume("Full", Megabyte);
        IEditableVolume full = (IEditableVolume)MediaRecognizer.Read(volume, "img").Single().Volumes.Single();
        VolumeSpace space = full.Space ?? throw new InvalidOperationException();
        volume = full.Write("ALL", new byte[space.Free * space.UnitBytes]);
        int blocks = (volume.Length / BlockSize) - 2;
        image = Open(image).Add(blocks, start: 5 * Megabyte);
        image = Open(image).Put(3, volume.AsSpan(0, blocks * BlockSize));
        disk = Open(image);
        disk.Lengths(3).Least.Should().Be(blocks);
        disk.Resize(3, blocks).Should().Equal(image);
        Throws<IOException>(() => disk.Resize(3, blocks + 1), "*to be resized*");
        Volume(Open(disk.Resize(3, blocks + 2)), 3).Read("ALL").Should().HaveCount((int)(space.Free * space.UnitBytes));
    }

    /// <summary>
    ///  A volume that is much smaller than its partition gets as much of it as it can have when that is resized.
    /// </summary>
    [TestMethod]
    public void SmallVolumesInLargePartitions()
    {
        byte[] image = PartitionedDisk.Create(new byte[150 * Megabyte * BlockSize], PartitionScheme.Apple);
        image = Open(image).Add(100 * Megabyte);
        image = Open(image).Put(2, MacFormatter.Floppy("Small", kilobytes: 800));
        image = ((IEditableVolume)Volume(Open(image), 2)).Write("File", "Hi"u8);
        image = Open(image).Resize(2, 80 * Megabyte);
        Volume(Open(image), 2).Read("File").Should().Equal("Hi"u8.ToArray());
        VolumeCheck.Check(Volume(Open(image), 2)).Should().BeEmpty();
        Open(image).Partitions[1].Blocks.Length.Should().Be(80 * Megabyte);
    }

    /// <summary>
    ///  What another system keeps in its entries stays, its partition doesn't hide which volume starts, and one that the
    ///  image cuts off still lists.
    /// </summary>
    [TestMethod]
    public void OtherSystemsEntriesStay()
    {
        const int NameAt = 16;
        byte[] system = MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img").Data.ToArray();
        byte[] image = PartitionedDisk.Create(new byte[10 * Megabyte * BlockSize], PartitionScheme.Apple);
        image = Open(image).Add(Megabyte, formatted: false);
        image = Open(image).SetType(2, "Apple_UNIX_SVR2");
        image = Open(image).Add(4 * Megabyte);
        image = Open(image).Put(3, system);
        "A\0BC"u8.CopyTo(image.AsSpan((2 * BlockSize) + NameAt));
        byte[] entry = image.AsSpan(2 * BlockSize, BlockSize).ToArray();
        Open(image).Partitions.Select(partition => partition.Starts).Should().Equal(false, false, true);
        image = Open(image).Rename(3, "Other");
        image.AsSpan(2 * BlockSize, BlockSize).SequenceEqual(entry).Should().BeTrue();
        image = Open(image).Add(Megabyte);
        image = Open(image).Put(4, MacFormatter.Volume("Last", Megabyte));
        Throws<InvalidDataException>(() => Open(image).StartFrom(4), "*start code*");

        PartitionedDisk disk = Open(image[..(int)((Open(image).Partitions[3].Blocks.End - 100L) * BlockSize)]);
        disk.Damage.Should().Equal("Partition 4 runs past the disk's end.");
        disk.Partitions[3].Volume?.Name.Should().Be("Last");
        disk.EditProblem.Should().NotBeNull();
    }

    /// <summary>
    ///  Whatever is in the table's bytes, the disk reads, or is none with a table.
    /// </summary>
    /// <param name="scheme">The scheme.</param>
    [TestMethod]
    [DataRow(PartitionScheme.Apple)]
    [DataRow(PartitionScheme.Atari)]
    public void AnyTableReads(PartitionScheme scheme)
    {
        Random random = new(6);
        byte[] image = PartitionedDisk.Create(new byte[2 * Megabyte * BlockSize], scheme);
        for (int count = 0; count < 5; count++) { image = Open(image).Add(400); }
        int[] sectors = scheme == PartitionScheme.Apple ? [0, 1, 2, 3, 4, 5, 6, 7] : [0, .. Open(image).Partitions.Skip(3).Select(partition => partition.Blocks.Start - 1)];
        for (int step = 0; step < 400; step++)
        {
            byte[] changed = [.. image];
            for (int count = random.Next(1, 5); count != 0; count--)
            {
                int first = scheme == PartitionScheme.Apple ? 0 : 0x1C2;
                changed[(sectors[random.Next(sectors.Length)] * BlockSize) + random.Next(first, BlockSize)] = (byte)random.Next(256);
            }

            PartitionedDisk? disk = MediaRecognizer.Read(changed, "img")[0].Partitions;
            if (disk is null or { EditProblem: not null }) { continue; }
            try
            {
                Open(disk.Repair()).Damage.Should().BeEmpty();
            }
            catch (IOException)
            {
                // The partitions are where the table has no way to describe them again.
            }
        }
    }

    /// <summary>
    ///  Volumes too large for one block of the disk to an allocation block, or for the first maps of their trees, take
    ///  files.
    /// </summary>
    [TestMethod]
    public void LargeVolumesAreMade()
    {
        byte[] image = PartitionedDisk.Create(new byte[300 * Megabyte * BlockSize], PartitionScheme.Apple);
        image = Open(image).Add(length: null);
        IEditableVolume volume = (IEditableVolume)Volume(Open(image), 2);
        volume.Space?.UnitBytes.Should().Be(5120);
        VolumeCheck.Check(volume).Should().BeEmpty();
        image = volume.Write("File", "Hi"u8);
        Volume(Open(image), 2).Read("File").Should().Equal("Hi"u8.ToArray());
    }

    /// <summary>
    ///  An IBM PC's fixed disk as FDISK from DOS 3.30 lays it out: a primary DOS partition from cylinder 0's second head,
    ///  and an extended one whose logical drives each follow a boot record of their own. Its volumes read and change,
    ///  and its table does not change.
    /// </summary>
    [TestMethod]
    public void PcPartitionsAreRead()
    {
        // An AT's type 14 drive: 733 cylinders of 7 heads and 17 sectors, 119 sectors each.
        byte[] image = PcDisk(733, 7, 400, 100, 233);
        PartitionedDisk disk = Open(image, "hda");
        disk.Scheme.Should().Be(PartitionScheme.Pc);
        disk.Partitions.Select(partition => partition.Type).Should().Equal("04", "01", "04");
        disk.Partitions.Select(partition => partition.Drive).Should().Equal("C", "D", "E");
        disk.Partitions.Select(partition => partition.Volume?.FileSystem).Should().Equal("FAT16", "FAT12", "FAT16");
        disk.Partitions.Select(partition => partition.Starts).Should().Equal(true, false, false);
        disk.Partitions.Select(partition => partition.Blocks).Should().Equal(new BlockRun(17, 47583), new BlockRun(47617, 11883), new BlockRun(59517, 27710));
        disk.Free.Should().BeEmpty();
        disk.Damage.Should().BeEmpty();
        disk.HasNames.Should().BeFalse();
        disk.Advice.Should().ContainSingle().Which.Should().Contain("before 3.30");
        disk.EditProblem.Should().BeNull();

        // A file goes in the first logical drive, and nothing outside it changes.
        MediaReading reading = MediaRecognizer.Read(image, "hda").Single();
        reading.Format.Should().Be("IBM PC fixed disk");
        reading.Notes.Should().BeEmpty();
        reading.Volumes.Should().HaveCount(3);
        byte[] changed = ((IEditableVolume)reading.Volumes[1]).Write("README.TXT", "Hi"u8);
        BlockRun logical = disk.Partitions[1].Blocks;
        changed.AsSpan(0, logical.Start * BlockSize).SequenceEqual(image.AsSpan(0, logical.Start * BlockSize)).Should().BeTrue();
        changed.AsSpan(logical.End * BlockSize).SequenceEqual(image.AsSpan(logical.End * BlockSize)).Should().BeTrue();
        disk = Open(changed, "hda");
        disk.Partitions[1].Volume?.Read("README.TXT").Should().Equal("Hi"u8.ToArray());
        VolumeCheck.Check(Volume(disk, 2)).Should().BeEmpty();
    }

    /// <summary>
    ///  Damage to an IBM PC's table or chain is listed and never followed for ever, and a disk that is one volume, or
    ///  has a table with nothing in it, is read as such.
    /// </summary>
    [TestMethod]
    public void PcDamageIsListed()
    {
        const int Table = 0x1BE;
        byte[] image = PcDisk(100, 4, 40, 30, 30);
        int second = Open(image).Partitions[2].Blocks.Start - 17;

        // The second boot record of the chain leads to itself.
        byte[] changed = [.. image];
        BinaryPrimitives.WriteUInt32LittleEndian(changed.AsSpan((second * BlockSize) + Table + 16 + 8), (uint)(second - (40 * 68)));
        changed[(second * BlockSize) + Table + 16 + 4] = 0x05;
        PartitionedDisk disk = Open(changed);
        disk.Damage.Should().ContainSingle().Which.Should().Contain("in it already");
        disk.Partitions.Should().HaveCount(3);

        changed = [.. image];
        changed[(second * BlockSize) + 0x1FF] = 0;
        disk = Open(changed);
        disk.Damage.Should().ContainSingle().Which.Should().Contain("no signature");
        disk.Partitions.Should().HaveCount(2);

        changed = [.. image];
        changed[Table + 16] = 0x80;
        Open(changed).Damage.Should().ContainSingle().Which.Should().Contain("More than one");

        // A table with nothing in it, as FDISK leaves when the last partition goes, keeps the first track for itself.
        changed = [.. image];
        changed.AsSpan(Table, 64).Clear();
        disk = Open(changed);
        disk.Partitions.Should().BeEmpty();
        disk.Free.Should().Equal(new BlockRun(17, (100 * 68) - 17));

        // A volume of the whole disk, with the signature at the end of its boot sector, is no table.
        byte[] whole = new byte[100 * 68 * BlockSize];
        PcVolume(whole, 100 * 68, hidden: 0);
        MediaReading reading = MediaRecognizer.Read(whole, "img").Single();
        reading.Partitions.Should().BeNull();
        reading.Volumes.Should().ContainSingle().Which.FileSystem.Should().Be("FAT12");

        // Whatever is in the tables' bytes, the disk reads.
        Random random = new(8);
        int[] records = [0, Open(image).Partitions[1].Blocks.Start - 17, second];
        for (int step = 0; step < 300; step++)
        {
            changed = [.. image];
            for (int count = random.Next(1, 5); count != 0; count--)
            {
                changed[(records[random.Next(records.Length)] * BlockSize) + random.Next(Table, BlockSize)] = (byte)random.Next(256);
            }

            foreach (MediaReading each in MediaRecognizer.Read(changed, "img"))
            {
                _ = each.Partitions?.Partitions.Select(partition => partition.Volume?.List()).ToList();
            }
        }
    }

    /// <summary>
    ///  A partition that Retrocore makes on an AT's type 14 disk has the entry that FDISK from MS-DOS 3.30 wrote for one of
    ///  the same size there, and its volume the boot sector's numbers that FORMAT wrote, from such a disk that the two
    ///  made in Retrocore's PC AT.
    /// </summary>
    [TestMethod]
    public void PcPartitionsAreAsDosMakesThem()
    {
        byte[] image = PartitionedDisk.CreateOn(new byte[733 * 7 * 17 * BlockSize], "hda", PartitionScheme.Pc);
        image = Open(image, "hda").Add(65433);
        image = Open(image, "hda").StartFrom(1);
        image.AsSpan(0x1BE, 16).ToArray().Should().Equal(0x80, 0x01, 0x01, 0x00, 0x04, 0x06, 0x91, 0x25, 0x11, 0x00, 0x00, 0x00, 0x99, 0xFF, 0x00, 0x00);
        image.AsSpan(0x1CE, 48).ContainsAnyExcept((byte)0).Should().BeFalse();
        image.AsSpan((17 * BlockSize) + 0x0B, 0x15).ToArray().Should().Equal(
            0x00, 0x02, 0x04, 0x01, 0x00, 0x02, 0x00, 0x02, 0x99, 0xFF, 0xF8, 0x40, 0x00, 0x11, 0x00, 0x07, 0x00, 0x11, 0x00, 0x00, 0x00);

        PartitionedDisk disk = Open(image, "hda");
        disk.Partitions.Should().ContainSingle().Which.Starts.Should().BeTrue();
        disk.Free.Should().Equal(new BlockRun(65450, 87227 - 65450));
    }

    /// <summary>
    ///  An IBM PC's partitions are made of whole cylinders, the first the primary DOS partition and the rest logical
    ///  drives, and deleted, formatted, given types and made to start, with their files kept.
    /// </summary>
    [TestMethod]
    public void PcPartitionsAreEdited()
    {
        // An AT's type 2 drive: 615 cylinders of 4 heads, 68 sectors each.
        const int Cylinder = 68;
        byte[] image = PartitionedDisk.CreateOn(new byte[615 * Cylinder * BlockSize], "hda", PartitionScheme.Pc);
        PartitionedDisk disk = Open(image, "hda");
        disk.Partitions.Should().BeEmpty();
        disk.Free.Should().Equal(new BlockRun(17, (615 * Cylinder) - 17));
        disk.CanSetSize.Should().BeFalse();

        image = disk.Add(10 * Megabyte);
        image = Open(image, "hda").Add(5 * Megabyte);
        image = Open(image, "hda").Add(length: null);
        disk = Open(image, "hda");
        disk.Partitions.Select(partition => partition.Drive).Should().Equal("C", "D", "E");
        disk.Partitions.Select(partition => partition.Type).Should().Equal("01", "01", "01");
        disk.Partitions.Select(partition => partition.Blocks).Should().Equal(
            new BlockRun(17, (302 * Cylinder) - 17),
            new BlockRun((302 * Cylinder) + 17, (151 * Cylinder) - 17),
            new BlockRun((453 * Cylinder) + 17, (162 * Cylinder) - 17));

        disk.Free.Should().BeEmpty();
        disk.Partitions.Select(partition => partition.Volume?.FileSystem).Should().Equal("FAT12", "FAT12", "FAT12");

        // Each logical drive's volume has the sectors before it from its own boot record, and the chain's second link
        // leads from the extended partition's start, with no length.
        int second = 453 * Cylinder;
        BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan((second + 17) * BlockSize + 0x1C)).Should().Be(17);
        image[(302 * Cylinder * BlockSize) + 0x1CE + 4].Should().Be(0x05);
        BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan((302 * Cylinder * BlockSize) + 0x1CE + 8)).Should().Be(151 * Cylinder);
        BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan((302 * Cylinder * BlockSize) + 0x1CE + 12)).Should().Be(0);

        // The last drive keeps its file when the one before goes, and takes its letter; a new one goes in the gap.
        image = ((IEditableVolume)Volume(disk, 3)).Write("LAST.TXT", "Last"u8);
        image = Open(image, "hda").Delete(2);
        disk = Open(image, "hda");
        disk.Partitions.Select(partition => partition.Drive).Should().Equal("C", "D");
        Volume(disk, 2).Read("LAST.TXT").Should().Equal("Last"u8.ToArray());
        disk.Free.Should().Equal(new BlockRun(302 * Cylinder, 151 * Cylinder));
        image = disk.Add(length: null);
        disk = Open(image, "hda");
        disk.Partitions.Select(partition => partition.Drive).Should().Equal("C", "D", "E");
        Volume(disk, 3).Read("LAST.TXT").Should().Equal("Last"u8.ToArray());
        disk.Damage.Should().BeEmpty();

        // The extended partition stays when its last drive goes, and only logical drives go in it.
        PartitionedDisk empty = Open(Open(disk.Delete(3)).Delete(2));
        empty.Partitions.Should().ContainSingle();
        empty.Free.Should().Equal(new BlockRun(302 * Cylinder, 313 * Cylinder));
        Open(empty.Add(length: null)).Partitions[^1].Drive.Should().Be("D");

        Throws<InvalidDataException>(() => disk.StartFrom(2), "*logical drive*");
        disk = Open(disk.StartFrom(1));
        disk.Partitions.Select(partition => partition.Starts).Should().Equal(true, false, false);
        Throws<ArgumentException>(() => disk.SetType(1, "04"), "*12-bit*");
        Throws<ArgumentException>(() => disk.SetType(2, "63"), "*logical drive*");
        Throws<ArgumentException>(() => disk.SetType(1, "05"), "*extended*");
        Throws<ArgumentException>(() => disk.SetType(1, "4"), "*two hexadecimal digits*");
        PartitionedDisk other = Open(disk.SetType(1, "63"));
        other.Partitions[0].Volume.Should().BeNull();
        other.Partitions[0].Drive.Should().BeNull();
        Throws<ArgumentException>(() => other.Format(1), "*type 63*");
        Throws<IOException>(() => disk.Move(1, Cylinder), "*whole cylinders*");
        Throws<NotSupportedException>(() => disk.SetSize(20 * Megabyte), "*BIOS*");
        Throws<ArgumentException>(() => disk.Format(2, name: "WORK"), "*LABEL*");

        // A volume formatted again is empty, and keeps its size.
        disk = Open(disk.Format(3));
        Volume(disk, 3).List().Should().BeEmpty();
        disk.Lengths(3).Should().Be((disk.Partitions[2].Blocks.Length, disk.Partitions[2].Blocks.Length));
        VolumeCheck.Check(Volume(disk, 3)).Should().BeEmpty();
    }

    /// <summary>
    ///  A disk larger than its BIOS's drive has partitions only on the cylinders that the BIOS reaches, when its table is
    ///  read again, and a primary partition that moves has its volume say where it is.
    /// </summary>
    [TestMethod]
    public void PcPartitionsStayWhereTheBiosReaches()
    {
        // 30,000K is more than an AT's type 2 drive, of 615 cylinders of 4 heads, and less than the next.
        const int Reach = 615 * 68;
        byte[] made = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-hd"), ".hda", kilobytes: 30000);
        PartitionedDisk disk = Open(made, "hda");
        disk.Partitions.Should().ContainSingle().Which.Blocks.End.Should().Be(Reach);
        disk.Free.Should().BeEmpty();

        // The same with a table that FDISK made, whose entries say 4 heads.
        byte[] fdisk = [.. PcDisk(615, 4, 300), .. new byte[2000 * BlockSize]];
        Open(fdisk).Add(length: null).Should().NotBeNull();
        Open(Open(fdisk).Add(length: null)).Partitions[^1].Blocks.End.Should().Be(Reach);

        // A primary partition from the second cylinder moves to another, and its boot sector follows.
        byte[] image = PartitionedDisk.CreateOn(new byte[Reach * BlockSize], "hda", PartitionScheme.Pc);
        image = Open(image).Add(5 * Megabyte, start: 68);
        image = Open(image).Move(1, 680);
        disk = Open(image);
        disk.Partitions[0].Blocks.Start.Should().Be(680);
        BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan((680 * BlockSize) + 0x1C)).Should().Be(680);
        VolumeCheck.Check(Volume(disk, 1)).Should().BeEmpty();
    }

    /// <summary>
    ///  A table made for an IBM PC XT's or a Tandy 1000's drive has its cylinders and heads, which another than the AT's
    ///  can have for the same size, and keeps them for the partitions that are made later.
    /// </summary>
    [TestMethod]
    public void PcTablesFollowTheirDrives()
    {
        // 612 cylinders of 4 heads on the Tandy's adapter, and 306 of 8 on the AT.
        byte[] blank = new byte[612 * 4 * 17 * BlockSize];
        foreach ((PcDriveTable drives, int heads) in ((PcDriveTable, int)[])[(PcDriveTable.Tandy1000, 4), (PcDriveTable.At, 8)])
        {
            byte[] image = PartitionedDisk.CreateOn(blank, "img", PartitionScheme.Pc, drives: drives);
            image = Open(image).Add(5 * Megabyte);
            image = Open(image).Add(5 * Megabyte);
            image[0x1BE + 5].Should().Be((byte)(heads - 1), $"the {drives}'s");
            Open(image).Partitions[1].Blocks.Start.Should().Be((((10240 + 17 + (heads * 17) - 1) / (heads * 17)) * heads * 17) + 17);
        }
    }

    /// <summary>
    ///  The cylinders and heads that a new table follows are those that the machines' BIOSes give a disk of each size.
    /// </summary>
    [TestMethod]
    public void PcGeometryIsTheBiosOwn()
    {
        AtFixedDisk at = new AtFixedDiskAdapter(() => { }).Drives[0];
        XtFixedDisk tandy = new XtFixedDiskAdapter(XtFixedDiskTests.Rom(), 14_318_182).Drives[0];
        XtFixedDisk xt = new XtFixedDiskAdapter(XtFixedDiskTests.IbmRom([306, 375, 306, 306], [2, 8, 6, 4]), 14_318_182).Drives[0];
        IEnumerable<int> sizes = PcDiskGeometry.AtTypes.Concat(PcDiskGeometry.TandyTypes).Concat(PcDiskGeometry.XtTypes)
            .SelectMany(type => (int[])[type.Cylinders * type.Heads * 17, (type.Cylinders * type.Heads * 17) + 1000])
            .Append(2048);

        foreach (int blocks in sizes.Distinct())
        {
            (PcFixedDisk, PcDriveTable)[] machines = [(at, PcDriveTable.At), (tandy, PcDriveTable.Tandy1000), (xt, PcDriveTable.Xt)];
            foreach ((PcFixedDisk drive, PcDriveTable table) in machines)
            {
                drive.Mount(new MemoryBlockDevice(new byte[blocks * BlockSize], isReadOnly: false), "disk.img", "img");
                PcDiskGeometry geometry = PcDiskGeometry.For(blocks, table);
                (geometry.Cylinders, geometry.Heads).Should().Be((drive.Cylinders, drive.Heads), $"{blocks} blocks on the {table}");
                drive.Unmount();
            }
        }
    }

    /// <summary>
    ///  A disk's own cylinders, heads and sectors are those that its partitions were made for, and without any those of an
    ///  AT's drive of its size or else as many as all of it needs.
    /// </summary>
    [TestMethod]
    public void PcDisksHaveTheirOwnGeometry()
    {
        // No table, or one that is no PC's.
        byte[] none = new byte[BlockSize];
        foreach ((long Blocks, PcDiskGeometry Geometry) size in ((long, PcDiskGeometry)[])
            [
                (615 * 4 * 17, new(615, 4, 17)),
                ((615 * 4 * 17) + 1, new(41, 16, 63)),
                (64, new(2, 16, 63)),
                (1024 * 16 * 63, new(1024, 16, 63)),
                ((1024 * 16 * 63) + 1, new(512, 32, 63)),
                (1024L * 128 * 63, new(1024, 128, 63)),
                (1024L * 200 * 63, new(803, 255, 63)),
                (1024L * 255 * 63 * 2, new(1024, 255, 63))
            ])
        {
            PcDiskGeometry.Find(none, size.Blocks).Should().Be(size.Geometry, $"{size.Blocks} blocks");
        }

        // Retrocore's own tables name the machine, whatever partitions are in them.
        byte[] blank = new byte[612 * 4 * 17 * BlockSize];
        PcDiskGeometry Made(PcDriveTable drives)
        {
            byte[] image = PartitionedDisk.CreateOn(blank, "img", PartitionScheme.Pc, drives: drives);
            image = Open(image).Add(5 * Megabyte);
            return PcDiskGeometry.Find(image.AsSpan(0, BlockSize), image.Length / BlockSize);
        }

        Made(PcDriveTable.Tandy1000).Should().Be(new PcDiskGeometry(612, 4, 17));
        Made(PcDriveTable.At).Should().Be(new PcDiskGeometry(306, 8, 17));
        Made(PcDriveTable.Any).Should().Be(new PcDiskGeometry(306, 8, 17), "the size is that of an AT's drive");

        // FDISK's say the heads and sectors by where a partition ends. A wrong place says nothing.
        byte[] master = PcDisk(615, 4, 200)[..BlockSize];
        PcDiskGeometry.Find(master, 615 * 4 * 17).Should().Be(new PcDiskGeometry(615, 4, 17));
        PcDiskGeometry.Find(master, 2 * 615 * 4 * 17).Should().Be(new PcDiskGeometry(615, 4, 17), "the largest drive of 4 heads");
        master[0x1BE + 12]++;
        PcDiskGeometry.Find(master, (615 * 4 * 17) + 1).Should().Be(new PcDiskGeometry(41, 16, 63));
    }

    /// <summary>
    ///  The partitions of a new disk for a 286 clone are made on cylinders of 16 heads and 63 sectors, and fill a larger
    ///  disk than the AT's BIOS has.
    /// </summary>
    [TestMethod]
    public void NewPcDisksPassTheAtsDrives()
    {
        byte[] made = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos-hd"), ".hda", kilobytes: 150_000);
        PartitionedDisk disk = Open(made);
        disk.Partitions.Should().HaveCount(5);
        disk.Partitions[0].Blocks.Start.Should().Be(63);
        made[0x1BE + 5].Should().Be(15);
        (made[0x1BE + 6] & 0x3F).Should().Be(63);
        foreach (Partition partition in disk.Partitions)
        {
            (partition.Blocks.End % (16 * 63)).Should().Be(0);
            VolumeCheck.Check(Volume(disk, partition.Number)).Should().BeEmpty();
        }

        PcDiskGeometry.Find(made.AsSpan(0, BlockSize), 300_000).Should().Be(new PcDiskGeometry(297, 16, 63));
    }

    // An IBM PC's fixed disk of 17 sectors a track, as FDISK and FORMAT from DOS 3.30 make it: a primary DOS partition
    // that starts the machine, and an extended one with logical drives, of the cylinders given. A partition of fewer than
    // 20,740 sectors has a 12-bit table and clusters of 8 sectors, and a larger one a 16-bit table and clusters of 4.
    private static byte[] PcDisk(int cylinders, int heads, int primary, params int[] logicals)
    {
        const int Track = 17;
        int cylinder = heads * Track;
        byte[] image = new byte[cylinders * cylinder * BlockSize];
        int extended = primary * cylinder;

        // DOS's master boot record has code before its table, of which INT 18H stands for the rest here.
        image[0] = 0xCD;
        image[1] = 0x18;
        Record(image, 0, 0, 0x80, Track, (primary * cylinder) - Track);
        if (logicals.Length != 0)
        {
            Record(image, 0, 1, 0, extended, logicals.Sum() * cylinder, type: 0x05);
        }

        int root = extended;
        for (int index = 0; index < logicals.Length; index++)
        {
            int length = logicals[index] * cylinder;
            Record(image, root, 0, 0, Track, length - Track);
            if (index + 1 < logicals.Length)
            {
                Record(image, root, 1, 0, root + length - extended, logicals[index + 1] * cylinder, type: 0x05);
            }

            root += length;
        }

        return image;

        // An entry of a boot record, with the signature, and the volume that it describes. The place of a logical drive
        // is from its boot record.
        void Record(byte[] disk, int at, int index, byte flags, int start, int length, byte type = 0)
        {
            Span<byte> record = disk.AsSpan(at * BlockSize, BlockSize);
            record[0x1FE] = 0x55;
            record[0x1FF] = 0xAA;
            int first = (type == 0x05 && at != 0 ? extended : at) + start;
            if (type == 0)
            {
                type = length < 20740 ? (byte)0x01 : (byte)0x04;
                PcVolume(disk.AsSpan(first * BlockSize, length * BlockSize), length, hidden: start);
            }

            Span<byte> entry = record.Slice(0x1BE + (index * 16), 16);
            entry[0] = flags;
            Chs(first).CopyTo(entry[1..]);
            entry[4] = type;
            Chs(first + length - 1).CopyTo(entry[5..]);
            BinaryPrimitives.WriteUInt32LittleEndian(entry[8..], (uint)start);
            BinaryPrimitives.WriteUInt32LittleEndian(entry[12..], (uint)length);
        }

        // A sector's head, its number with the cylinder's high bits, and the cylinder's low bits, as INT 13H has them.
        byte[] Chs(int sector)
        {
            int at = sector / cylinder;
            int head = sector % cylinder / Track;
            return [(byte)head, (byte)((sector % Track) + 1 | ((at >> 2) & 0xC0)), (byte)at];
        }
    }

    // A volume as DOS 3.30's FORMAT makes one on a fixed disk, with 512 entries in its root directory.
    private static void PcVolume(Span<byte> volume, int sectors, int hidden)
    {
        bool isWide = sectors >= 20740;
        int clusterSectors = isWide ? 4 : 8;
        int tableSectors = 1;
        while (true)
        {
            int clusters = (sectors - 1 - (2 * tableSectors) - 32) / clusterSectors;
            int bytes = isWide ? (clusters + 2) * 2 : (((clusters + 2) * 3) + 1) / 2;
            if ((bytes + BlockSize - 1) / BlockSize <= tableSectors) { break; }
            tableSectors++;
        }

        ReadOnlySpan<byte> jump = [0xEB, 0x34, 0x90];
        jump.CopyTo(volume);
        "MSDOS3.3"u8.CopyTo(volume[3..]);
        BinaryPrimitives.WriteUInt16LittleEndian(volume[0x0B..], BlockSize);
        volume[0x0D] = (byte)clusterSectors;
        BinaryPrimitives.WriteUInt16LittleEndian(volume[0x0E..], 1);
        volume[0x10] = 2;
        BinaryPrimitives.WriteUInt16LittleEndian(volume[0x11..], 512);
        BinaryPrimitives.WriteUInt16LittleEndian(volume[0x13..], (ushort)sectors);
        volume[0x15] = 0xF8;
        BinaryPrimitives.WriteUInt16LittleEndian(volume[0x16..], (ushort)tableSectors);
        BinaryPrimitives.WriteUInt16LittleEndian(volume[0x1C..], (ushort)hidden);
        volume[0x1FE] = 0x55;
        volume[0x1FF] = 0xAA;
        foreach (int table in (int[])[1, 1 + tableSectors])
        {
            Span<byte> entries = volume[(table * BlockSize)..];
            entries[0] = 0xF8;
            entries[1..(isWide ? 4 : 3)].Fill(0xFF);
        }
    }

    private static PartitionedDisk Open(byte[] image, string extension = "img") =>
        MediaRecognizer.Read(image, extension).Select(reading => reading.Partitions).OfType<PartitionedDisk>().Single();

    private static IMediaVolume Volume(PartitionedDisk disk, int number) =>
        disk.Partitions.Single(partition => partition.Number == number).Volume ?? throw new InvalidOperationException("It has no volume.");

    // The blocks that something has, those of the table's own and the root sectors of an Atari's extended partition too.
    private static int Accounted(PartitionedDisk disk)
    {
        int table = disk.Scheme == PartitionScheme.Apple ? 1 : 2;
        int[] ends = [table, .. disk.Partitions.Select(partition => partition.Blocks.End), .. disk.Free.Select(run => run.End)];
        int roots = disk.Partitions.Count(partition => disk.Scheme == PartitionScheme.Atari && !ends.Contains(partition.Blocks.Start));
        return table + roots + disk.Partitions.Sum(partition => partition.Blocks.Length) + disk.Free.Sum(run => run.Length);
    }

    private static (string Type, int Start) Entry(byte[] image, int block, int? count = null)
    {
        Span<byte> entry = image.AsSpan(block * BlockSize, BlockSize);
        if (count is { } all) { BinaryPrimitives.WriteInt32BigEndian(entry[4..], all); }
        return (System.Text.Encoding.ASCII.GetString(entry.Slice(48, 32)).TrimEnd('\0'), BinaryPrimitives.ReadInt32BigEndian(entry[8..]));
    }

    private static void Throws<T>(Action action, string message) where T : Exception => action.Should().Throw<T>().WithMessage(message);
}
