// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

// New volumes, the map of their blocks, and what is wrong with one and its repairs.
public sealed partial class MacVolumeChangeTests
{
    /// <summary>
    ///  A new disk has the tables that Apple's Disk Initialization Package writes on one of the same name.
    /// </summary>
    /// <param name="model">The Macintosh.</param>
    /// <param name="system">The disk with its system, which has the package.</param>
    /// <param name="kind">The kind of new disk.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("mac512k", "system-1.1.img", "mac400")]
    [DataRow("macplus", "system-tools-2.0.img", "mac400")]
    [DataRow("macplus", "system-tools-2.0.img", "mac800")]
    [DataRow("macse", "system-6.0.8-system-tools.img", "mac800")]
    [DataRow("macsefdhd", "system-6.0.8-system-tools.img", "mac1440")]
    public void NewDisksAreAsApplesAre(string model, string system, string kind)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(model));
        machine.Bus.Drives.HasExternal = true;
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip(system));
        machine.Run(75 * MacintoshMachine.ClocksPerSecond);

        const string Name = "Our Disk";
        const byte Untouched = 0xAA;
        byte[] ours = NewImage.Create(NewImage.Kinds.Single(each => each.Id == kind), ".img", Name);
        byte[] blank = new byte[ours.Length];
        blank.AsSpan().Fill(Untouched);
        MacFloppyDrive drive = machine.Bus.Drives.External;
        if (kind == "mac1440")
        {
            drive.Insert(Disk35Disk.Load(blank));
        }
        else
        {
            drive.Insert(DiskCopyImage.Create("", blank, [], DiskCopyImage.MacintoshFormat(kind == "mac400" ? 1 : 2)));
        }

        machine.Run(MacintoshMachine.ClocksPerSecond);
        MacRomContractChecker checker = new(machine, MacRomSources.Assembled(model), []);
        checker.RunTo("GetOSEvent::Done");
        MacFileCalls calls = new(machine, checker);

        // DIZero, the package's routine 10, for drive 2: room for its result, the drive, the name and the routine.
        const uint Program = 0x6_0000;
        ReadOnlySpan<ushort> program =
        [
            0x558F, 0x3F3C, 2, 0x4879, (ushort)(MacFileCalls.Name >> 16), (ushort)(MacFileCalls.Name & 0xFFFF),
            0x3F3C, 10, 0xA9E9, 0x301F, 0x60FE
        ];

        for (int index = 0; index < program.Length; index++)
        {
            calls.SetWord(Program + (uint)(2 * index), program[index]);
        }

        calls.SetName(Name);
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = Program };
        checker.RunTo(Program + (uint)(2 * (program.Length - 1)));
        ((short)machine.Processor.Registers.D0).Should().Be(0);

        // Out of the drive, which writes what is only in memory.
        calls.SetName($"{Name}:");
        calls.Bytes(MacFileCalls.Block + 22, 0, 0);
        calls.Call(0xA013).Should().Be(0);
        calls.Call(0xA017).Should().Be(0);
        IMedium ejected = drive.TakeEjected().Single().Medium;
        byte[] theirs = ejected is Disk35Disk mfm ? mfm.ToImage() : ((DiskCopyImage)ejected).Data.ToArray();
        VolumeCheck.Check(Open(theirs)).Should().BeEmpty();
        VolumeCheck.Check(Open(ours)).Should().BeEmpty();
        Check(ours);

        // The catalog's leaf comes after the first tables, the extents' tree, a 128th of the volume's blocks, and a header.
        int leaf = 4 + (((ours.Length / BlockSize) - 6) / 128) + 1;
        for (int block = 0; block < ours.Length / BlockSize; block++)
        {
            byte[] their = Undated(theirs, block);
            byte[] expected = their.AsSpan().ContainsAnyExcept(Untouched) ? their : new byte[BlockSize];
            Undated(ours, block).Should().Equal(expected, $"block {block} is the same");
        }

        // The dates and how often the volume was written are the disk's own.
        byte[] Undated(byte[] disk, int block)
        {
            byte[] copy = disk.AsSpan(block * BlockSize, BlockSize).ToArray();
            if (block == 2 || block == (disk.Length / BlockSize) - 2)
            {
                copy.AsSpan(2, 8).Clear();
                if (kind != "mac400") { copy.AsSpan(70, 4).Clear(); }
            }

            // The root directory's record, after its key of the parent's number and the name.
            if (kind != "mac400" && block == leaf) { copy.AsSpan(14 + 1 + ((6 + Name.Length) | 1) + 10, 8).Clear(); }
            return copy;
        }
    }

    /// <summary>
    ///  Nothing is wrong with Apple's own disks, and as many blocks are free as they say.
    /// </summary>
    /// <param name="disk">The disk.</param>
    [TestMethod]
    [DataRow("system-1.1.img")]
    [DataRow("system-tools-2.0.img")]
    [DataRow("utilities-2.0.1.img")]
    [DataRow("system-6.0.8-system-tools.img")]
    [DataRow("system-6.0.8-utilities-1.img")]
    [DataRow("system-6.0.8-utilities-2.img")]
    [DataRow("system-6.0.8-printing-tools.img")]
    public void ApplesDisksAreMapped(string disk)
    {
        IEditableVolume volume = Open(MacRoms.LoadDiskOrSkip(disk).Data.ToArray());
        VolumeCheck.Check(volume).Should().BeEmpty();
        Repairable(volume).KnowsEveryFile(exactly: true).Should().BeTrue();
        SectorMap map = Repairable(volume).Map();
        VolumeSpace space = volume.Space ?? throw new AssertFailedException("It has no size.");
        map.Sectors.Count(use => use.Kind == SectorKind.Free).Should().Be(space.Free * space.UnitBytes / BlockSize);
        map.Sectors.Where(use => use.Problem is not null).Should().BeEmpty();
    }

    /// <summary>
    ///  A block that no file has, one of a file's that the volume says is free, and one that two files have are found
    ///  and repaired, and the files read as they did.
    /// </summary>
    /// <param name="fileSystem">The file system.</param>
    [TestMethod]
    [DataRow("MFS")]
    [DataRow("HFS")]
    public void DamageIsRepaired(string fileSystem)
    {
        byte[] one = Bytes(3 * AllocationSize, 1);
        byte[] two = Bytes((2 * AllocationSize) - 100, 2);
        byte[] fork = Bytes(700, 3);
        byte[] image = Blank(fileSystem, 400);
        image = Changed(image, volume => volume.Write("One", one));
        image = Changed(image, volume => volume.Write("Two", two, new(Macintosh: new(new byte[16], fork, 1000, 2000))));
        VolumeCheck.Check(Open(image)).Should().BeEmpty();
        SectorMap map = Repairable(Open(image)).Map();
        int[] ones = Places("One");
        int[] twos = Places("Two");
        ones.Should().HaveCount(3 * AllocationSize / BlockSize);
        twos.Should().HaveCount(3 * AllocationSize / BlockSize);
        Repairable(Open(image)).ReadSector(ones[1]).Should().Equal(one[BlockSize..(2 * BlockSize)]);

        // Lost: the last blocks are marked as in use. The repair gives them back.
        int[] last = [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Kind == SectorKind.Free).TakeLast(2)];
        byte[] damaged = Repairable(Open(image)).Mark(last, free: false);
        Free(damaged).Should().Be(Free(image) - 1);
        Repaired(damaged, VolumeRepairKind.MarkFree, "*in use, but no file has them.");
        Free(Repaired(damaged, VolumeRepairKind.MarkFree, "*")).Should().Be(Free(image));

        // Free: the last block of a file. A change is refused until it is marked again.
        damaged = Repairable(Open(image)).Mark(ones[^2..], free: true);
        Refused<InvalidDataException>(damaged, volume => volume.Write("Three", [1]));
        Repaired(damaged, VolumeRepairKind.MarkUsed, "One has*free*");

        // Shared: a file goes on into the other's blocks. Its copy takes none that anything has.
        damaged = [.. image];
        if (fileSystem == "MFS")
        {
            // The first file's blocks are 2 to 4, and the other's 5 and 6. The map's 12 bits for block 3 say that 4 is
            // next: now 6 is.
            Span<byte> next = damaged.AsSpan((2 * BlockSize) + 64 + 2, 1);
            next[0].Should().Be(4);
            next[0] = 6;
        }
        else
        {
            // The first file has one run, of three blocks, which now starts two later.
            Span<byte> run = Record(damaged, "One")[74..];
            BinaryPrimitives.WriteUInt16BigEndian(run, (ushort)(BinaryPrimitives.ReadUInt16BigEndian(run) + 2));
        }

        byte[] was = Open(damaged).Read("One");
        IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(Open(damaged));
        VolumeRepair repair = faults.Select(fault => fault.Repair).OfType<VolumeRepair>().First(each => each.Kind == VolumeRepairKind.Separate);
        repair.Path.Should().Be("Two");
        damaged = repair.Apply(Open(damaged));
        IEditableVolume mended = Open(damaged);
        mended.Read("One").Should().Equal(was);
        mended.Read("Two").Should().Equal(two);
        MacBinaryOf(mended).Should().Equal(fork);
        while (VolumeCheck.Check(Open(damaged)).FirstOrDefault(fault => fault.Repair is not null)?.Repair is { } other)
        {
            other.Kind.Should().NotBe(VolumeRepairKind.Separate);
            damaged = other.Apply(Open(damaged));
        }

        VolumeCheck.Check(Open(damaged)).Should().BeEmpty();
        Check(damaged);

        int[] Places(string file) => [.. Enumerable.Range(0, map.Sectors.Count).Where(index => map.Sectors[index].Files.Contains(file))];

        byte[] Repaired(byte[] broken, VolumeRepairKind kind, string text)
        {
            VolumeFault fault = VolumeCheck.Check(Open(broken)).Should().ContainSingle().Which;
            fault.Text.Should().Match(text);
            fault.Repair?.Kind.Should().Be(kind);
            byte[] good = fault.Repair?.Apply(Open(broken)) ?? [];
            VolumeCheck.Check(Open(good)).Should().BeEmpty();
            Check(good);
            Open(good).Read("One").Should().Equal(one);
            Open(good).Read("Two").Should().Equal(two);
            return good;
        }

        static byte[] MacBinaryOf(IEditableVolume volume) =>
            Retrocore.Media.Macintosh.MacBinaryFile.From(volume, "Two")?.Attributes?.Resources.ToArray() ?? [];
    }

    /// <summary>
    ///  What has no repair is said: a file with one block twice, one number for two files, a piece of no file, and what
    ///  is in use when the volume's counts don't agree.
    /// </summary>
    [TestMethod]
    public void DamageWithNoRepairIsFound()
    {
        byte[] image = Changed(Blank("HFS", 400), volume => volume.Write("One", Bytes(AllocationSize, 1)));
        image = Changed(image, volume => volume.Write("Two", Bytes(AllocationSize, 2)));

        // The second run is the first one again.
        byte[] damaged = [.. image];
        Record(damaged, "One").Slice(74, 4).CopyTo(Record(damaged, "One")[78..]);
        Unrepaired(damaged, "One has a block twice.");

        damaged = [.. image];
        Record(image, "One").Slice(20, 4).CopyTo(Record(damaged, "Two")[20..]);
        Unrepaired(damaged, "'Two' has a number of another's*");

        damaged = [.. image];
        Record(damaged, "One").Slice(74, 2).Fill(0xFF);
        Unrepaired(damaged, "One has a block that is outside the volume.", "One: *", "*in use, but no file has*");

        // The count of files is one more, so a file may be missing, and what no file has may be its.
        damaged = Repairable(Open(image)).Mark([700], free: false);
        damaged[(2 * BlockSize) + 87]++;
        Unrepaired(damaged, "*in use, but no file has*so there is no repair.");

        // A piece of a directory's, which has none: its record in the extents tree has a key of 7 bytes and three runs.
        damaged = [.. image];
        Span<byte> tree = damaged.AsSpan(4 * BlockSize, 2 * BlockSize);
        tree[15] = 1;
        tree[19] = 1;
        tree[23] = 1;
        tree[27] = 1;
        tree[31] = 1;
        Span<byte> leaf = tree[BlockSize..];
        leaf[8] = Leaf;
        leaf[9] = 1;
        leaf[11] = 1;
        ((ReadOnlySpan<byte>)[7, 0, 0, 0, 0, 2, 0, 0, 0, 100, 0, 1]).CopyTo(leaf[14..]);
        leaf[511] = 14;
        leaf[509] = 14 + 8 + 12;
        Repairable(Open(damaged)).KnowsEveryFile(exactly: false).Should().BeFalse();
        VolumeFault piece = VolumeCheck.Check(Open(damaged)).Should().ContainSingle().Which;
        piece.Text.Should().Match("File 2 has*free*");
        damaged = piece.Repair?.Apply(Open(damaged)) ?? [];
        VolumeCheck.Check(Open(damaged)).Should().BeEmpty();
        Repairable(Open(damaged)).CanSeparate("One").Should().BeFalse();

        // The extents tree is one block longer, so it has the catalog's first.
        damaged = [.. image];
        damaged[(2 * BlockSize) + 137]++;
        Unrepaired(damaged, "The catalog has a block that one of the volume's own tables has too.");
        Refused<InvalidDataException>(damaged, volume => volume.Write("Three", [1]));

        // The catalog is one block longer, so it has a file's.
        damaged = [.. image];
        damaged[(2 * BlockSize) + 153]++;
        Unrepaired(damaged, "One has a block that one of the volume's own tables has too.", "One has*the directory's.");

        // A name that is longer than its key is not compared with others.
        damaged = [.. image];
        int name = damaged.AsSpan().IndexOf("\u0003One"u8);
        damaged[name] = 20;
        Unrepaired(damaged, "The catalog has a record whose name*", "Its catalog or extents tree is not in order.", "*in use, but no file has*");

        // The extents tree has no leaf, but counts a record, which can have the list of bad blocks.
        damaged = Repairable(Open(image)).Mark([700], free: false);
        damaged[(4 * BlockSize) + 14 + 9] = 1;
        Unrepaired(damaged, "*in use, but no file has*so there is no repair.");

        // A file is beside the root directory: its parent is 1.
        damaged = [.. image];
        damaged[damaged.AsSpan().IndexOf("\u0003One"u8) - 1] = 1;
        VolumeCheck.Check(Open(damaged))[0].Text.Should().StartWith("The catalog has more beside the root directory");

        // One more block on an 800K disk is the information's copy.
        damaged = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "mac800"), ".img", name: null);
        damaged[(2 * BlockSize) + 19]++;
        Unrepaired(damaged, "Its blocks go on into the copy of its information.");

        // The map of blocks is where a table is.
        damaged = [.. image];
        damaged[(2 * BlockSize) + 15] = 16;
        VolumeCheck.Check(Open(damaged))[0].Text.Should().Be("Its map of blocks is not between its information and its first block.");
        Refused<InvalidDataException>(damaged, volume => Repairable(volume).Mark([700], free: false));

        // A map of blocks that is outside the image has nothing to show.
        damaged = [.. image];
        damaged.AsSpan((2 * BlockSize) + 14, 2).Fill(0xFF);
        Unrepaired(damaged, "Its map of blocks is outside the image.", "Its map of blocks is outside the image.");

        static void Unrepaired(byte[] broken, params string[] texts)
        {
            IReadOnlyList<VolumeFault> faults = VolumeCheck.Check(Open(broken));
            faults.Where(fault => fault.Repair is not null).Should().BeEmpty();
            faults.Should().HaveCount(texts.Length);
            foreach ((string text, VolumeFault fault) in texts.Zip(faults)) { fault.Text.Should().Match(text); }
        }
    }

    /// <summary>
    ///  An MFS directory that is in half of an allocation block has all of it, and a file that has it too stops every
    ///  change.
    /// </summary>
    [TestMethod]
    public void DirectoryAmongTheBlocksIsKept()
    {
        // The directory's last block is the first half of allocation block 2, whose 12 bits in the map are $FFF.
        const int Map = (2 * BlockSize) + 64;
        byte[] image = Blank("MFS", 400);
        image[(2 * BlockSize) + 29] = 15;
        image[Map] = 0xFF;
        image[Map + 1] = 0xF0;
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan((2 * BlockSize) + 34), (ushort)(Free(image) - 1));
        byte[] one = Bytes(2 * AllocationSize, 1);
        image = Open(image).Write("One", one);
        VolumeCheck.Check(Open(image)).Should().BeEmpty();
        Repairable(Open(image)).KnowsEveryFile(exactly: true).Should().BeTrue();
        Repairable(Open(image)).Map().Sectors[16].Kind.Should().Be(SectorKind.Directory);

        // To say that a file's first block is in use changes nothing, as it is.
        Repairable(Open(image)).Mark([17], free: false).Should().Equal(image);
        Open(image).Read("One").Should().Equal(one);

        // The file's first block is the directory's.
        int entry = image.AsSpan(4 * BlockSize).IndexOf("\u0003One"u8) + (4 * BlockSize) - 50;
        image[entry + 23].Should().Be(3);
        image[entry + 23] = 2;
        IEditableVolume damaged = Open(image);
        damaged.Problems.Should().Contain("One has a block that one of the volume's own tables has too.");
        VolumeCheck.Check(damaged).Where(fault => fault.Repair is not null).Should().BeEmpty();
        Refused<InvalidDataException>(image, volume => volume.Delete("One"));
    }

    private static IRepairableVolume Repairable(IEditableVolume volume) => volume.Should().BeAssignableTo<IRepairableVolume>().Which;
}
