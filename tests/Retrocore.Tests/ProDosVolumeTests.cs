// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Independent raw-block tests for the shared ProDOS filesystem.
/// </summary>
[TestClass]
public sealed class ProDosVolumeTests
{
    /// <summary>
    ///  Root and nested files read from raw blocks; a sapling and overwrite preserve unrelated data.
    /// </summary>
    /// <param name="blocks">The physical block count.</param>
    [TestMethod]
    [DataRow(280)]
    [DataRow(800)]
    public void ReadsAndPatchesRawBlocks(int blocks)
    {
        byte[] image = MediaExplorerFixtures.ProDos(blocks);
        byte[] original = (byte[])image.Clone();
        ProDosVolume volume = ProDosVolume.Read(image);
        volume.Name.Should().Be("WORK");
        volume.List().Select(file => file.Name).Should().Equal("DIR", "OLD");
        volume.List("DIR").Should().ContainSingle().Which.Path.Should().Be("DIR/CHILD");
        volume.Read("DIR/CHILD").Should().Equal("CHILD"u8.ToArray());
        volume.Read("OLD").Should().Equal("OLD"u8.ToArray());

        byte[] data = [.. Enumerable.Range(0, 513).Select(index => (byte)index)];
        byte[] changed = volume.Inject("DIR/NEW", data, new(Type: "TXT", Address: 0x1234));
        changed.Length.Should().Be(image.Length);
        changed[20 * 512].Should().Be(0xA5);
        ProDosVolume next = ProDosVolume.Read(changed);
        next.Read("DIR/NEW").Should().Equal(data);
        next.List("DIR").Single(file => file.Name == "NEW").Type.Should().Be("TXT");
        next.List("DIR").Single(file => file.Name == "NEW").Address.Should().Be(0x1234);
        next.Read("OLD").Should().Equal("OLD"u8.ToArray());
        FluentActions.Invoking(() => volume.Inject("OLD", [1])).Should().Throw<IOException>().WithMessage("*--overwrite*");
        byte[] replaced = volume.Inject("OLD", "XYZ"u8, overwrite: true);
        ProDosVolume.Read(replaced).Read("OLD").Should().Equal("XYZ"u8.ToArray());
        if (blocks == 280) { SosVolume.ReadBlocks(replaced).ReadFile("OLD").Should().Equal("XYZ"u8.ToArray()); }
        image.Should().Equal(original);
    }

