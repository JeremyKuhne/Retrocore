// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for Apple's driver for SCSI hard disks, version 7.3.5, <c>ScsiDriver.asm</c>.
/// </summary>
[TestClass]
public sealed class MacScsiDriverSourceTests
{
    private const int BlockSize = 512;
    private const int DriverSize = 9392;
    private const int DriverBlock = 64;
    private const int DriverBlocks = 32;
    private const int VolumeBlock = DriverBlock + DriverBlocks;

    /// <summary>
    ///  The first entry of the system's queue of mounted volumes.
    /// </summary>
    private const uint FirstVolume = 0x358;

    /// <summary>
    ///  The source assembles without diagnostics to the driver.
    /// </summary>
    [TestMethod]
    public void SourceMatchesItsDigest()
    {
        byte[] driver = AssembleDriver();
        driver.Should().HaveCount(DriverSize);
        Convert.ToHexString(SHA256.HashData(driver)).Should().Be("80DC9E96046FA0DF9C32CB2CDBF856ED0411F2D78700950BCC8592D8A98C36CD");
    }

    /// <summary>
    ///  Apple's ROMs load the driver from a disk's map, and it gives the system both of the disk's volumes, the
    ///  first of which starts the Macintosh. On the SE the driver transfers in the way that its entry in the map
    ///  says; on the Plus it takes a block at a time and waits at every byte until the system has its own SCSI
    ///  Manager.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="transferMode">One command for each block, or for many, which are whole or in two parts.</param>
    /// <param name="blindComputers">The computers on which it doesn't wait at every byte, a bit for each.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("macplus", 1, 7)]
    [DataRow("macse", 0, 7)]
    [DataRow("macse", 1, 7)]
    [DataRow("macse", 2, 7)]
    [DataRow("macse", 1, 0)]
    public void DriverShowsBothVolumes(string id, int transferMode, int blindComputers)
    {
        byte[] system = MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img").Data.ToArray();
        byte[] second = MacFormatter.Floppy("Second", kilobytes: 800);
        byte[] disk = DiskOfTwo(system, second);
        Span<byte> settings = disk.AsSpan((2 * BlockSize) + 136, 20);
        settings[11] = (byte)transferMode;
        settings[13] = (byte)blindComputers;
        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(id));
        MemoryBlockDevice blocks = new(disk, isReadOnly: false);
        machine.Bus.HardDisks[0].Insert(blocks);
        MacDrivesTests.RunUntil(machine, () => MountedVolumes(machine.Bus.Ram).Count == 2, seconds: 60).Should().BeTrue();
        MountedVolumes(machine.Bus.Ram).Should().Equal("System Tools", "Second");
    }

    /// <summary>
    ///  A Macintosh starts from a disk whose partitions were edited: its startup volume moved and grew, so that the map
    ///  of its blocks takes more room, and one was deleted and two were added.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("macplus")]
    [DataRow("macse")]
    public void EditedDiskStarts(string id)
    {
        const int Megabyte = 2048;
        byte[] system = MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img").Data.ToArray();
        byte[] second = MacFormatter.Floppy("Second", kilobytes: 800);
        byte[] image = new byte[40 * Megabyte * BlockSize];
        WriteMap(image, AssembleDriver(), system.Length / BlockSize, second.Length / BlockSize);
        system.CopyTo(image, VolumeBlock * BlockSize);
        second.CopyTo(image, (VolumeBlock * BlockSize) + system.Length);

        image = Edit(disk => disk.Delete(4));
        image = Edit(disk => disk.Add(3 * Megabyte, "hfs", "Added", start: 30 * Megabyte));
        image = Edit(disk => disk.Move(3, 3 * Megabyte));
        image = Edit(disk => disk.Resize(3, 20 * Megabyte));
        image = Edit(disk => disk.Add(length: null, "hfs", "Rest"));
        image = Edit(disk => disk.StartFrom(3));
        PartitionedDisk edited = Partitions(image);
        edited.Partitions.Select(partition => partition.Starts).Should().Equal(false, false, true, false, false);
        edited.Partitions[2].Blocks.Should().Be(new BlockRun(3 * Megabyte, 20 * Megabyte));

        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(id));
        MemoryBlockDevice blocks = new(image, isReadOnly: false);
        machine.Bus.HardDisks[0].Insert(blocks);
        MacDrivesTests.RunUntil(machine, () => MountedVolumes(machine.Bus.Ram).Count == 3, seconds: 90).Should().BeTrue();
        MountedVolumes(machine.Bus.Ram).Should().Equal("System Tools", "Added", "Rest");

        byte[] Edit(Func<PartitionedDisk, byte[]> change) => change(Partitions(image));

        static PartitionedDisk Partitions(byte[] image) =>
            MediaRecognizer.Read(image, "hda").Single().Partitions ?? throw new InvalidOperationException("It has no partitions.");
    }

    /// <summary>
    ///  A new hard disk has the driver, with the sum that Apple's has, and starts a Macintosh once it has a system. Another
    ///  driver is replaced where it is.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void NewDiskStarts()
    {
        const int DriverSum = 63012;
        const int MapEntry = 2 * BlockSize;
        const int Megabyte = 2048;
        byte[] system = MacRoms.LoadDiskOrSkip("system-6.0.8-system-tools.img").Data.ToArray();
        string path = Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.hda");
        byte[] image;
        try
        {
            NewImageKind kind = NewImage.Kinds.Single(kind => kind.Id == "mac-hd");
            image = NewImageFile.Write(path, kind, "First", kilobytes: 20480, system: null, overwrite: false, partitions: [4096, null]);
        }
        finally
        {
            File.Delete(path);
        }

        PartitionedDisk disk = Partitions(image);
        disk.Partitions.Select(partition => partition.Type).Should().Equal("Apple_partition_map", "Apple_Driver43", "Apple_HFS", "Apple_HFS");
        disk.Partitions[1].Blocks.Should().Be(new BlockRun(DriverBlock, DriverBlocks));
        disk.Partitions[2].Volume?.Name.Should().Be("First");
        disk.Advice.Should().BeEmpty();
        BinaryPrimitives.ReadInt32BigEndian(image.AsSpan(MapEntry + 96)).Should().Be(DriverSize);
        BinaryPrimitives.ReadInt32BigEndian(image.AsSpan(MapEntry + 116)).Should().Be(DriverSum);

        // Another driver, which a longer one can't stay in the place of.
        byte[] other = disk.SetDriver(new byte[100]);
        Partitions(other).SetDriver(AssembleDriver()).Should().Equal(image);
        disk.Invoking(disk => disk.SetDriver(new byte[60_000])).Should().Throw<IOException>().WithMessage("*Move or resize*");

        // In a 2MG too.
        byte[] wrapped = TwoImgContainer.Create(4 * Megabyte).Wrap(new byte[4 * Megabyte * BlockSize], locked: false);
        wrapped = MacScsiDriver.Complete(PartitionedDisk.CreateOn(wrapped, ".2mg", PartitionScheme.Apple), ".2mg");
        MediaRecognizer.Read(wrapped, ".2mg").Single(reading => reading.Partitions is not null).Partitions?.Partitions[^1].Type.Should().Be("Apple_Driver43");

        image = disk.Put(3, system);
        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model("macse"));
        machine.Bus.HardDisks[0].Insert(new MemoryBlockDevice(image, isReadOnly: false));
        MacDrivesTests.RunUntil(machine, () => MountedVolumes(machine.Bus.Ram).Count == 2, seconds: 90).Should().BeTrue();
        MountedVolumes(machine.Bus.Ram).Should().Equal("System Tools", "Untitled");

        static PartitionedDisk Partitions(byte[] image) =>
            MediaRecognizer.Read(image, "hda").Single().Partitions ?? throw new InvalidOperationException("It has no partitions.");
    }

    /// <summary>
    ///  Creates a hard disk's image with the driver and two volumes, the first of which starts the Macintosh.
    /// </summary>
    /// <param name="system">The first volume, with a system.</param>
    /// <param name="second">The second volume.</param>
    /// <returns>The image.</returns>
    internal static byte[] DiskOfTwo(ReadOnlySpan<byte> system, ReadOnlySpan<byte> second)
    {
        byte[] disk = new byte[(VolumeBlock * BlockSize) + system.Length + second.Length];
        WriteMap(disk, AssembleDriver(), system.Length / BlockSize, second.Length / BlockSize);
        system.CopyTo(disk.AsSpan(VolumeBlock * BlockSize));
        second.CopyTo(disk.AsSpan((VolumeBlock * BlockSize) + system.Length));
        return disk;
    }

    private static byte[] AssembleDriver()
    {
        string path = MacRomSources.PathOf("ScsiDriver.asm");
        AssemblyOptions options = new("M68000", 0, DriverSize)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblySource source = new(File.ReadAllText(path), path);
        AssemblyResult result = new Assembler.Assembler().Assemble(source, options);
        result.Diagnostics.Should().BeEmpty();
        return result.Sections.Should().ContainSingle().Which.Bytes.ToArray();
    }

    /// <summary>
    ///  Writes the disk's first block and its map: the map itself, the driver and two volumes.
    /// </summary>
    private static void WriteMap(byte[] disk, byte[] driver, int firstBlocks, int secondBlocks)
    {
        Span<byte> first = disk.AsSpan(0, BlockSize);
        "ER"u8.CopyTo(first);
        BinaryPrimitives.WriteUInt16BigEndian(first[2..], BlockSize);
        BinaryPrimitives.WriteInt32BigEndian(first[4..], disk.Length / BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(first[16..], 1);
        BinaryPrimitives.WriteInt32BigEndian(first[18..], DriverBlock);
        BinaryPrimitives.WriteInt16BigEndian(first[22..], (DriverSize + BlockSize - 1) / BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(first[24..], 1);

        WriteEntry(disk, 1, "Apple", "Apple_partition_map", 1, DriverBlock - 1, 0x37);
        WriteEntry(disk, 2, "Macintosh", "Apple_Driver43", DriverBlock, DriverBlocks, 0x7F);
        WriteEntry(disk, 3, "System", "Apple_HFS", VolumeBlock, firstBlocks, 0xB7);
        WriteEntry(disk, 4, "Second", "Apple_HFS", VolumeBlock + firstBlocks, secondBlocks, 0xB7);
        driver.CopyTo(disk, DriverBlock * BlockSize);

        // How the driver is to start, and its settings: the first part of a block has 16 bytes.
        Span<byte> entry = disk.AsSpan(2 * BlockSize, BlockSize);
        BinaryPrimitives.WriteInt32BigEndian(entry[96..], DriverSize);
        "68000"u8.CopyTo(entry[120..]);
        BinaryPrimitives.WriteUInt32BigEndian(entry[136..], 0x0001_0600);
        entry[143] = 16;
    }

    private static void WriteEntry(byte[] disk, int number, string name, string type, int start, int blocks, int status)
    {
        Span<byte> entry = disk.AsSpan(number * BlockSize, BlockSize);
        "PM"u8.CopyTo(entry);
        BinaryPrimitives.WriteInt32BigEndian(entry[4..], 4);
        BinaryPrimitives.WriteInt32BigEndian(entry[8..], start);
        BinaryPrimitives.WriteInt32BigEndian(entry[12..], blocks);
        Encoding.ASCII.GetBytes(name, entry[16..]);
        Encoding.ASCII.GetBytes(type, entry[48..]);
        BinaryPrimitives.WriteInt32BigEndian(entry[84..], blocks);
        BinaryPrimitives.WriteInt32BigEndian(entry[88..], status);
    }

    /// <summary>
    ///  Gets the names of the volumes that the system has mounted, in its order.
    /// </summary>
    /// <param name="ram">The Macintosh's memory.</param>
    /// <returns>The names.</returns>
    internal static List<string> MountedVolumes(ReadOnlySpan<byte> ram)
    {
        List<string> names = [];
        uint volume = BinaryPrimitives.ReadUInt32BigEndian(ram[(int)FirstVolume..]);
        while (volume != 0 && volume < ram.Length - 100 && names.Count < 8)
        {
            ReadOnlySpan<byte> name = ram[((int)volume + 44)..];
            names.Add(Encoding.ASCII.GetString(name.Slice(1, Math.Min(name[0], (byte)27))));
            volume = BinaryPrimitives.ReadUInt32BigEndian(ram[(int)volume..]);
        }

        return names;
    }
}
