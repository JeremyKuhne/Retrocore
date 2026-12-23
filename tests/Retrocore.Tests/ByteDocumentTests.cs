// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Tests of the bytes that are edited in hex.
/// </summary>
[TestClass]
public sealed class ByteDocumentTests
{
    /// <summary>
    ///  Checks that marked places move with their bytes, and go with them.
    /// </summary>
    [TestMethod]
    public void MarksMoveWithTheBytes()
    {
        ByteDocument document = new([1, 2, 3, 4, 5, 6]);
        document.ToggleMark(1);
        document.ToggleMark(3);
        document.ToggleMark(5);
        document.ToggleMark(5);
        document.ToggleMark(4);
        document.Replace(3, 1, [9]);
        document.Marks.Should().BeEquivalentTo([1, 3, 4]);
        document.Replace(1, 0, [7, 7]);
        document.Marks.Should().BeEquivalentTo([3, 5, 6]);
        document.Undo();
        document.Marks.Should().BeEquivalentTo([1, 3, 4]);
        document.Replace(2, 2, []);
        document.Marks.Should().BeEquivalentTo([1, 2]);
        document.Replace(2, 2, [7, 7, 7]);
        document.Marks.Should().BeEquivalentTo([1, 2]);
        int version = document.Version;
        document.Stored([8, 8]);
        document.Marks.Should().BeEquivalentTo([1]);
        document.Version.Should().NotBe(version);
    }

    /// <summary>
    ///  Checks that bytes go over, between and out of others, and that random changes undone and made again leave the
    ///  bytes there were then.
    /// </summary>
    [TestMethod]
    public void ChangesAreUndoneAndMadeAgain()
    {
        ByteDocument document = new([1, 2, 3, 4]);
        document.Replace(1, 1, [9]).Should().BeTrue();
        document.Replace(4, 0, [5, 6]).Should().BeTrue();
        document.Replace(0, 2, []).Should().BeTrue();
        document.Bytes.ToArray().Should().Equal(3, 4, 5, 6);
        document.Replace(1, 0, []).Should().BeFalse();
        document.Undo().Should().Be((0, 2));
        document.Undo().Should().Be((4, 0));
        document.Undo().Should().Be((1, 1));
        document.Undo().Should().BeNull();
        document.IsChanged.Should().BeFalse();

        Random random = new(1);
        List<byte[]> all = [document.Bytes.ToArray()];
        for (int step = 0; step < 200; step++)
        {
            int offset = random.Next(document.Length + 1);
            byte[] with = new byte[random.Next(4)];
            random.NextBytes(with);
            int count = random.Next(Math.Min(4, document.Length - offset) + 1);
            if (document.Replace(offset, count, with)) { all.Add(document.Bytes.ToArray()); }
        }

        for (int step = all.Count - 2; step >= 0; step--)
        {
            document.Undo().Should().NotBeNull();
            document.Bytes.SequenceEqual(all[step]).Should().BeTrue();
        }

        for (int step = 1; step < all.Count; step++)
        {
            document.Redo().Should().NotBeNull();
            document.Bytes.SequenceEqual(all[step]).Should().BeTrue();
        }

        document.Redo().Should().BeNull();
    }

    /// <summary>
    ///  Checks that a byte's two digits are one change, but not when the first of them was stored.
    /// </summary>
    [TestMethod]
    public void AByteIsOneChange()
    {
        ByteDocument document = new([0x12]);
        document.Replace(0, 1, [0x42]);
        document.Replace(0, 1, [0x4C], joins: true);
        document.Undo();
        document.Bytes.ToArray().Should().Equal(0x12);

        document.Replace(0, 1, [0x42]);
        document.Stored([0x42]);
        document.IsChanged.Should().BeFalse();
        document.Replace(0, 1, [0x4C], joins: true);
        document.IsChanged.Should().BeTrue();
        document.Undo();
        document.IsChanged.Should().BeFalse();
        document.Undo();
        document.IsChanged.Should().BeTrue();
        document.Replace(0, 1, [0x42]);
        document.IsChanged.Should().BeTrue("another change with the same bytes is not the one stored");
    }

