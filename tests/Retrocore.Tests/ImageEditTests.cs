// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  An image changed in the image explorer: its changes undone, redone and saved, and files copied into it.
/// </summary>
[TestClass]
public class ImageEditTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-edit-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Changes of any length are undone and made again byte for byte, and the image differs from its file until it is
    ///  saved, or undone to what was saved.
    /// </summary>
    [TestMethod]
    public void ChangesAreUndoneAndRedone()
    {
        Random random = new(7);
        byte[] first = new byte[2000];
        random.NextBytes(first);
        ImageEdit edit = new(Write("a.dsk", first), first);
        List<byte[]> images = [first];
        for (int change = 0; change < 20; change++)
        {
            byte[] next = [.. images[^1]];
            Array.Resize(ref next, next.Length + random.Next(-300, 300));
            for (int at = 0; at < 5; at++) { next[random.Next(next.Length)] ^= 0x55; }
            edit.Apply($"Change {change}", next).Should().BeTrue();
            images.Add(next);
        }

        edit.Apply("Nothing", [.. images[^1]]).Should().BeFalse();
        for (int at = 19; at >= 0; at--)
        {
            edit.LastDone?.Name.Should().Be($"Change {at}");
            edit.IsChanged.Should().BeTrue();
            edit.Undo();
            edit.Bytes.Should().Equal(images[at]);
        }

        edit.IsChanged.Should().BeFalse();
        edit.LastDone.Should().BeNull();
        for (int at = 1; at <= 20; at++)
        {
            edit.Redo();
            edit.Bytes.Should().Equal(images[at]);
        }

        edit.NextUndone.Should().BeNull();
    }

    /// <summary>
    ///  A sector whose change leaves the disk with no file system is still there to correct, until something else changes
    ///  the image.
    /// </summary>
    [TestMethod]
    public void ASectorThatBreaksTheVolumeCanBeCorrected()
    {
        byte[] disk = NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "dos33"), ".dsk");
        string path = Write("a.dsk", disk);
        ImageEdit edit = new(path, disk);
        SectorTarget target = new(new ImageLocation(MediaImage.Open(path), 1), 17 * 16, "track 17, sector 0");
        byte[] before = target.Read(edit);
        byte[] broken = new byte[before.Length];
        broken.AsSpan().Fill(0xFF);
        target.Store(edit, broken).Should().Equal(broken);
        MediaRecognizer.Read(edit.Bytes, ".dsk").SelectMany(reading => reading.Volumes).Should().BeEmpty();
        target.Read(edit).Should().Equal(broken);
        target.Store(edit, before);
        edit.Bytes.Should().Equal(disk);

        target.Store(edit, broken);
        byte[] other = [.. edit.Bytes];
        other[0] ^= 1;
        edit.Apply("Other", other);
        Action read = () => target.Read(edit);
        read.Should().Throw<IOException>().WithMessage("*no longer has the volume*");
    }

    /// <summary>
    ///  A save writes the image and keeps the one it replaces; undoing past it leaves something to save, and a change
    ///  made then cannot lead back to what was saved.
    /// </summary>
    [TestMethod]
    public void SavesAreUndoneToo()
    {
        string path = Write("a.dsk", [1, 2, 3]);
        ImageEdit edit = new(path, [1, 2, 3]);
        edit.Apply("One", [1, 2, 4]);
        edit.Save().Write.Outcome.Should().Be("written");
        File.ReadAllBytes(path).Should().Equal(1, 2, 4);
        edit.IsChanged.Should().BeFalse();
        edit.Undo();
        edit.IsChanged.Should().BeTrue();
        edit.Apply("Other", [9, 2, 3]);
        edit.Undo();
        edit.IsChanged.Should().BeTrue("the file has [1, 2, 4]");
        edit.Save().Write.Outcome.Should().Be("written");
        File.ReadAllBytes(path).Should().Equal(1, 2, 3);
    }

    /// <summary>
    ///  A file changed by something else is not written over unless that is agreed to, for the file as it is now.
    /// </summary>
    [TestMethod]
    public void AFileChangedElsewhereIsAskedAbout()
    {
        string path = Write("a.dsk", [1]);
        ImageEdit edit = new(path, [1]);
        edit.Apply("One", [2]);
        Write("a.dsk", [7, 7]);
        ImageWrite refused = edit.Save().Write;
        refused.Outcome.Should().Be("conflict");
        File.ReadAllBytes(path).Should().Equal(7, 7);
        edit.IsChanged.Should().BeTrue();
        edit.Save(new Overwrite(refused.Revision?.Sha256)).Write.Outcome.Should().Be("written");
        File.ReadAllBytes(path).Should().Equal(2);
    }

    /// <summary>
    ///  Each file system gives the nearest name it takes, keeps one it takes already, and takes what it gives.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="name">A name.</param>
    /// <param name="fitted">The name it gives.</param>
    /// <param name="second">The name it gives for a second file.</param>
    [TestMethod]
    [DataRow("DOS", "MY FILE", "MY FILE", "MY FILE2")]
    [DataRow("DOS", "1, 2.TXT", "A1. 2.TXT", "A1. 22.TXT")]
    [DataRow("DOS", "A NAME LONGER THAN THIRTY CHARACTERS", "A NAME LONGER THAN THIRTY CHAR", "A NAME LONGER THAN THIRTY CHA2")]
    [DataRow("DOS", "TRAILING ", "TRAILING", "TRAILING2")]
    [DataRow("ProDOS", "My File", "MY.FILE", "MY.FILE2")]
    [DataRow("ProDOS", "A.LONG.NAME.HERE.TXT", "A.LONG.NAME.TXT", "A.LONG.NAM2.TXT")]
    [DataRow("ProDOS", "42", "A42", "A422")]
    [DataRow("Pascal", "a program?.text", "A.PROGRAM..TEXT", "A.PROGRAM2.TEXT")]
    [DataRow("CP/M", "read me first.text", "READ-ME-.TEX", "READ-ME2.TEX")]
    [DataRow("CP/M", "3:LONGERNAME.COM", "3:LONGERNA.COM", "3:LONGERN2.COM")]
    [DataRow("LDOS", "my file.1st", "MYFILE/X1S", "MYFILE2/X1S")]
    [DataRow("LDOS", "GAME/BAS", "GAME/BAS", "GAME2/BAS")]
    [DataRow("RS-DOS", "a \"b\".basic", "A--B-.BAS", "A--B-2.BAS")]
    [DataRow("RS-DOS", ".", "-", "-2")]
    public void NamesFit(string system, string name, string fitted, string second)
    {
        (byte[] image, string extension) = Blank(system);
        IEditableVolume volume = Volume(image, extension);
        volume.FitName(name).Should().Be(fitted);
        volume.FitName(name, 2).Should().Be(second);
        volume.FitName(fitted).Should().Be(fitted);
        volume = Volume(volume.Write(fitted, [1]), extension);
        volume = Volume(volume.Write(second, [2]), extension);
        volume.Read(volume.List().Single(file => file.Path == volume.Listed(second)).Path)[0].Should().Be(2);
    }

    /// <summary>
    ///  Local files and folders are copied as one change, with their types and new names, and a name that is taken is
    ///  asked about once.
    /// </summary>
    [TestMethod]
    public void LocalFilesAreCopiedIn()
    {
        string from = Directory.CreateDirectory(Path.Join(_folder, "from", "My Games")).FullName;
        File.WriteAllBytes(Path.Join(from, "MAZE#062000"), [1, 2, 3]);
        File.WriteAllBytes(Path.Join(from, "read me.txt"), [4]);
        byte[] image = MediaExplorerFixtures.ProDos(280);
        ImageEdit edit = new(Write("work.po", image), image);
        VolumeImport import = Import(edit, copy => copy.Files([from, Path.Join(from, "read me.txt")], ""));
        import.Problems.Should().BeEmpty();
        import.Copies.Should().Be(3);
        import.Renamed.Should().Equal(("MY GAMES", "MY.GAMES"), ("READ ME.TXT", "MY.GAMES/READ.ME.TXT"), ("READ ME.TXT", "READ.ME.TXT"));
        IEditableVolume volume = Volume(edit.Bytes, ".po");
        volume.List("MY.GAMES").Select(file => (file.Name, file.Type, file.Address)).Should().Contain(("MAZE", "BIN", 0x2000L));
        volume.List("MY.GAMES").Single(file => file.Name == "READ.ME.TXT").Type.Should().Be("TXT");
        volume.Read("MY.GAMES/MAZE").Should().Equal(1, 2, 3);

        // Copied again, the folder is joined, and its files are asked about.
        List<string> asked = [];
        import = Import(edit, copy => copy.Files([from], ""), Asked);
        asked.Should().Equal("MY.GAMES/MAZE", "MY.GAMES/READ.ME.TXT");
        import.Copies.Should().Be(2);
        Volume(edit.Bytes, ".po").List("MY.GAMES").Should().HaveCount(4);
        edit.Undo();
        edit.Undo();
        edit.Bytes.Should().Equal(image);

        NameTaken Asked(string path)
        {
            asked.Add(path);
            return NameTaken.KeepBoth;
        }
    }

    /// <summary>
    ///  A file goes from one image to another with its type, address and lock where the other has them, and what is lost
    ///  is said.
    /// </summary>
    [TestMethod]
    public void FilesGoBetweenImages()
    {
        DosFile locked = DosFile.Binary("MAZE", 0x2000, [1, 2, 3]) with { Locked = true };
        byte[] dos = DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], [locked], 16);
        IEditableVolume from = Volume(dos, ".dsk");
        byte[] image = MediaExplorerFixtures.ProDos(280);
        ImageEdit edit = new(Write("work.po", image), image);
        Import(edit, copy => copy.Files(from, from.List(), "")).Problems.Should().BeEmpty();
        IEditableVolume volume = Volume(edit.Bytes, ".po");
        MediaFile maze = volume.List().Single(file => file.Name == "MAZE");
        (maze.Type, maze.Address, maze.Locked, maze.Length).Should().Be(("BIN", 0x2000L, true, 3L));

        // A type that DOS lacks becomes binary, at its address.
        volume = Volume(volume.Write("MENU", [5], new("SYS", 0x2000)), ".po");
        edit = new(Write("games.dsk", dos), dos);
        VolumeImport import = Import(edit, copy => copy.Files(volume, volume.List().Where(file => file.Name == "MENU"), ""));
        import.Copies.Should().Be(1);
        import.Problems.Should().ContainSingle().Which.Should().Match<VolumeCopyProblem>(problem => problem.Copied && problem.Problem.Contains("no type"));
        Volume(edit.Bytes, ".dsk").List().Single(file => file.Name == "MENU").Address.Should().Be(0x2000);

        // CP/M has no types, and RS-DOS no locks.
        (byte[] coco, string extension) = Blank("RS-DOS");
        edit = new(Write($"coco{extension}", coco), coco);
        import = Import(edit, copy => copy.Files(from, from.List(), ""));
        import.Problems.Should().ContainSingle().Which.Problem.Should().Contain("lock");
        import.Untyped.Should().Be(import.Copies);
        Volume(edit.Bytes, extension).Read("MAZE").Should().Equal(1, 2, 3);
    }

    /// <summary>
    ///  A tape's files go to a disk of the same machine and back with their contents and types, under names that each
    ///  takes, and are read there as they were on the tape.
    /// </summary>
    [TestMethod]
    public void FilesGoBetweenATapeAndADisk()
    {
        byte[] coco = BasicProgram.Parse("10 PRINT 1\n", BasicDialect.ColorBasicWith(extended: true, disk: 0)).Program?.ToImage() ?? [];
        byte[] trs80 = BasicProgram.Parse("10 PRINT 1\n", BasicDialect.Level2).Program?.ToImage() ?? [];
        byte[] code = [0x86, 1, 0x39];
        (string, byte[], string[])[] tapes =
        [
            ("RS-DOS", [.. CocoTape.WriteBasic("PROG", coco), .. CocoTape.Write("CODE", 0x3000, code, 0x3000)], ["PROG.BAS", "CODE.BIN"]),
            ("LDOS", [.. new byte[255], 0xA5, 0xD3, 0xD3, 0xD3, (byte)'P', .. trs80, .. SystemTape.Write("CODE", 0x7000, code, 0x7000)], ["P/BAS", "CODE/CMD"])
        ];

        foreach ((string system, byte[] tape, string[] names) in tapes)
        {
            IEditableVolume from = Volume(tape, ".cas");
            (byte[] image, string extension) = Blank(system);
            ImageEdit edit = new(Write($"{system}{extension}", image), image);
            VolumeImport import = Import(edit, copy => copy.Files(from, from.List(), ""));
            import.Problems.Should().BeEmpty();
            import.Untyped.Should().Be(0);
            IEditableVolume disk = Volume(edit.Bytes, extension);
            disk.List().Select(file => file.Name).Should().Contain(names);
            MediaFile[] files = [.. names.Select(name => disk.List().Single(file => file.Name == name))];
            files.Select(file => disk.Read(file.Path)).Should().BeEquivalentTo(from.List().Select(file => from.Read(file.Path)), options => options.WithStrictOrdering());

            // Each shows as the same on both.
            FilePreview.Of(disk.FileSystem, files[0], disk.Read(files[0].Path)).Text.Should().Contain("10 PRINT 1")
                .And.Be(FilePreview.Of(from.FileSystem, from.List()[0], from.Read(from.List()[0].Path)).Text);

            CodeListing.Of(from.FileSystem, from.List()[1], from.Read("CODE")).Text.Should()
                .Be(CodeListing.Of(disk.FileSystem, files[1], disk.Read(files[1].Path)).Text)
                .And.Contain(system == "LDOS" ? "\n7000" : "\n3000");

            // A program's name record does not go on a tape, whether from a folder or a disk, which is said.
            if (system == "LDOS")
            {
                byte[] named = LoadModule.Write(0x7000, code, 0x7000, "NAMED");
                edit = new(Write("named.cas", tape), tape);
                string local = Write("named.cmd", named);
                Import(edit, copy => copy.Files([local], "")).Problems.Should().ContainSingle(problem => problem.Copied);
                IEditableVolume more = Volume(disk.Write("NAMED/CMD", named), extension);
                import = Import(edit, copy => copy.Files(more, more.List().Where(file => file.Name == "NAMED/CMD"), ""), _ => NameTaken.Replace);
                import.Problems.Should().ContainSingle(problem => problem.Copied);
                import.Copied.Should().BeEmpty("a move leaves the original");
            }

            // Back on the tape with nothing else, each records as it was.
            edit = new(Write($"{system}.cas", tape), tape);
            Import(edit, copy => copy.Files(disk, files, ""), _ => NameTaken.Replace).Problems.Should().BeEmpty();
            IEditableVolume back = Volume(edit.Bytes, ".cas");
            back.List().Select(file => (file.Name, file.Type)).Should().Equal(from.List().Select(file => (file.Name, file.Type)));
            back.Read("CODE").Should().Equal(from.Read("CODE"));
        }
    }

    /// <summary>
    ///  A CP/M file keeps its user number on another CP/M disk, beside another user's file of the same name, and has no
    ///  part of it on any other.
    /// </summary>
    [TestMethod]
    public void UserNumbersAreKept()
    {
        (byte[] image, string extension) = Blank("CP/M");
        IEditableVolume from = Volume(Volume(image, extension).Write("3:NOTES.TXT", [3]), extension);
        image = Volume(image, extension).Write("NOTES.TXT", [0]);
        ImageEdit edit = new(Write($"cpm{extension}", image), image);
        Import(edit, copy => copy.Files(from, from.List(), "")).Renamed.Should().BeEmpty();
        Volume(edit.Bytes, extension).List().Select(file => file.Path).Should().BeEquivalentTo("NOTES.TXT", "3:NOTES.TXT");
        (image, extension) = Blank("RS-DOS");
        edit = new(Write($"coco{extension}", image), image);
        Import(edit, copy => copy.Files(from, from.List(), ""));
        Volume(edit.Bytes, extension).List().Should().ContainSingle(file => file.Path == "NOTES.TXT");
    }

    /// <summary>
    ///  What cannot be copied is said, and the rest are; a directory does not go to a volume without them.
    /// </summary>
    [TestMethod]
    public void WhatIsNotCopiedIsSaid()
    {
        string folder = Directory.CreateDirectory(Path.Join(_folder, "sub")).FullName;
        string large = Write("large.bin", new byte[150_000]);
        string small = Write("small.bin", [1]);
        (byte[] image, string extension) = Blank("DOS");
        ImageEdit edit = new(Write($"disk{extension}", image), image);
        VolumeImport import = Import(edit, copy => copy.Files([folder, large, small, Path.Join(_folder, "gone")], ""));
        import.Copies.Should().Be(1);
        import.Problems.Select(problem => (problem.Path, problem.Copied)).Should().Equal((folder, false), (large, false), (Path.Join(_folder, "gone"), false));
    }

    /// <summary>
    ///  Deleting a directory deletes all in it.
    /// </summary>
    [TestMethod]
    public void DirectoriesAreDeletedWhole()
    {
        byte[] image = MediaExplorerFixtures.ProDos(280);
        ImageEdit edit = new(Write("work.po", image), image);
        VolumeEditor editor = new(edit, 1);
        editor.Change(volume => ((IDirectoryVolume)volume).MakeDirectory("ONE"));
        editor.Change(volume => ((IDirectoryVolume)volume).MakeDirectory("ONE/TWO"));
        editor.Change(volume => volume.Write("ONE/TWO/FILE", [1]));
        int before = Volume(image, ".po").List().Count;
        editor.Delete(editor.Volume.List().Single(file => file.Name == "ONE"));
        editor.Volume.List().Should().HaveCount(before);
        editor.Commit("Nothing left").Should().BeTrue("the entries keep what they were");
    }

    /// <summary>
    ///  An image is opened with its unsaved changes, and one moved from another is undone with it, unless that has later
    ///  changes.
    /// </summary>
    [TestMethod]
    public void AMoveIsUndoneOnBothImages()
    {
        string first = Write("first.po", MediaExplorerFixtures.ProDos(280));
        string second = Write("second.po", MediaExplorerFixtures.ProDos(280));
        ImageEdit one = ImageEdits.For(MediaImage.Open(first));
        ImageEdit two = ImageEdits.For(MediaImage.Open(second));
        List<ImageEdit> part = [];
        Change(one, "NEW", part);
        Change(two, "NEW", part);
        MediaImage.Open(first).Volumes[0].List().Should().Contain(file => file.Name == "NEW");
        ImageEdits.Unsaved.Should().Contain([one, two]);
        Change(two, "LATER", part: null);
        ((Action)(() => ImageEdits.Undo(one))).Should().Throw<IOException>().WithMessage("*second.po too, which was changed since*");
        ImageEdits.Undo(two).Should().Equal(two);
        ImageEdits.Undo(one).Should().BeEquivalentTo([one, two]);
        (one.IsChanged, two.IsChanged).Should().Be((false, false));
        ImageEdits.Redo(two).Should().HaveCount(2);

        // A file moved is not deleted again from one image when the other can no longer have it.
        ImageEdits.Undo(one);
        Change(two, "LATER", part: null);
        ((Action)(() => ImageEdits.Redo(one))).Should().Throw<IOException>().WithMessage("*second.po too, which was changed since*");
        one.IsChanged.Should().BeFalse();
        ImageEdits.Undo(two);

        // An image read before the change is not the one to change.
        MediaImage old = MediaImage.Open(first);
        Change(one, "OTHER", part: null);
        ((Action)(() => ImageEdits.For(old))).Should().Throw<IOException>().WithMessage("*Read it again*");

        static void Change(ImageEdit edit, string name, List<ImageEdit>? part)
        {
            VolumeEditor editor = new(edit, 1);
            editor.Change(volume => volume.Write(name, [1]));
            editor.Commit($"Copy {name}", part);
        }
    }

    /// <summary>
    ///  Of several files with one name, those chosen are deleted, whatever order they are given in.
    /// </summary>
    [TestMethod]
    public void FilesWithOneNameAreDeletedAsChosen()
    {
        DosFile[] files = [.. Enumerable.Range(1, 4).Select(value => DosFile.Binary("SAME", 0x2000, [(byte)value]))];
        byte[] image = DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], files, 16);
        ImageEdit edit = new(Write("same.dsk", image), image);
        VolumeEditor editor = new(edit, 1);
        IReadOnlyList<MediaFile> list = editor.Volume.List();
        editor.Delete([list[0], list[2]], "");
        editor.Commit("Delete").Should().BeTrue();
        IEditableVolume volume = Volume(edit.Bytes, ".dsk");
        volume.List().Select(file => volume.Read(file.Path)[0]).Should().Equal(2, 4);
    }

    /// <summary>
    ///  A move that could delete what it copied is refused.
    /// </summary>
    /// <param name="moved">The directory moved.</param>
    /// <param name="to">Where to.</param>
    /// <param name="refused">What is said of it, or null when it is moved.</param>
    [TestMethod]
    [DataRow("A", "", "*there already*")]
    [DataRow("A/B", "A", "*there already*")]
    [DataRow("A", "A", "*into itself*")]
    [DataRow("A", "a/B", "*into itself*")]
    [DataRow("A/A", "", "*would join A,*")]
    [DataRow("A/B/A", "", "*would join A,*")]
    [DataRow("A", "AB", null)]
    [DataRow("A/B", "", null)]
    [DataRow("A/B", "C", null)]
    public void MovesThatWouldLoseFilesAreRefused(string moved, string to, string? refused)
    {
        int slash = moved.LastIndexOf('/');
        MediaFile directory = new(moved[(slash + 1)..], moved, "DIR", IsDirectory: true);
        Action check = () => VolumeImport.CheckMove([directory], slash < 0 ? "" : moved[..slash], to);
        _ = refused is null ? check.Should().NotThrow() : (object)check.Should().Throw<IOException>().WithMessage(refused);
    }

    private static VolumeImport Import(ImageEdit edit, Action<VolumeImport> copy, Func<string, NameTaken>? taken = null)
    {
        VolumeEditor editor = new(edit, 1);
        VolumeImport import = new(editor, taken ?? (_ => NameTaken.Refuse));
        copy(import);
        editor.Commit("Copy");
        return import;
    }

    private static (byte[] Image, string Extension) Blank(string system) => system switch
    {
        "DOS" => (DosDisk.Create(new byte[3 * 16 * DosDisk.SectorSize], [DosFile.Text("HELLO", "X")], 16), ".dsk"),
        "ProDOS" => (MediaExplorerFixtures.ProDos(280), ".po"),
        "Pascal" => (PascalVolume.Format("WORK", proDosOrder: false), ".dsk"),
        "CP/M" => (CpmChangeTests.Blank("SoftCard", ".dsk"), ".dsk"),
        "LDOS" => (Trs80ChangeTests.Blank("LDOS", ".dmk"), ".dmk"),
        _ => (Trs80ChangeTests.Blank("RS-DOS", ".dsk"), ".dsk")
    };

    private static IEditableVolume Volume(byte[] image, string extension) =>
        (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];

    private string Write(string name, byte[] bytes)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, bytes);
        return path;
    }
}
