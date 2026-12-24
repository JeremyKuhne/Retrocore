// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Macintosh;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Files and directories change on the Macintosh's volumes, and leave a volume whose every table is right.
/// </summary>
[TestClass]
public partial class MacVolumeChangeTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    private const int BlockSize = 512;
    private const int AllocationSize = 1024;

    // What Apple's tools call an HFS volume's leaf, header and map nodes.
    private const byte Leaf = 0xFF;
    private const byte Header = 1;
    private const byte Map = 2;

    /// <summary>
    ///  A file written to either kind of volume reads back, with its type, its lock and its dates, and can be renamed,
    ///  replaced and deleted.
    /// </summary>
    /// <param name="fileSystem">The kind of volume.</param>
    [TestMethod]
    [DataRow("MFS")]
    [DataRow("HFS")]
    public void FilesChange(string fileSystem)
    {
        byte[] image = Blank(fileSystem, 400);
        int free = Free(image);
        byte[] contents = Bytes(2500, 1);
        image = Changed(image, volume => volume.Write("Read Me", contents, new("TEXT ttxt", Locked: true)));
        MediaFile file = Open(image).List().Should().ContainSingle().Which;
        file.Path.Should().Be("Read Me");
        file.Type.Should().Be("TEXT ttxt");
        file.Locked.Should().BeTrue();
        file.Length.Should().Be(2500);
        file.Modified.Should().BeCloseTo(DateTime.Now, TimeSpan.FromMinutes(1));
        Open(image).Read("read me").Should().Equal(contents);
        Free(image).Should().Be(free - 3);

        // A lock keeps the file.
        Refused<IOException>(image, volume => volume.Delete("Read Me"));
        Refused<IOException>(image, volume => volume.Rename("Read Me", "Other"));
        Refused<IOException>(image, volume => volume.Write("Read Me", contents, options: null, overwrite: true));
        image = Changed(image, volume => volume.SetLocked("Read Me", locked: false));

        // A name in another case is the same file, and can become its name.
        Refused<IOException>(image, volume => volume.Write("READ ME", contents));
        image = Changed(image, volume => volume.Rename("read me", "READ ME"));
        Open(image).List().Should().ContainSingle().Which.Path.Should().Be("READ ME");
        image = Changed(image, volume => volume.Write("Café:2", []));
        Open(image).List().Select(each => (each.Path, each.Name, each.Type)).Should().BeEquivalentTo(
            [("READ ME", "READ ME", "TEXT ttxt"), ("Café:2", "Café/2", "???? ????")]);

        Refused<IOException>(image, volume => volume.Rename("Café:2", "read me"));

        // A file that is replaced keeps its type, the date it was made and its resource fork.
        MacFileAttributes attributes = new(Encoding.ASCII.GetBytes("APPLTEST\x20\0\0\0\0\0\0\0"), Bytes(700, 2), 1000, 2000);
        image = Changed(image, volume => volume.Write("Program", [], new(Macintosh: attributes)));
        image = Changed(image, volume => volume.Write("program", contents, options: null, overwrite: true));
        file = Open(image).List().Single(each => each.Name == "Program");
        file.Type.Should().Be("APPL TEST");
        file.ResourceLength.Should().Be(700);
        byte[] copy = Open(image).Export("Program").Contents;
        MacBinaryFile? kept = MacBinaryFile.Read(copy);
        Assert.IsNotNull(kept?.Attributes);
        kept.Name.Should().Be("Program");
        kept.Contents.Should().Equal(contents);
        kept.Attributes.Resources.ToArray().Should().Equal(Bytes(700, 2));
        kept.Attributes.FinderInfo.ToArray().Should().Equal(attributes.FinderInfo.ToArray());
        kept.Attributes.Created.Should().Be(1000);
        kept.Attributes.Modified.Should().BeGreaterThan(2000);

        foreach (string path in (ReadOnlySpan<string>)["Program", "Café:2", "READ ME"])
        {
            image = Changed(image, volume => volume.Delete(path));
        }

        Open(image).List().Should().BeEmpty();
        Free(image).Should().Be(free);
    }

    /// <summary>
    ///  Names that the Macintosh lacks are refused, or fitted, and a volume with no room, a lock or damage is left.
    /// </summary>
    /// <param name="fileSystem">The kind of volume.</param>
    [TestMethod]
    [DataRow("MFS")]
    [DataRow("HFS")]
    public void WhatCannotBeIsRefused(string fileSystem)
    {
        byte[] image = Blank(fileSystem, 400);
        foreach (string name in (ReadOnlySpan<string>)[".Sony", "日本", "a\tb", new string('n', 32)])
        {
            Refused<ArgumentException>(image, volume => volume.Write(name, []));
            string fitted = Open(image).FitName(name);
            Open(Changed(image, volume => volume.Write(fitted, []))).List().Should().ContainSingle().Which.Name.Should().Be(fitted);
        }

        Open(image).FitName("Read Me").Should().Be("Read Me");
        Open(image).FitName(" .Me", 2).Should().Be("Me2");
        Refused<ArgumentException>(image, volume => volume.Write("A", [], new(Address: 1)));
        Refused<ArgumentException>(image, volume => volume.Write("A", [], new("TOOLONG")));
        Refused<FileNotFoundException>(image, volume => volume.Write("None/A", []));
        Refused<FileNotFoundException>(image, volume => volume.Delete("A"));
        Refused<FileNotFoundException>(image, volume => volume.SetLocked("A", locked: true));
        Refused<IOException>(image, volume => volume.Write("Big", new byte[image.Length]));
        int free = Free(image);
        byte[] full = Changed(image, volume => volume.Write("Full", Bytes(free * AllocationSize, 3)));
        Free(full).Should().Be(0);
        Refused<IOException>(full, volume => volume.Write("One", [1]));

        // The software lock is a bit of the volume's information.
        byte[] locked = [.. image];
        locked[(2 * BlockSize) + 10] |= 0x80;
        Refused<IOException>(locked, volume => volume.Write("A", []));

        // Two files with one block, and a file with a block that is free.
        image = Changed(image, volume => volume.Write("One", Bytes(AllocationSize, 1)));
        image = Changed(image, volume => volume.Write("Two", Bytes(AllocationSize, 2)));
        byte[] shared = [.. image];
        byte[] freed = [.. image];
        if (fileSystem == "MFS")
        {
            // The entries are 54 bytes long, with the data fork's first block at 22.
            shared[(4 * BlockSize) + 54 + 23] = 2;
            freed[(2 * BlockSize) + 64] = 0;
            freed[(2 * BlockSize) + 65] &= 0x0F;
        }
        else
        {
            int first = Runs(image, "One")[0].First;
            int second = Runs(image, "Two")[0].First;
            Record(shared, "Two")[75] = (byte)first;
            shared.AsSpan(3 * BlockSize)[second / 8] |= (byte)(0x80 >> (second % 8));
            freed.AsSpan(3 * BlockSize)[first / 8] &= (byte)~(0x80 >> (first % 8));
        }

        if (fileSystem == "HFS")
        {
            // A map of blocks that is outside the image.
            byte[] outside = [.. image];
            outside.AsSpan((2 * BlockSize) + 14, 2).Fill(0xFF);
            Refused<InvalidDataException>(outside, volume => volume.Delete("Two"));

            // A record of the catalog that is only a key: the first leaf's second one, the root's thread.
            byte[] empty = Blank("HFS", 400);
            int leaf = ((4 * 2) + 4 + 1) * BlockSize;
            BinaryPrimitives.WriteUInt16BigEndian(empty.AsSpan(leaf + 506), 104);
            Open(empty).List().Should().BeEmpty();
            Refused<InvalidDataException>(empty, volume => volume.Write("A", []));

            // One that goes on into the places of the leaf's records, which doesn't read.
            BinaryPrimitives.WriteUInt16BigEndian(empty.AsSpan(leaf + 506), 508);
            MediaRecognizer.Read(empty, "img").Should().OnlyContain(reading => reading.Volumes.Count == 0);

            // Two files with one number, and a file with the root's.
            byte[] twice = [.. image];
            Record(image, "One").Slice(20, 4).CopyTo(Record(twice, "Two")[20..]);
            Refused<InvalidDataException>(twice, volume => volume.Delete("Two"));
            BinaryPrimitives.WriteInt32BigEndian(Record(twice, "Two")[20..], 2);
            Refused<InvalidDataException>(twice, volume => volume.Delete("Two"));

            // A record of no known kind, whose name a new file can't have.
            byte[] unknown = [.. image];
            Record(unknown, "One")[0] = 9;
            Refused<InvalidDataException>(unknown, volume => volume.Write("One", []));

            // A thread of no directory, whose number the volume says is next.
            byte[] orphan = Changed(image, volume => Directories(volume).MakeDirectory("Gone"));
            Span<byte> gone = Record(orphan, "Gone");
            gone[0] = 9;
            gone.Slice(6, 4).CopyTo(orphan.AsSpan((2 * BlockSize) + 30));
            Open(Directories(Open(orphan)).MakeDirectory("New")).List().Should().Contain(each => each.Name == "New");
        }
        else
        {
            // Blocks that start with the volume's, and a free one that the directory is in.
            byte[] low = Blank("MFS", 400);
            low[(2 * BlockSize) + 29] = 0;
            Refused<InvalidDataException>(low, volume => volume.Write("A", []));
            low[(2 * BlockSize) + 29] = 14;
            Refused<InvalidDataException>(low, volume => volume.Write("A", []));

            // It is right when the map says that the first block is used.
            low[(2 * BlockSize) + 65] = 0xF0;
            low[(2 * BlockSize) + 64] = 0xFF;
            Open(Open(low).Write("A", [1])).Read("A").Should().Equal(1);
        }

        Refused<InvalidDataException>(shared, volume => volume.Delete("Two"));
        Refused<InvalidDataException>(freed, volume => volume.Write("Three", [1]));
    }

    /// <summary>
    ///  An MFS directory has room for as many entries as its blocks do, each whole in one, and reads after those of
    ///  the first blocks are gone.
    /// </summary>
    [TestMethod]
    public void MfsDirectoryFills()
    {
        byte[] image = Blank("MFS", 400);
        int count = 0;
        string Name(int number) => $"File {number:D3} {new string('x', number % 20)}";
        while (true)
        {
            try
            {
                image = Open(image).Write(Name(count), [(byte)count]);
                count++;
            }
            catch (IOException exception)
            {
                exception.Message.Should().Contain("directory");
                break;
            }
        }

        CheckMfs(image);
        count.Should().BeGreaterThan(80);
        for (int number = 0; number < count; number += 2)
        {
            image = Changed(image, volume => volume.Delete(Name(number)));
        }

        image = Changed(image, volume => volume.Rename(Name(1), "Z"));
        Open(image).List().Should().HaveCount(count / 2);
        for (int number = 3; number < count; number += 2)
        {
            Open(image).Read(Name(number)).Should().Equal((byte)number);
        }
    }

    /// <summary>
    ///  Directories are made, renamed with what is in them, and deleted only when they are empty.
    /// </summary>
    [TestMethod]
    public void HfsDirectoriesChange()
    {
        byte[] image = Blank("HFS", 800);
        image = Changed(image, volume => Directories(volume).MakeDirectory("System Folder"));
        image = Changed(image, volume => Directories(volume).MakeDirectory("system folder/Fonts"));
        image = Changed(image, volume => volume.Write("System Folder/Fonts/Geneva", Bytes(3000, 4)));
        Refused<IOException>(image, volume => Directories(volume).MakeDirectory("SYSTEM FOLDER"));
        Refused<IOException>(image, volume => volume.Write("System Folder", [], options: null, overwrite: true));
        Refused<IOException>(image, volume => volume.Delete("System Folder"));
        Refused<IOException>(image, volume => volume.SetLocked("System Folder", locked: true));
        Refused<FileNotFoundException>(image, volume => volume.Delete(""));

        image = Changed(image, volume => volume.Rename("System Folder", "Zed"));
        Open(image).Read("Zed/Fonts/Geneva").Should().Equal(Bytes(3000, 4));
        Open(image).List().Should().ContainSingle().Which.IsDirectory.Should().BeTrue();
        image = Changed(image, volume => volume.Delete("Zed/Fonts/Geneva"));
        image = Changed(image, volume => volume.Delete("Zed/Fonts"));
        image = Changed(image, volume => volume.Delete("Zed"));
        Open(image).List().Should().BeEmpty();
    }

    /// <summary>
    ///  A file in more pieces than its record has places for goes on in the extents tree, and so does the catalog when
    ///  it grows among them.
    /// </summary>
    [TestMethod]
    public void HfsPiecesGoToTheExtentsTree()
    {
        byte[] image = Blank("HFS", 400);
        byte[] piece = Bytes(AllocationSize, 5);
        int files = Free(image);
        for (int number = 0; ; number++)
        {
            try
            {
                image = Open(image).Write($"Piece {number:D3}", piece);
            }
            catch (IOException)
            {
                files = number;
                break;
            }
        }

        CheckHfs(image);
        for (int number = 0; number < files; number += 2)
        {
            image = Open(image).Delete($"Piece {number:D3}");
        }

        CheckHfs(image);

        // In single blocks, 3 in the file's record and each 3 after it in one of the tree's.
        byte[] contents = Bytes(100 * AllocationSize, 6);
        image = Changed(image, volume => volume.Write("In Pieces", contents));
        Open(image).Read("In Pieces").Should().Equal(contents);
        int catalog = CatalogBlocks(image);
        for (int number = 0; CatalogBlocks(image) < catalog + 8; number++)
        {
            image = Open(image).Write($"A name that takes some room {number:D3}", []);
        }

        CheckHfs(image);
        Open(image).Read("In Pieces").Should().Equal(contents);
        image = Changed(image, volume => volume.Write("In Pieces", [1, 2, 3], options: null, overwrite: true));
        image = Changed(image, volume => volume.Delete("In Pieces"));
        Open(image).Read("Piece 001").Should().Equal(piece);
    }

    /// <summary>
    ///  Any order of changes leaves what the same ones leave in a table of files.
    /// </summary>
    /// <param name="disk">One of Apple's disks, or the file system of a blank volume.</param>
    [TestMethod]
    [DataRow("MFS")]
    [DataRow("HFS")]
    [DataRow("system-1.1.img")]
    [DataRow("system-tools-2.0.img")]
    [DataRow("system-6.0.8-utilities-2.img")]
    public void ManyChangesAgree(string disk)
    {
        byte[] image = disk.EndsWith(".img", StringComparison.Ordinal) ? MacRoms.LoadDiskOrSkip(disk).Data.ToArray() : Blank(disk, 400);
        Random random = new(1984);
        SortedDictionary<string, byte[]?> files = [with(StringComparer.Ordinal)];
        foreach (MediaFile file in Files(Open(image), ""))
        {
            files[file.Path] = file.IsDirectory ? null : Open(image).Read(file.Path);
        }

        for (int change = 0; change < 400; change++)
        {
            IEditableVolume volume = Open(image);
            string[] directories = ["", .. files.Where(file => file.Value is null).Select(file => file.Key)];
            string directory = directories[random.Next(directories.Length)];
            string name = $"{(char)('A' + random.Next(26))}{new string((char)('a' + random.Next(26)), random.Next(20))} {change}";
            string path = directory.Length == 0 ? name : $"{directory}/{name}";
            string? old = files.Count == 0 ? null : files.Keys.ElementAt(random.Next(files.Count));
            try
            {
                switch (random.Next(10))
                {
                    case < 4:
                        byte[] contents = Bytes(random.Next(random.Next(40_000)), change);
                        image = volume.Write(path, contents);
                        files[path] = contents;
                        break;
                    case < 6 when old is not null && files[old] is not null:
                        contents = Bytes(random.Next(20_000), change);
                        image = volume.Write(old, contents, options: null, overwrite: true);
                        files[old] = contents;
                        break;
                    case < 8 when old is not null:
                        image = volume.Delete(old);
                        files.Remove(old);
                        break;
                    case 8 when old is not null:
                        image = volume.Rename(old, name);
                        string changed = old.Contains('/') ? $"{old[..old.LastIndexOf('/')]}/{name}" : name;
                        foreach (string within in files.Keys.Where(file => file == old || file.StartsWith($"{old}/", StringComparison.Ordinal)).ToArray())
                        {
                            files.Remove(within, out byte[]? moved);
                            files[changed + within[old.Length..]] = moved;
                        }

                        break;
                    case 9 when volume is IDirectoryVolume parent && directories.Length < 12:
                        image = parent.MakeDirectory(path);
                        files[path] = null;
                        break;
                }
            }
            catch (IOException)
            {
                // The disk is full, a directory isn't empty, or a file is locked: the image is as it was.
            }

            if (change % 20 == 0) { Check(image); }
        }

        Check(image);
        IEditableVolume last = Open(image);
        Files(last, "").Select(file => file.Path).Should().BeEquivalentTo(files.Keys);
        foreach ((string path, byte[]? contents) in files)
        {
            if (contents is not null) { last.Read(path).Should().Equal(contents, path); }
        }
    }

    /// <summary>
    ///  A tree with more nodes than its header's map has bits for gets nodes with more of the map.
    /// </summary>
    [TestMethod]
    public void TreesMapsGrow()
    {
        byte[] file = new byte[8 * BlockSize];
        EmptyTree(file, 37);
        HfsTree tree = HfsTree.Read(file, 4, 37, (first, second) => first.AsSpan().SequenceCompareTo(second));
        const int Records = 30_000;
        for (int number = 0; number < Records; number++)
        {
            byte[] key = new byte[4 + (number % 30)];
            BinaryPrimitives.WriteInt32BigEndian(key, number);
            tree.Add(key, Bytes(100, number));
        }

        tree.Write(bytes => (int)((bytes + 4095) / 4096 * 4096));
        CheckTree(tree.File).Should().HaveCount(Records);
        int nodes = tree.File.Length / BlockSize;
        nodes.Should().BeGreaterThan(2048 + 3936);

        // One with fewer records is as long.
        for (int number = 1; number < Records; number++)
        {
            byte[] key = new byte[4 + (number % 30)];
            BinaryPrimitives.WriteInt32BigEndian(key, number);
            tree.Remove(key).Should().BeTrue();
            if (number % 100 == 0) { number += 100; }
        }

        tree.Write(_ => throw new InvalidOperationException());
        tree.File.Should().HaveCount(nodes * BlockSize);
        CheckTree(tree.File).Should().HaveCount(tree.Records.Count);
    }

    /// <summary>
    ///  A change goes back into the image that holds the volume.
    /// </summary>
    [TestMethod]
    public void EveryContainerChanges()
    {
        byte[] volume = Blank("HFS", 800);
        byte[] tags = Bytes(1600 * 12, 9);
        byte[] copy = DiskCopyImage.Create("Disk", volume, tags, 0x02).ToImage();
        copy = Open(copy, "dc42").Write("New", [1, 2, 3]);
        DiskCopyImage changed = DiskCopyImage.Load(copy);
        changed.Tags[..24].SequenceEqual(tags.AsSpan(0, 24)).Should().BeTrue("nothing has the two blocks that a disk starts from");
        changed.Tags.SequenceEqual(tags).Should().BeFalse();
        CheckHfs(changed.Data.ToArray());
        Open(copy, "dc42").Read("New").Should().Equal(1, 2, 3);

        TwoImgContainer container = TwoImgContainer.Create(1600);
        byte[] contained = Open(container.Wrap(volume, locked: false), "2mg").Write("New", [1, 2, 3]);
        Open(contained, "2mg").Read("New").Should().Equal(1, 2, 3);
        Action locked = () => Open(container.Wrap(volume, locked: true), "2mg").Write("New", []);
        locked.Should().Throw<IOException>();

        // A hard disk with one partition, from block 8, and a block after it.
        const int Start = 8;
        byte[] disk = new byte[(Start * BlockSize) + volume.Length + BlockSize];
        "ER"u8.CopyTo(disk);
        disk[^1] = 0x55;
        "TS"u8.CopyTo(disk.AsSpan(BlockSize));
        BinaryPrimitives.WriteInt32BigEndian(disk.AsSpan(BlockSize + 2), Start);
        BinaryPrimitives.WriteInt32BigEndian(disk.AsSpan(BlockSize + 6), volume.Length / BlockSize);
        volume.CopyTo(disk, Start * BlockSize);
        byte[] after = Open(disk, "hda").Write("New", [1, 2, 3]);
        after[..(Start * BlockSize)].Should().Equal(disk[..(Start * BlockSize)]);
        after[^BlockSize..].Should().Equal(disk[^BlockSize..]);
        CheckHfs(after[(Start * BlockSize)..^BlockSize]);
        Open(after, "hda").Read("New").Should().Equal(1, 2, 3);
    }

    /// <summary>
    ///  A file copied between Macintosh volumes, or out and in again, has both its forks, its type, its lock and its
    ///  dates, and its name.
    /// </summary>
    [TestMethod]
    public void CopiesAreWhole()
    {
        byte[] image = Blank("HFS", 400);
        image = Changed(image, volume => Directories(volume).MakeDirectory("In:Out"));
        MacFileAttributes attributes = new(Encoding.ASCII.GetBytes("APPLTEST\x20\0\0\0\0\0\0\0"), Bytes(700, 2), 1000, 2000);
        image = Changed(image, volume => volume.Write("In:Out/One:Two", Bytes(300, 1), new(Locked: true, Macintosh: attributes)));
        image = Changed(image, volume => volume.Write("Text", [.. "caf"u8, 0x8E, 13], new("TEXT EDIT")));
        IEditableVolume from = Open(image);

        ImageEdit into = Edit("into.img", Blank("HFS", 400));
        Import(into, import => import.Files(from, from.List(), ""));
        Open(into.Bytes).List("In:Out").Should().Equal(from.List("In:Out"));
        Open(into.Bytes).Export("In:Out/One:Two").Contents.Should().Equal(from.Export("In:Out/One:Two").Contents);
        Open(into.Bytes).List().Single(file => file.Name == "Text").Type.Should().Be("TEXT EDIT");

        // Text that replaces a file leaves its type.
        string note = Write("Text", "New"u8.ToArray());
        VolumeEditor editor = new(into, 1);
        new VolumeImport(editor, _ => NameTaken.Replace).Files([note], "");
        editor.Volume.List().Single(file => file.Name == "Text").Type.Should().Be("TEXT EDIT");
        editor.Volume.Read("Text").Should().Equal("New"u8.ToArray());

        // A folder and a text file that were copied out have their own names back.
        string folder = Path.Join(_folder, "In%2FOut");
        Directory.CreateDirectory(folder);
        File.WriteAllText(Path.Join(folder, "A%2FB.txt"), "Text");
        ImageEdit back = Edit("back.img", Blank("HFS", 400));
        Import(back, import => import.Files([folder], ""));
        Open(back.Bytes).List("In:Out").Should().ContainSingle().Which.Path.Should().Be("In:Out/A:B");
        TextConversion.FromLocal("HFS", "C%2FD.applesoft.bas", "10 END"u8.ToArray())?.Name.Should().Be("C:D.bas");
        Open(Changed(image, each => each.Write("Typed", "Hi"u8, new("TEXT")))).List().Should().Contain(each => each.Type == "TEXT ????");

        // Zeros after a name are no MacBinary file, but one of the first version can be of a file with nothing in it.
        MacBinaryFile.Read([0, 1, 65, .. new byte[125]]).Should().BeNull();
        MacBinaryFile.Read([0, 1, 65, .. new byte[62], .. "TEXTttxt"u8, .. new byte[55]])?.Name.Should().Be("A");

        // Out in a local file, whose name doesn't matter, and into the other file system.
        string copy = Write("copy.bin", from.Export("In:Out/One:Two").Contents);
        into = Edit("flat.img", Blank("MFS", 400));
        Import(into, import => import.Files([copy], ""));
        MediaFile file = Open(into.Bytes).List().Should().ContainSingle().Which;
        file.Should().BeEquivalentTo(from.List("In:Out")[0], options => options.Including(each => each.Type).Including(each => each.Locked)
            .Including(each => each.Length).Including(each => each.ResourceLength).Including(each => each.Modified).Including(each => each.Name));

        Open(into.Bytes).Export("One:Two").Contents.Should().Equal(from.Export("In:Out/One:Two").Contents);

        // The command line does the same, under a name that is given.
        string disk = Write("disk.img", Blank("HFS", 400));
        using StringWriter output = new();
        MediaCommand.Run(["put", disk, copy], output, output).Should().Be(0, output.ToString());
        MediaCommand.Run(["put", disk, copy, "Other"], output, output).Should().Be(0, output.ToString());
        IMediaVolume volume = Open(File.ReadAllBytes(disk));
        volume.List().Select(each => (each.Path, each.Type, each.ResourceLength)).Should().Equal(
            ("One:Two", "APPL TEST", 700),
            ("Other", "APPL TEST", 700));
    }

    /// <summary>
    ///  Text has the Macintosh's characters and line ends, and TeachText's type, and comes out as it went in.
    /// </summary>
    [TestMethod]
    public void TextConverts()
    {
        const string Text = "One “café”\nTwo\n";
        ImageEdit edit = Edit("text.img", Blank("HFS", 400));
        string[] files = [Write("Notes.txt", Encoding.UTF8.GetBytes(Text)), Write("Plain", "As it is\n"u8.ToArray()), Write("Bytes", [1, 0, 2])];
        Import(edit, import => import.Files(files, "")).Problems.Should().BeEmpty();
        IEditableVolume volume = Open(edit.Bytes);
        volume.List().Select(file => (file.Path, file.Type)).Should().Equal(("Bytes", "???? ????"), ("Notes", "TEXT ttxt"), ("Plain", "TEXT ttxt"));
        byte[] contents = volume.Read("Notes");
        contents.Should().Equal([.. "One "u8, 0xD2, .. "caf"u8, 0x8E, 0xD3, 13, .. "Two"u8, 13]);
        volume.Read("Plain").Should().Equal("As it is\n"u8.ToArray());

        MediaFile notes = volume.List().Single(file => file.Path == "Notes");
        FilePreview.Of("HFS", notes, contents).Text.Should().Be(Text);
        HostFile readable = TextConversion.Readable(volume, notes);
        readable.Name.Should().Be("Notes.txt");
        Encoding.UTF8.GetString(readable.Contents).Should().Be(Text);
        FileText open = FileText.Open("HFS", notes, contents);
        open.Text.Should().Be(Text);
        open.ToContents(Text + "Ünder", out _).Should().Equal([.. contents, 0x86, .. "nder"u8]);
        open.ToContents("日", out IReadOnlyList<Retrocore.Basic.BasicDiagnostic> problems).Should().BeNull();
        problems.Should().ContainSingle();

        // A resource fork, such as one with styles, is left out of text, which is said.
        MacFileAttributes styled = new(Encoding.ASCII.GetBytes("TEXTttxt\0\0\0\0\0\0\0\0"), Bytes(10, 1), 0, 0);
        volume = Open(Changed(edit.Bytes, each => each.Write("Styled", "Hi\r"u8, new(Macintosh: styled))));
        readable = TextConversion.Readable(volume, volume.List().Single(file => file.Path == "Styled"));
        readable.Contents.Should().Equal("Hi\n"u8.ToArray());
        readable.Problem.Should().Contain("resource fork");
        ConvertedFile? converted = TextConversion.FromLocal("HFS", "a.txt", "日"u8.ToArray());
        converted.Should().NotBeNull();
        converted?.Contents.Should().Equal((byte)'?');
        converted?.Problem.Should().NotBeNull();
    }

    private string Write(string name, byte[] contents)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, contents);
        return path;
    }

    private ImageEdit Edit(string name, byte[] image) => new(Write(name, image), image);

    private static VolumeImport Import(ImageEdit edit, Action<VolumeImport> copy)
    {
        VolumeEditor editor = new(edit, 1);
        VolumeImport import = new(editor, _ => NameTaken.Refuse);
        copy(import);
        import.Problems.Should().BeEmpty();
        editor.Commit("Copy").Should().BeTrue();
        Check(edit.Bytes);
        return import;
    }

    /// <summary>
    ///  Apple's ROM and System start from a disk that was changed here, and its File Manager reads the new files, and
    ///  deletes and writes others. What it leaves is right too.
    /// </summary>
    /// <param name="model">The Macintosh.</param>
    /// <param name="disk">The disk.</param>
    /// <param name="spare">A file on it that makes room.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow("mac512k", "system-1.1.img", "MacWrite")]
    [DataRow("macplus", "system-1.1.img", "MacWrite")]
    [DataRow("macplus", "system-tools-2.0.img", "TeachText")]
    [DataRow("macse", "system-6.0.8-system-tools.img", "Installer")]
    public void ApplesSystemTakesTheChanges(string model, string disk, string spare)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(model));
        DiskCopyImage original = MacRoms.LoadDiskOrSkip(disk);
        byte[] image = original.Data.ToArray();
        if (Open(image).List().Any(file => file.Path == spare))
        {
            image = Changed(image, volume => volume.Delete(spare));
        }

        bool isFlat = Open(image).FileSystem == "MFS";
        string folder = isFlat ? "" : "Our Folder/";
        if (!isFlat)
        {
            image = Changed(image, volume => Directories(volume).MakeDirectory("Our Folder"));
        }

        // Files enough for new nodes of the catalog, some of them apart, so that the last is in pieces.
        const int Count = 40;
        string Name(int number) => $"{folder}Our own file {number:D2}";
        for (int number = 0; number < Count; number++)
        {
            image = Open(image).Write(Name(number), Bytes(number * 25, number));
        }

        for (int number = 0; number < Count; number += 2) { image = Open(image).Delete(Name(number)); }
        int free = Free(image) * (Open(image).Space?.UnitBytes ?? 0);
        byte[] large = Bytes(Math.Min(free - 12 * 1024, 30_000), 99);
        image = Changed(image, volume => volume.Write($"{folder}Large", large, new("TEXT ttxt")));

        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image, [], original.FormatByte));
        machine.Run(45 * MacintoshMachine.ClocksPerSecond);
        MacRomContractChecker checker = new(machine, MacRomSources.Assembled(model), []);
        checker.RunTo("GetOSEvent::Done");
        MacFileCalls calls = new(machine, checker);
        string prefix = $"{Open(image).Name}:";
        const uint Buffer = 0x6_1000;
        Read($"{folder}Large").Should().Equal(large);
        for (int number = 1; number < Count; number += 2)
        {
            Read(Name(number)).Should().Equal(Bytes(number * 25, number));
        }

        // Its own changes, among those files.
        Set(Name(1));
        calls.Call(0xA009).Should().Be(0);
        Set($"{folder}Theirs");
        calls.Call(0xA008).Should().Be(0);
        ushort made = OpenFile($"{folder}Theirs");
        Bytes(5000, 7).CopyTo(machine.Bus.Ram[(int)Buffer..]);
        Transfer(0xA003, made, 5000).Should().Be(0);
        CloseFile(made);

        // Out of the drive, which writes what is only in memory.
        calls.SetName(prefix);
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.Call(0xA013).Should().Be(0);
        calls.Call(0xA017).Should().Be(0);
        byte[] after = ((DiskCopyImage)machine.Bus.Drives.Internal.TakeEjected().Single().Medium).Data.ToArray();
        Check(after);
        IEditableVolume volume = Open(after);
        volume.Read($"{folder}Theirs").Should().Equal(Bytes(5000, 7));
        volume.Read($"{folder}Large").Should().Equal(large);
        volume.List(folder).Select(file => file.Path).Should().NotContain(Name(1)).And.Contain(Name(3));

        void Set(string path)
        {
            calls.SetName(prefix + path.Replace('/', ':'));
            calls.Bytes(MacFileCalls.Block + 22, 0, 0, 0, 0, 0, 0);
        }

        ushort OpenFile(string path)
        {
            Set(path);
            calls.SetLong(MacFileCalls.Block + 28, 0);
            calls.Call(0xA000).Should().Be(0, path);
            return calls.Word(MacFileCalls.Block + 24);
        }

        void CloseFile(ushort file)
        {
            calls.SetWord(MacFileCalls.Block + 24, file);
            calls.Call(0xA001).Should().Be(0);
        }

        int Transfer(int trap, ushort file, int count)
        {
            calls.SetWord(MacFileCalls.Block + 24, file);
            calls.SetLong(MacFileCalls.Block + 32, Buffer);
            calls.SetLong(MacFileCalls.Block + 36, (uint)count);
            calls.SetWord(MacFileCalls.Block + 44, 1);
            calls.SetLong(MacFileCalls.Block + 46, 0);
            return calls.Call(trap);
        }

        // Asks for more than there is, which gives the end of the file.
        byte[] Read(string path)
        {
            ushort file = OpenFile(path);
            Transfer(0xA002, file, 32 * 1024).Should().Be(-39);
            byte[] contents = machine.Bus.Ram.Slice((int)Buffer, (int)calls.Long(MacFileCalls.Block + 40)).ToArray();
            CloseFile(file);
            return contents;
        }
    }

    /// <summary>
    ///  Makes an empty volume.
    /// </summary>
    /// <param name="fileSystem"><c>MFS</c> or <c>HFS</c>.</param>
    /// <param name="kilobytes">Its size.</param>
    /// <returns>Its blocks.</returns>
    internal static byte[] Blank(string fileSystem, int kilobytes)
    {
        byte[] image = new byte[kilobytes * 1024];
        Span<byte> information = image.AsSpan(2 * BlockSize, BlockSize);
        bool isMfs = fileSystem == "MFS";

        // The first allocation block is after the MFS directory, or the HFS map of blocks; the last two blocks are for
        // the copy of the information.
        int first = isMfs ? 16 : 4;
        int count = ((image.Length / BlockSize) - first - 2) * BlockSize / AllocationSize;
        BinaryPrimitives.WriteUInt16BigEndian(information, (ushort)(isMfs ? 0xD2D7 : 0x4244));
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], (ushort)(isMfs ? 4 : 3));
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], (ushort)count);
        BinaryPrimitives.WriteInt32BigEndian(information[20..], AllocationSize);
        BinaryPrimitives.WriteInt32BigEndian(information[24..], 4 * AllocationSize);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], (ushort)first);
        "\u0004Disk"u8.CopyTo(information[36..]);
        if (isMfs)
        {
            BinaryPrimitives.WriteUInt16BigEndian(information[16..], 12);
            BinaryPrimitives.WriteInt32BigEndian(information[30..], 1);
            BinaryPrimitives.WriteUInt16BigEndian(information[34..], (ushort)count);
            return image;
        }

        // Four blocks for each tree, and as many more whenever one grows.
        const int TreeBlocks = 4;
        const int TreeSize = TreeBlocks * AllocationSize;
        BinaryPrimitives.WriteInt32BigEndian(information[30..], 16);
        BinaryPrimitives.WriteUInt16BigEndian(information[34..], (ushort)(count - (2 * TreeBlocks)));
        image[3 * BlockSize] = 0xFF;
        BinaryPrimitives.WriteInt32BigEndian(information[74..], TreeSize);
        BinaryPrimitives.WriteInt32BigEndian(information[78..], TreeSize);
        BinaryPrimitives.WriteInt32BigEndian(information[130..], TreeSize);
        BinaryPrimitives.WriteInt32BigEndian(information[134..], TreeBlocks);
        BinaryPrimitives.WriteInt32BigEndian(information[146..], TreeSize);
        BinaryPrimitives.WriteInt32BigEndian(information[150..], (TreeBlocks << 16) | TreeBlocks);
        information.CopyTo(image.AsSpan(image.Length - (2 * BlockSize)));
        EmptyTree(image.AsSpan(first * BlockSize, TreeSize), 7);

        // The catalog has the root directory and its thread, in the leaf that is its root.
        Span<byte> catalog = image.AsSpan((first * BlockSize) + TreeSize, TreeSize);
        EmptyTree(catalog, 37);
        catalog[HeaderMap] = 0xC0;
        BinaryPrimitives.WriteUInt16BigEndian(catalog[14..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[16..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[20..], 2);
        BinaryPrimitives.WriteInt32BigEndian(catalog[24..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[28..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[40..], (TreeSize / BlockSize) - 2);
        Span<byte> leaf = catalog.Slice(BlockSize, BlockSize);
        leaf[8] = Leaf;
        leaf[9] = 1;
        leaf[11] = 2;
        ((ReadOnlySpan<byte>)[10, 0, 0, 0, 0, 1, 4, (byte)'D', (byte)'i', (byte)'s', (byte)'k', 0, 1]).CopyTo(leaf[14..]);
        BinaryPrimitives.WriteInt32BigEndian(leaf[(26 + 6)..], 2);
        ((ReadOnlySpan<byte>)[6, 0, 0, 0, 0, 2, 0, 0, 3]).CopyTo(leaf[96..]);
        BinaryPrimitives.WriteInt32BigEndian(leaf[(104 + 10)..], 1);
        "\u0004Disk"u8.CopyTo(leaf[(104 + 14)..]);
        BinaryPrimitives.WriteUInt16BigEndian(leaf[510..], 14);
        BinaryPrimitives.WriteUInt16BigEndian(leaf[508..], 96);
        BinaryPrimitives.WriteUInt16BigEndian(leaf[506..], 150);
        CheckHfs(image);
        return image;
    }

    private const int HeaderMap = 0xF8;

    // A tree's file with a header and no records.
    private static void EmptyTree(Span<byte> tree, int longestKey)
    {
        tree[8] = Header;
        tree[11] = 3;
        BinaryPrimitives.WriteUInt16BigEndian(tree[32..], BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(tree[34..], (ushort)longestKey);
        BinaryPrimitives.WriteInt32BigEndian(tree[36..], tree.Length / BlockSize);
        BinaryPrimitives.WriteInt32BigEndian(tree[40..], (tree.Length / BlockSize) - 1);
        tree[HeaderMap] = 0x80;
        ((ReadOnlySpan<byte>)[0x01, 0xF8, 0x00, 0xF8, 0x00, 0x78, 0x00, 0x0E]).CopyTo(tree[(BlockSize - 8)..]);
    }

    private static byte[] Changed(byte[] image, Func<IEditableVolume, byte[]> change)
    {
        byte[] before = [.. image];
        byte[] changed = change(Open(image));
        image.Should().Equal(before);
        Check(changed);
        return changed;
    }

    private static void Refused<T>(byte[] image, Func<IEditableVolume, byte[]> change) where T : Exception
    {
        Action act = () => change(Open(image));
        act.Should().Throw<T>();
    }

    private static IDirectoryVolume Directories(IEditableVolume volume) => volume.Should().BeAssignableTo<IDirectoryVolume>().Which;

    private static IEditableVolume Open(byte[] image, string extension = "img") => MediaRecognizer.Read(image, extension)
        .Should().ContainSingle().Which.Volumes
        .Should().ContainSingle().Which
        .Should().BeAssignableTo<IEditableVolume>().Which;

    private static int Free(byte[] image) => Open(image).Space?.Free ?? -1;

    private static IEnumerable<MediaFile> Files(IMediaVolume volume, string directory) => volume.List(directory)
        .SelectMany(file => file.IsDirectory ? Files(volume, file.Path).Prepend(file) : [file]);

    private static byte[] Bytes(int count, int seed)
    {
        byte[] bytes = new byte[count];
        for (int index = 0; index < count; index++)
        {
            bytes[index] = (byte)((index * 7) + (index >> 8) + seed);
        }

        return bytes;
    }

    /// <summary>
    ///  Checks everything that a volume's tables say of each other.
    /// </summary>
    /// <param name="image">The volume.</param>
    internal static void Check(byte[] image)
    {
        if (image[2 * BlockSize] == 0xD2) { CheckMfs(image); } else { CheckHfs(image); }
        Open(image).Problems.Should().BeEmpty();
    }

    private static int U16(ReadOnlySpan<byte> bytes) => BinaryPrimitives.ReadUInt16BigEndian(bytes);

    private static int I32(ReadOnlySpan<byte> bytes) => BinaryPrimitives.ReadInt32BigEndian(bytes);

    // Reads an MFS volume's tables by themselves: each entry is whole in its block and has a number of its own, each fork
    // has the blocks that its length needs, and the counts are right.
    private static void CheckMfs(byte[] image)
    {
        ReadOnlySpan<byte> information = image.AsSpan(2 * BlockSize, BlockSize);
        int count = U16(information[18..]);
        int size = I32(information[20..]);
        HashSet<int> used = [];
        HashSet<int> numbers = [];
        int files = 0;
        int Next(int block)
        {
            ReadOnlySpan<byte> map = image.AsSpan((2 * BlockSize) + 64 + ((block - 2) * 3 / 2), 2);
            return (block & 1) == 0 ? U16(map) >> 4 : U16(map) & 0xFFF;
        }

        for (int block = U16(information[14..]); block < U16(information[14..]) + U16(information[16..]); block++)
        {
            Span<byte> entries = image.AsSpan(block * BlockSize, BlockSize);
            int at = 0;
            while (at + 51 <= BlockSize && (entries[at] & 0x80) != 0)
            {
                Span<byte> entry = entries[at..];
                (at + 51 + entry[50]).Should().BeLessThanOrEqualTo(BlockSize);
                numbers.Add(I32(entry[18..])).Should().BeTrue();
                I32(entry[18..]).Should().BeLessThan(I32(information[30..]));
                foreach (int fork in (ReadOnlySpan<int>)[22, 32])
                {
                    int blocks = 0;
                    int next = U16(entry[fork..]);
                    if (next == 0) { next = 1; }
                    for (; next != 1; next = Next(next))
                    {
                        next.Should().BeInRange(2, count + 1);
                        used.Add(next).Should().BeTrue();
                        blocks++;
                    }

                    I32(entry[(fork + 6)..]).Should().Be(blocks * size);
                    ((I32(entry[(fork + 2)..]) + size - 1) / size).Should().BeLessThanOrEqualTo(blocks);
                }

                files++;
                at += (51 + entry[50] + 1) & ~1;
            }

            // An entry after a free place would not be found.
            if (at < BlockSize) { entries[at].Should().Be(0); }
        }

        files.Should().Be(U16(information[12..]));
        int free = Enumerable.Range(2, count).Count(block => Next(block) == 0);
        (count - free).Should().Be(used.Count);
        U16(information[34..]).Should().Be(free);
    }

    // Reads an HFS volume's tables by themselves: the trees, the threads, the counts, and the map of blocks, which has
    // exactly those of all the files.
    private static void CheckHfs(byte[] image)
    {
        ReadOnlySpan<byte> information = image.AsSpan(2 * BlockSize, BlockSize);
        int count = U16(information[18..]);
        int size = I32(information[20..]);
        int first = U16(information[28..]) * BlockSize;
        HashSet<int> used = [];
        Dictionary<(byte Fork, int File, int Block), byte[]> extents = [];
        foreach ((byte[] key, byte[] data) in CheckTree(Contents(I32(information[130..]), I32(information[130..]), information.Slice(134, 12), 0, 3)))
        {
            key.Should().HaveCount(7);
            extents.Add((key[0], I32(key.AsSpan(1)), U16(key.AsSpan(5))), data);
        }

        List<(byte[] Key, byte[] Data)> records = CheckTree(Contents(I32(information[146..]), I32(information[146..]), information.Slice(150, 12), 0, 4));
        Dictionary<int, (int Parent, string Name)> directories = [];
        Dictionary<int, int> inside = [];
        Dictionary<int, (int Parent, string Name)> threads = [];
        HashSet<int> numbers = [];
        int files = 0;
        foreach ((byte[] key, byte[] data) in records)
        {
            int parent = I32(key.AsSpan(1));
            string name = Encoding.Latin1.GetString(key, 6, key[5]);
            if (data[0] is 1 or 2) { inside[parent] = inside.GetValueOrDefault(parent) + 1; }
            switch (data[0])
            {
                case 1:
                    data.Should().HaveCount(70);
                    numbers.Add(I32(data.AsSpan(6))).Should().BeTrue();
                    directories[I32(data.AsSpan(6))] = (parent, name);
                    break;
                case 2:
                    data.Should().HaveCount(102);
                    int number = I32(data.AsSpan(20));
                    numbers.Add(number).Should().BeTrue();
                    Contents(I32(data.AsSpan(26)), I32(data.AsSpan(30)), data.AsSpan(74, 12), 0, number);
                    Contents(I32(data.AsSpan(36)), I32(data.AsSpan(40)), data.AsSpan(86, 12), 0xFF, number);
                    files++;
                    break;
                case 3:
                    name.Should().BeEmpty();
                    threads[parent] = (I32(data.AsSpan(10)), Encoding.Latin1.GetString(data, 15, data[14]));
                    break;
            }
        }

        extents.Should().BeEmpty("every record of the extents tree is some file's");
        threads.Should().BeEquivalentTo(directories);
        directories[2].Parent.Should().Be(1);
        numbers.Max().Should().BeLessThan(I32(information[30..]));
        foreach ((byte[] key, byte[] data) in records)
        {
            if (data[0] == 1)
            {
                U16(data.AsSpan(4)).Should().Be(inside.GetValueOrDefault(I32(data.AsSpan(6))));
            }

            if (data[0] is 1 or 2 && I32(key.AsSpan(1)) != 1)
            {
                directories.Should().ContainKey(I32(key.AsSpan(1)));
            }
        }

        I32(information[84..]).Should().Be(files);
        I32(information[88..]).Should().Be(directories.Count - 1);
        U16(information[82..]).Should().Be(directories.Values.Count(directory => directory.Parent == 2));
        U16(information[12..]).Should().Be(inside.GetValueOrDefault(2) - U16(information[82..]));
        U16(information[34..]).Should().Be(count - used.Count);
        ReadOnlySpan<byte> map = image.AsSpan(U16(information[14..]) * BlockSize);
        for (int block = 0; block < count; block++)
        {
            ((map[block / 8] & (0x80 >> (block % 8))) != 0).Should().Be(used.Contains(block), $"block {block}");
        }

        image.AsSpan(image.Length - (2 * BlockSize) + 130, 32).SequenceEqual(information.Slice(130, 32)).Should().BeTrue();

        // A fork's contents, whose blocks no other has, taking its records from the extents.
        byte[] Contents(int length, int allocated, ReadOnlySpan<byte> runs, byte fork, int file)
        {
            List<byte> contents = [];
            length.Should().BeLessThanOrEqualTo(allocated);
            while (contents.Count < allocated)
            {
                for (int run = 0; run < 12; run += 4)
                {
                    int start = U16(runs[run..]);
                    int blocks = U16(runs[(run + 2)..]);
                    for (int block = start; block < start + blocks; block++)
                    {
                        used.Add(block).Should().BeTrue($"block {block}");
                    }

                    contents.AddRange(image.AsSpan(first + (start * size), blocks * size));
                }

                if (contents.Count < allocated)
                {
                    extents.Remove((fork, file, contents.Count / size), out byte[]? more).Should().BeTrue();
                    runs = more;
                }
            }

            contents.Should().HaveCount(allocated);
            return [.. contents];
        }
    }

    // Reads a tree from its root, and checks that its nodes, their links, their keys, the map and the header agree.
    private static List<(byte[] Key, byte[] Data)> CheckTree(byte[] tree)
    {
        tree[8].Should().Be(Header);
        int depth = U16(tree.AsSpan(14));
        int root = I32(tree.AsSpan(16));
        int nodes = I32(tree.AsSpan(36));
        nodes.Should().Be(tree.Length / BlockSize);
        HashSet<int> taken = [0];
        List<(byte[] Key, byte[] Data)> level = [];
        List<int> places = depth == 0 ? [] : [root];
        if (depth == 0) { root.Should().Be(0); }
        for (int height = depth; height > 0; height--)
        {
            List<(byte[] Key, byte[] Data)> records = [];
            for (int index = 0; index < places.Count; index++)
            {
                ReadOnlySpan<byte> node = tree.AsSpan(places[index] * BlockSize, BlockSize);
                taken.Add(places[index]).Should().BeTrue();
                I32(node).Should().Be(index + 1 < places.Count ? places[index + 1] : 0);
                I32(node[4..]).Should().Be(index == 0 ? 0 : places[index - 1]);
                node[8].Should().Be(height == 1 ? Leaf : (byte)0);
                node[9].Should().Be((byte)height);
                int count = U16(node[10..]);
                count.Should().BePositive();
                U16(node[510..]).Should().Be(14);
                for (int record = 0; record < count; record++)
                {
                    int start = U16(node[(510 - (2 * record))..]);
                    int end = U16(node[(508 - (2 * record))..]);
                    end.Should().BeInRange(start + 1, 508 - (2 * count) + 2);
                    int data = (start + node[start] + 2) & ~1;
                    records.Add((node.Slice(start + 1, node[start]).ToArray(), node[data..end].ToArray()));

                    // The first key of a node is the one above it, up to its own length.
                    if (record == 0 && height != depth)
                    {
                        level[index].Key.AsSpan(0, node[start]).SequenceEqual(node.Slice(start + 1, node[start])).Should().BeTrue();
                    }
                }
            }

            level = records;
            if (height > 1) { places = [.. level.Select(record => I32(record.Data))]; }
        }

        I32(tree.AsSpan(20)).Should().Be(level.Count);
        I32(tree.AsSpan(24)).Should().Be(places.Count == 0 ? 0 : places[0]);
        I32(tree.AsSpan(28)).Should().Be(places.Count == 0 ? 0 : places[^1]);
        List<byte> map = [.. tree.AsSpan(HeaderMap, 256)];
        for (int next = I32(tree); next != 0; next = I32(tree.AsSpan(next * BlockSize)))
        {
            tree[(next * BlockSize) + 8].Should().Be(Map);
            taken.Add(next).Should().BeTrue();
            map.AddRange(tree.AsSpan((next * BlockSize) + 14, 492));
        }

        (map.Count * 8).Should().BeGreaterThanOrEqualTo(nodes);
        for (int node = 0; node < map.Count * 8; node++)
        {
            ((map[node / 8] & (0x80 >> (node % 8))) != 0).Should().Be(taken.Contains(node));
        }

        I32(tree.AsSpan(40)).Should().Be(nodes - taken.Count);
        return level;
    }

    private static int CatalogBlocks(byte[] image) => I32(image.AsSpan((2 * BlockSize) + 146)) / AllocationSize;

    // The first runs of a file in the root of a blank volume.
    private static List<(int First, int Count)> Runs(byte[] image, string name)
    {
        Span<byte> record = Record(image, name);
        return [(U16(record[74..]), U16(record[76..]))];
    }

    // The record of a file in the root, by its key.
    private static Span<byte> Record(byte[] image, string name)
    {
        byte[] key = [0, 0, 0, 2, (byte)name.Length, .. Encoding.ASCII.GetBytes(name)];
        return image.AsSpan(image.AsSpan().IndexOf(key) + key.Length + ((name.Length + 1) & 1));
    }
}
