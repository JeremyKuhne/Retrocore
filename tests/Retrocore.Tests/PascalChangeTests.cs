// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of changing the files on Apple Pascal disks. <see cref="Apple2PascalTests"/> has the Filer take one.
/// </summary>
[TestClass]
public sealed class PascalChangeTests
{
    /// <summary>
    ///  Each change reads back from an image in either sector order, and the original stays as it was.
    /// </summary>
    /// <param name="format">The image's format.</param>
    [TestMethod]
    [DataRow("DOS order")]
    [DataRow("ProDOS order")]
    [DataRow("WOZ")]
    public void ChangesReadBack(string format)
    {
        bool proDosOrder = format == "ProDOS order";
        byte[] image = PascalVolume.Format("WORK", proDosOrder);
        PascalVolume.WriteFile(image, proDosOrder, "HELLO.TEXT", PascalFileKind.Text, new byte[1024], new DateOnly(1984, 1, 24));
        if (format == "WOZ")
        {
            WozDisk disk = SectorDiskConverter.Convert(image, proDosOrder: false);
            disk.IsWriteProtected = false;
            image = disk.Export();
        }

        byte[] before = [.. image];
        IEditableVolume volume = Open(image, format);
        byte[] data = [.. Enumerable.Range(0, 1000).Select(index => (byte)(index * 7))];

        IEditableVolume changed = Open(volume.Write("maze.code", data), format);
        MediaFile maze = changed.List()[1];
        maze.Should().Be(new MediaFile("MAZE.CODE", "MAZE.CODE", "Code", 1000, Sectors: 2, TypeCode: 2, Modified: maze.Modified));
        maze.Modified.Should().BeWithin(TimeSpan.FromDays(1.1)).Before(DateTime.Now);
        changed.Read("MAZE.CODE").Should().Equal(data);

        // A replaced file keeps its kind, and so does a renamed one.
        changed = Open(changed.Write("MAZE.CODE", [1, 2, 3], overwrite: true), format);
        changed = Open(changed.Rename("MAZE.CODE", "PLAY.TEXT"), format);
        (changed.List()[1].Type, changed.List()[1].Length).Should().Be(("Code", 3));
        changed.Invoking(there => there.Write("PLAY.TEXT", [1])).Should().Throw<IOException>().WithMessage("*--overwrite*");
        changed = Open(changed.Delete("PLAY.TEXT"), format);
        changed.List().Should().Equal(volume.List());
        changed.Space.Should().Be(volume.Space);
        image.Should().Equal(before);
    }

    /// <summary>
    ///  A file takes the first run of blocks that holds it, as the Filer's does, and changes to one leave the others'
    ///  entries as they are.
    /// </summary>
    [TestMethod]
    public void FilesTakeTheFirstRunThatHoldsThem()
    {
        byte[] image = PascalVolume.Format("WORK", proDosOrder: false);
        foreach (string name in (string[])["A", "B", "C"]) { image = Open(image).Write(name, new byte[1024]); }

        // A bit of C's entry that Retrocore does not name.
        byte[] block = DiskBlocks.Read(image, proDosOrder: false, 2);
        block[(3 * 26) + 5] = 0x80;
        DiskBlocks.Write(image, proDosOrder: false, 2, block);
        image = Open(image).Delete("B");
        DiskBlocks.Read(image, proDosOrder: false, 2)[(2 * 26) + 5].Should().Be(0x80);
        image = Open(image).Write("LONG", new byte[1025]);
        image = Open(image).Write("SHORT", [1]);
        PascalVolume.Read(image, proDosOrder: false).Files.Select(file => (file.Name, file.FirstBlock, file.NextBlock)).Should().Equal(
            ("A", 6, 8),
            ("SHORT", 8, 9),
            ("C", 10, 12),
            ("LONG", 12, 15));

        Open(image).Invoking(volume => volume.Write("HUGE", new byte[266 * 512])).Should().Throw<IOException>().WithMessage("*in a row*");
        for (int file = 0; file < 73; file++) { image = Open(image).Write($"F{file}", [1]); }
        Open(image).Invoking(volume => volume.Write("MORE", [1])).Should().Throw<IOException>().WithMessage("*is full*");
    }

    /// <summary>
    ///  What the Filer would not take is refused, as is a disk whose files' blocks are not in order.
    /// </summary>
    [TestMethod]
    public void RefusesWhatPascalCannotHold()
    {
        byte[] image = PascalVolume.Format("WORK", proDosOrder: false);
        image = Open(Open(image).Write("A", new byte[1024])).Write("B", new byte[1024]);
        IEditableVolume volume = Open(image);
        foreach (string name in (string[])["", "A B", "WORK:A", "A=", "A?", "$", "A,B", "A[3]", "SIXTEENLETTERS.X", "\u00C9"])
        {
            volume.Invoking(there => there.Write(name, [1])).Should().Throw<ArgumentException>().WithMessage("*not a Pascal name*");
            volume.Invoking(there => there.Rename("A", name)).Should().Throw<ArgumentException>().WithMessage("*not a Pascal name*");
        }

        volume.Invoking(there => there.Rename("A", "b")).Should().Throw<IOException>().WithMessage("*already has 'B'*");
        volume.Invoking(there => there.Rename("C", "D")).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Delete("C")).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Write("C", [1], new("BIN"))).Should().Throw<ArgumentException>().WithMessage("*no file type 'BIN'*");
        volume.Invoking(there => there.SetLocked("A", locked: true)).Should().Throw<NotSupportedException>();

        // A's name is in a mix of cases, which a file that replaces it keeps, and then A has no blocks at all.
        byte[] mixed = [.. image];
        byte[] names = DiskBlocks.Read(mixed, proDosOrder: false, 2);
        names[26 + 7] = (byte)'a';
        DiskBlocks.Write(mixed, proDosOrder: false, 2, names);
        mixed = Open(mixed).Write("A", [1], overwrite: true);
        Open(mixed).List()[0].Name.Should().Be("a");
        names = DiskBlocks.Read(mixed, proDosOrder: false, 2);
        names[26 + 2] = 6;
        DiskBlocks.Write(mixed, proDosOrder: false, 2, names);
        Open(mixed).Problems.Should().BeEmpty();
        PascalVolume.Read(Open(mixed).Write("C", new byte[1024]), proDosOrder: false).Files[1].FirstBlock.Should().Be(6);

        // A's entry says that it ends inside B.
        byte[] block = DiskBlocks.Read(image, proDosOrder: false, 2);
        block[26 + 2] = 9;
        DiskBlocks.Write(image, proDosOrder: false, 2, block);
        volume = Open(image);
        volume.Problems.Should().ContainSingle().Which.Should().Contain("B has the blocks from 8 to before 10");
        volume.Invoking(there => there.Delete("A")).Should().Throw<InvalidDataException>().WithMessage("*damaged*");
    }

    private static IEditableVolume Open(byte[] image, string format = "DOS order")
    {
        MediaReading reading = MediaRecognizer.Read(image).First(reading => reading.Format == format);
        return reading.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<IEditableVolume>().Subject;
    }
}