    /// <summary>
    ///  Sparse saplings and trees read zeros for holes; a directory loop is rejected.
    /// </summary>
    [TestMethod]
    public void SparseFilesAndDirectoryLoops()
    {
        byte[] raw = MediaExplorerFixtures.ProDos(800);
        Span<byte> entry = MediaExplorerFixtures.Block(raw, 2).Slice(4 + (3 * 0x27), 0x27);
        MediaExplorerFixtures.Entry(entry, "SPARSE", 2, 10, 3, 1025, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(raw, 2), 0x25, 3);
        MediaExplorerFixtures.Point(MediaExplorerFixtures.Block(raw, 10), 1, 11);
        MediaExplorerFixtures.Block(raw, 11)[0] = 0x42;
        MediaExplorerFixtures.Mark(raw, 10, free: false);
        MediaExplorerFixtures.Mark(raw, 11, free: false);
        byte[] sparse = ProDosVolume.Read(raw).Read("SPARSE");
        sparse.Length.Should().Be(1025);
        sparse[..512].Should().OnlyContain(value => value == 0);
        sparse[512].Should().Be(0x42);
        sparse[1024].Should().Be(0);

        byte[] tree = MediaExplorerFixtures.ProDos(800);
        entry = MediaExplorerFixtures.Block(tree, 2).Slice(4 + (3 * 0x27), 0x27);
        MediaExplorerFixtures.Entry(entry, "TREE", 3, 10, 3, (256 * 512) + 1, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(tree, 2), 0x25, 3);
        MediaExplorerFixtures.Point(MediaExplorerFixtures.Block(tree, 10), 1, 11);
        MediaExplorerFixtures.Point(MediaExplorerFixtures.Block(tree, 11), 0, 12);
        MediaExplorerFixtures.Block(tree, 12)[0] = 0x43;
        MediaExplorerFixtures.Mark(tree, 10, free: false);
        MediaExplorerFixtures.Mark(tree, 11, free: false);
        MediaExplorerFixtures.Mark(tree, 12, free: false);
        byte[] data = ProDosVolume.Read(tree).Read("TREE");
        data.Length.Should().Be((256 * 512) + 1);
        data[..(256 * 512)].Should().OnlyContain(value => value == 0);
        data[^1].Should().Be(0x43);

        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(raw, 2), 2, 2);
        FluentActions.Invoking(() => ProDosVolume.Read(raw)).Should().Throw<InvalidDataException>().WithMessage("*loops*");
    }

    /// <summary>
    ///  The final physical block of a 32 MB image is preserved beyond ProDOS's 65,535 addressable blocks.
    /// </summary>
    [TestMethod]
    public void PreservesTheLastPhysicalBlock()
    {
        byte[] raw = MediaExplorerFixtures.ProDos(65536);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(raw, 2), 0x29, 65535);
        MediaExplorerFixtures.Block(raw, 65535)[0] = 0xA5;
        ProDosVolume volume = ProDosVolume.Read(raw);
        volume.List().Select(file => file.Name).Should().Equal("DIR", "OLD");
        byte[] changed = volume.Inject("NEW", [1]);
        changed[^512].Should().Be(0xA5);
    }

    /// <summary>
    ///  Extended GS/OS storage is listed but cannot be read or ownership-checked for mutation.
    /// </summary>
    [TestMethod]
    public void RejectsExtendedStorage()
    {
        byte[] raw = MediaExplorerFixtures.ProDos(280);
        Span<byte> entry = MediaExplorerFixtures.Block(raw, 2).Slice(4 + (3 * 0x27), 0x27);
        MediaExplorerFixtures.Entry(entry, "EXT", 5, 10, 1, 3, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(raw, 2), 0x25, 3);
        ProDosVolume volume = ProDosVolume.Read(raw);
        volume.List().Select(file => file.Name).Should().Contain("EXT");
        FluentActions.Invoking(() => volume.Read("EXT")).Should().Throw<NotSupportedException>().WithMessage("*extended*");
        byte[] original = (byte[])raw.Clone();
        FluentActions.Invoking(() => volume.Inject("NEW", [1])).Should().Throw<NotSupportedException>().WithMessage("*ownership*");
        raw.Should().Equal(original);
    }

    /// <summary>
    ///  Shared path and overwrite rules reject traversal and locked files before mutation.
    /// </summary>
    [TestMethod]
    public void RejectsTraversalAndLockedFiles()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        ProDosVolume volume = ProDosVolume.Read(image);
        FluentActions.Invoking(() => volume.Read("../OLD")).Should().Throw<ArgumentException>();
        MediaExplorerFixtures.Block(image, 2)[4 + (2 * 0x27) + 0x1E] = 0x61;
        byte[] original = (byte[])image.Clone();
        FluentActions.Invoking(() => ProDosVolume.Read(image).Inject("OLD", [1], overwrite: true))
            .Should().Throw<IOException>().WithMessage("*locked*");

        image.Should().Equal(original);
    }

    /// <summary>
    ///  Shared blocks in a nested file are rejected before an overwrite can free them.
    /// </summary>
    [TestMethod]
    public void RejectsCrossLinkedOwnership()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> child = MediaExplorerFixtures.Block(image, 7).Slice(4 + 0x27, 0x27);
        MediaExplorerFixtures.Word(child, 0x11, 9);
        byte[] original = (byte[])image.Clone();
        FluentActions.Invoking(() => ProDosVolume.Read(image).Inject("OLD", [1], overwrite: true))
            .Should().Throw<InvalidDataException>().WithMessage("*shared*");

        image.Should().Equal(original);
    }

    /// <summary>
    ///  The root directory has 51 fixed slots and never grows a fifth block.
    /// </summary>
    [TestMethod]
    public void RootDirectoryStopsAt51Slots()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        int index = 0;
        for (int block = 2; block <= 5; block++)
        {
            Span<byte> directory = MediaExplorerFixtures.Block(image, block);
            for (int slot = block == 2 ? 1 : 0; slot < 13; slot++, index++)
            {
                MediaExplorerFixtures.Entry(directory.Slice(4 + (slot * 0x27), 0x27),
                    $"F{index}", 1, 0, 0, 0, 6, 0, 0xE3);
            }
        }

        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(image, 2), 0x25, 51);
        byte[] original = (byte[])image.Clone();
        FluentActions.Invoking(() => ProDosVolume.Read(image).Inject("NEW", [1]))
            .Should().Throw<IOException>().WithMessage("*51*");

        image.Should().Equal(original);
    }

    /// <summary>
    ///  Growing a subdirectory updates its parent entry's blocks and EOF.
    /// </summary>
    [TestMethod]
    public void SubdirectoryGrowthUpdatesParent()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> directory = MediaExplorerFixtures.Block(image, 7);
        for (int slot = 2; slot < 13; slot++)
        {
            MediaExplorerFixtures.Entry(directory.Slice(4 + (slot * 0x27), 0x27),
                $"F{slot}", 1, 0, 0, 0, 6, 0, 0xE3);
        }

        MediaExplorerFixtures.Word(directory, 0x25, 12);
        Span<byte> parent = MediaExplorerFixtures.Block(image, 2).Slice(4 + 0x27, 0x27);
        MediaExplorerFixtures.Word(parent, 0x13, 1);
        parent[0x15] = 0;
        parent[0x16] = 2;
        byte[] changed = ProDosVolume.Read(image).Inject("DIR/NEW", [1]);
        Span<byte> updated = MediaExplorerFixtures.Block(changed, 2).Slice(4 + 0x27, 0x27);
        (updated[0x13] | (updated[0x14] << 8)).Should().Be(2);
        (updated[0x15] | (updated[0x16] << 8) | (updated[0x17] << 16)).Should().Be(1024);
        ProDosVolume.Read(changed).Read("DIR/NEW").Should().Equal(1);
    }

    /// <summary>
    ///  A relative directory named like the volume is distinct from a leading-slash volume path.
    /// </summary>
    [TestMethod]
    public void RelativeAndVolumeQualifiedPathsStayDistinct()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> root = MediaExplorerFixtures.Block(image, 2);
        MediaExplorerFixtures.Entry(root.Slice(4 + (3 * 0x27), 0x27), "WORK", 13, 10, 1, 512, 15, 0, 0xE3);
        MediaExplorerFixtures.Word(root, 0x25, 3);
        Span<byte> directory = MediaExplorerFixtures.Block(image, 10);
        directory[4] = 0xE4;
        "WORK"u8.CopyTo(directory[5..]);
        directory[0x23] = 0x27;
        directory[0x24] = 0x0D;
        MediaExplorerFixtures.Word(directory, 0x25, 1);
        MediaExplorerFixtures.Word(directory, 0x27, 2);
        MediaExplorerFixtures.Entry(directory.Slice(4 + 0x27, 0x27), "CHILD", 1, 11, 1, 1, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(directory, 4 + 0x27 + 0x25, 10);
        MediaExplorerFixtures.Block(image, 11)[0] = 0x42;
        MediaExplorerFixtures.Mark(image, 10, free: false);
        MediaExplorerFixtures.Mark(image, 11, free: false);
        ProDosVolume volume = ProDosVolume.Read(image);
        volume.Read("WORK/CHILD").Should().Equal(0x42);
        volume.Read("/WORK/OLD").Should().Equal("OLD"u8.ToArray());
        volume.List("/WORK").Select(file => file.Name).Should().Contain(["DIR", "OLD", "WORK"]);
        volume.List("WORK").Should().ContainSingle().Which.Name.Should().Be("CHILD");
    }

    /// <summary>
    ///  Destination traversal does not make an outer directory look shared when creating or replacing two levels deep.
    /// </summary>
    [TestMethod]
    public void NestedInjectionDoesNotClaimTraversedDirectories()
    {
        byte[] image = Nested();
        ProDosVolume volume = ProDosVolume.Read(image);
        byte[] created = volume.Inject("OUTER/INNER/NEW", [1]);
        ProDosVolume next = ProDosVolume.Read(created);
        next.Read("OUTER/INNER/NEW").Should().Equal(1);
        next.Read("OUTER/CHILD").Should().Equal("CHILD"u8.ToArray());
        byte[] replaced = next.Inject("OUTER/INNER/OLD", [2], overwrite: true);
        ProDosVolume.Read(replaced).Read("OUTER/INNER/OLD").Should().Equal(2);
        ProDosVolume.Read(replaced).Read("OUTER/INNER/NEW").Should().Equal(1);
    }

    /// <summary>
    ///  A one-block root is full at 12 slots and never grows another block.
    /// </summary>
    [TestMethod]
    public void OneBlockRootNeverGrows()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(image, 2), 2, 0);
        FillRoot(image, 2, 12);
        byte[] original = (byte[])image.Clone();
        ProDosVolume volume = ProDosVolume.Read(image);
        volume.List().Should().HaveCount(12);
        FluentActions.Invoking(() => volume.Inject("NEW", [1]))
            .Should().Throw<IOException>().WithMessage("*12*");

        image.Should().Equal(original);
        MediaExplorerFixtures.Block(image, 2)[2..4].ToArray().Should().Equal(0, 0);
    }

    /// <summary>
    ///  A fifth existing root block is listed and supplies capacity beyond 51 slots.
    /// </summary>
    [TestMethod]
    public void ExistingFifthRootBlockIsUsed()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        FillRoot(image, 5, 51);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(image, 5), 2, 10);
        Span<byte> fifth = MediaExplorerFixtures.Block(image, 10);
        MediaExplorerFixtures.Word(fifth, 0, 5);
        MediaExplorerFixtures.Entry(fifth.Slice(4, 0x27), "FIFTH", 1, 0, 0, 0, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(image, 2), 0x25, 52);
        MediaExplorerFixtures.Mark(image, 10, free: false);
        ProDosVolume volume = ProDosVolume.Read(image);
        volume.List().Should().HaveCount(52);
        volume.List().Select(file => file.Name).Should().Contain("FIFTH");
        byte[] changed = volume.Inject("NEW", [1]);
        ProDosVolume.Read(changed).Read("NEW").Should().Equal(1);
        MediaExplorerFixtures.Block(changed, 10)[4 + 0x27].Should().Be(0x13);
    }

    /// <summary>
    ///  Root continuation blocks cannot be boot blocks or any block in the volume bitmap.
    /// </summary>
    /// <param name="blocks">The physical block count.</param>
    /// <param name="reserved">The reserved continuation block.</param>
    [TestMethod]
    [DataRow(280, 1)]
    [DataRow(280, 6)]
    [DataRow(8192, 7)]
    public void RootChainRejectsReservedBlocks(int blocks, int reserved)
    {
        byte[] image = MediaExplorerFixtures.ProDos(blocks);
        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(image, 5), 2, reserved);
        Span<byte> continuation = MediaExplorerFixtures.Block(image, reserved);
        continuation.Clear();
        MediaExplorerFixtures.Word(continuation, 0, 5);
        FluentActions.Invoking(() => ProDosVolume.Read(image))
            .Should().Throw<InvalidDataException>().WithMessage("*reserved*");
    }

    /// <summary>
    ///  A subdirectory key cannot name boot block zero, even when it is not reached through a root continuation.
    /// </summary>
    [TestMethod]
    public void SubdirectoryRejectsBootBlockZero()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> entry = MediaExplorerFixtures.Block(image, 2).Slice(4 + 0x27, 0x27);
        MediaExplorerFixtures.Word(entry, 0x11, 0);
        ProDosVolume volume = ProDosVolume.Read(image);
        FluentActions.Invoking(() => volume.List("DIR"))
            .Should().Throw<InvalidDataException>().WithMessage("*reserved*");
    }

    /// <summary>
    ///  A target's seedling or index cannot alias a directory block before overwrite.
    /// </summary>
    /// <param name="indexed">Whether the alias is a sapling data pointer.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void OverwriteRejectsDirectoryBlockAliases(bool indexed)
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> entry = MediaExplorerFixtures.Block(image, 2).Slice(4 + (2 * 0x27), 0x27);
        if (indexed)
        {
            MediaExplorerFixtures.Entry(entry, "OLD", 2, 10, 2, 513, 6, 0, 0xE3);
            MediaExplorerFixtures.Point(MediaExplorerFixtures.Block(image, 10), 0, 7);
            MediaExplorerFixtures.Mark(image, 10, free: false);
        }
        else
        {
            MediaExplorerFixtures.Word(entry, 0x11, 7);
        }

        byte[] original = (byte[])image.Clone();
        FluentActions.Invoking(() => ProDosVolume.Read(image).Inject("OLD", [1], overwrite: true))
            .Should().Throw<InvalidDataException>().WithMessage("*directory*");

        image.Should().Equal(original);
        ProDosVolume.Read(image).List("DIR").Should().ContainSingle().Which.Name.Should().Be("CHILD");
    }

    private static byte[] Nested()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        Span<byte> root = MediaExplorerFixtures.Block(image, 2);
        Span<byte> outerEntry = root.Slice(4 + 0x27, 0x27);
        MediaExplorerFixtures.Entry(outerEntry, "OUTER", 13, 7, 1, 512, 15, 0, 0xE3);
        Span<byte> outer = MediaExplorerFixtures.Block(image, 7);
        outer[4] = 0xE5;
        "OUTER"u8.CopyTo(outer[5..]);
        MediaExplorerFixtures.Word(outer, 0x25, 2);
        Span<byte> innerEntry = outer.Slice(4 + (2 * 0x27), 0x27);
        MediaExplorerFixtures.Entry(innerEntry, "INNER", 13, 10, 1, 512, 15, 0, 0xE3);
        MediaExplorerFixtures.Word(innerEntry, 0x25, 7);
        Span<byte> inner = MediaExplorerFixtures.Block(image, 10);
        inner[4] = 0xE5;
        "INNER"u8.CopyTo(inner[5..]);
        inner[0x23] = 0x27;
        inner[0x24] = 0x0D;
        MediaExplorerFixtures.Word(inner, 0x25, 1);
        MediaExplorerFixtures.Word(inner, 0x27, 7);
        MediaExplorerFixtures.Word(inner, 0x29, 2);
        Span<byte> old = inner.Slice(4 + 0x27, 0x27);
        MediaExplorerFixtures.Entry(old, "OLD", 1, 11, 1, 3, 6, 0, 0xE3);
        MediaExplorerFixtures.Word(old, 0x25, 10);
        "OLD"u8.CopyTo(MediaExplorerFixtures.Block(image, 11));
        MediaExplorerFixtures.Mark(image, 10, free: false);
        MediaExplorerFixtures.Mark(image, 11, free: false);
        return image;
    }

    private static void FillRoot(byte[] image, int last, int count)
    {
        int index = 0;
        for (int block = 2; block <= last; block++)
        {
            Span<byte> directory = MediaExplorerFixtures.Block(image, block);
            for (int slot = block == 2 ? 1 : 0; slot < 13 && index < count; slot++, index++)
            {
                MediaExplorerFixtures.Entry(directory.Slice(4 + (slot * 0x27), 0x27),
                    $"F{index}", 1, 0, 0, 0, 6, 0, 0xE3);
            }
        }

        MediaExplorerFixtures.Word(MediaExplorerFixtures.Block(image, 2), 0x25, count);
    }
}