    /// <summary>
    ///  Checks that bytes stored are those that read back, and that a sector's stay as many.
    /// </summary>
    [TestMethod]
    public void WhatIsStoredIsShown()
    {
        ByteDocument document = new([1]);
        document.Replace(1, 0, [2]);
        document.Stored([1, 2, 0x1A, 0x1A]);
        document.Bytes.ToArray().Should().Equal(1, 2, 0x1A, 0x1A);
        (document.IsChanged, document.Undo()).Should().Be((false, null));

        ByteDocument sector = new([1, 2], isFixed: true);
        sector.Replace(0, 1, []).Should().BeFalse();
        sector.Replace(2, 0, [3]).Should().BeFalse();
        sector.Replace(0, 2, [3, 4]).Should().BeTrue();
        sector.Bytes.ToArray().Should().Equal(3, 4);
    }

    /// <summary>
    ///  Checks that bytes are found from a place on and then from the start, text with its top bits set or not.
    /// </summary>
    /// <param name="typed">What is looked for.</param>
    /// <param name="from">Where the search starts.</param>
    /// <param name="found">Where it is, or -1; -2 when it is not bytes.</param>
    [TestMethod]
    [DataRow("A9 00", 0, 1)]
    [DataRow("$a900", 2, 5)]
    [DataRow("A9,00", 6, 1)]
    [DataRow("\"Hi\"", 0, 3)]
    [DataRow("'~'", 0, -1)]
    [DataRow("8D", 7, 7)]
    [DataRow("8D", 8, 7)]
    [DataRow("A", 0, -2)]
    [DataRow("XY", 0, -2)]
    [DataRow("", 0, -2)]
    [DataRow("\"£\"", 0, -2)]
    public void BytesAreFound(string typed, int from, int found)
    {
        ByteDocument document = new([0, 0xA9, 0x00, 0xC8, 0xE9, 0xA9, 0x00, 0x8D]);
        int at = ByteDocument.Parse(typed) is { } wanted ? document.Find(wanted.Bytes, wanted.Mask, from) : -2;
        at.Should().Be(found);
    }

    /// <summary>
    ///  Checks what is said of a byte and its word, in either order.
    /// </summary>
    [TestMethod]
    public void AByteIsDescribed()
    {
        ByteDocument document = new([0x4C, 0xC1]);
        document.Describe(0, bigEndian: false).Should().Be("Offset 0 ($0) of 2  ·  $4C  76  %01001100  'L'  ·  Word $C14C  49484");
        document.Describe(0, bigEndian: true).Should().EndWith("Word $4CC1  19649");
        document.Describe(1, bigEndian: false).Should().Be("Offset 1 ($1) of 2  ·  $C1  193 or -63  %11000001  'A'");
        document.Describe(2, bigEndian: false).Should().Be("Offset 2 ($2) of 2");
    }

    /// <summary>
    ///  Checks that a store tried first says which sectors a change adds, in a file of records with a gap, or leaves out,
    ///  past a program's length; and changes nothing.
    /// </summary>
    [TestMethod]
    public void AStoreIsTriedFirst()
    {
        const int Sector = DosDisk.SectorSize;
        byte[] records = new byte[Sector * 3];
        records[0] = records[^1] = (byte)'A' | 0x80;
        byte[] image = DosDisk.Create(
            new byte[3 * 16 * Sector],
            [
                DosFile.Binary("PLAIN", 0x2000, [1, 2, 3]),
                new("LONG", DosFileType.Binary, new byte[] { 0, 0x20, 4, 0 }.Concat(new byte[Sector * 5]).ToArray()),
                new("RECORDS", DosFileType.Text, records)
            ],
            16);

        // The second of the records' sectors is left out of their list, the third file's of the catalog.
        int entry = (17 * 16 + 15) * Sector + 11 + 2 * 35;
        int list = (image[entry] * 16 + image[entry + 1]) * Sector;
        image[list + 14] = image[list + 15] = 0;

        ImageEdit edit = new(Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.dsk"), image);
        Tried("PLAIN").Should().BeNull();
        Tried("LONG").Should().StartWith("The file has more on the disk").And.EndWith("(sectors: 5).");
        Tried("RECORDS").Should().StartWith("The file has parts that were never written").And.EndWith("(sectors: 1).");
        edit.Bytes.SequenceEqual(image).Should().BeTrue();

        string? Tried(string name)
        {
            VolumeEditor editor = new(edit, 1);
            MediaFile file = editor.Volume.List("").Single(each => each.Name == name);
            return editor.TryStore(file, editor.Volume.Read(file.Path));
        }
    }
}
