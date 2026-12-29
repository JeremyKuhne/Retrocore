// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests taking images out of a library with their files or without, and storing them in another format.
/// </summary>
[TestClass]
public sealed class LibraryImagesTests
{
    private readonly string _root = Path.Join(Path.GetTempPath(), $"retrocore-images-{Guid.NewGuid():N}");

    private string Local => Path.Join(_root, "Local");

    private string Folder => Path.Join(_root, "Library");

    /// <summary>
    ///  Deletes the library.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_root)) { Directory.Delete(_root, recursive: true); }
    }

    /// <summary>
    ///  An image is stored as a compressed WOZ, with its details, and the original stays or goes.
    /// </summary>
    /// <param name="delete">Whether the original goes.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnImageIsConverted(bool delete)
    {
        MediaLibrary library = Make();
        LibraryImages images = new(library, Local, discard: null);
        string id = Id(Image(library, 0));
        string was = LibraryTitles.Text(Image(library, 0), "path") ?? "";

        LibraryFormat woz = images.Formats([id], CancellationToken.None).Single(format => format.Format == "WOZ" && format.Compress);
        woz.Changes.Should().Be(1);
        woz.Losses.Should().BeEmpty();
        LibraryImagesChange done = images.Convert([id], woz, delete, CancellationToken.None);

        done.Images.Should().Be(1);
        done.Left.Should().BeEmpty();
        JsonObject now = Image(library, 0);
        string path = LibraryTitles.Text(now, "path") ?? "";
        path.Should().Be($"{Path.ChangeExtension(was, "woz")}.gz".Replace('\\', '/'));
        Id(now).Should().Be(id);
        LibraryTitles.Text(now, "label").Should().Be("One");
        string full = library.FullPathOf(path) ?? "";
        LibraryTitles.Text(now, "sha256").Should().Be(ImageHashes.Of(full));
        MediaRecognizer.Read(PackedImage.ReadFile(full).Bytes, ".woz")[0].Volumes.Should().NotBeEmpty();
        File.Exists(library.FullPathOf(was)).Should().Be(!delete);
        new LibraryEditor(library).Check(Local).Problems.Should().BeEmpty();
        images.Formats([id], CancellationToken.None).Should().NotContain(format => format.Format == "WOZ" && format.Compress);

        if (delete) { return; }
        new LibraryArranger(library).Put(done.Change.Back).Should().BeTrue();
        LibraryTitles.Text(Image(library, 0), "path").Should().Be(was);
    }

    /// <summary>
    ///  A start of an image that went starts what is left, and the file goes only when asked.
    /// </summary>
    /// <param name="delete">Whether the file goes too.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnImageIsRemoved(bool delete)
    {
        MediaLibrary library = Make();
        LibraryImages images = new(library, Local, discard: null);
        string id = Id(Image(library, 1));
        string path = LibraryTitles.Text(Image(library, 1), "path") ?? "";
        new LibraryEditor(library).Change(file =>
        {
            JsonObject release = LibraryTitles.Releases(file.Titles[0]).Single();
            JsonObject start = new()
            {
                ["id"] = "s1",
                ["name"] = "Start",
                ["machine"] = "apple2-ii",
                ["images"] = new JsonArray(id)
            };

            release["starts"] = new JsonArray(start);
            return true;
        });

        images.FilesOf([id]).Should().Equal(path);
        LibraryImagesChange done = images.Remove([id], delete);

        done.Images.Should().Be(delete ? 1 : 0);
        File.Exists(library.FullPathOf(path)).Should().Be(!delete);
        JsonObject left = LibraryTitles.Releases(new LibraryEditor(library).Read().Titles[0]).Single();
        LibraryTitles.Images(left).Should().ContainSingle();
        LibraryTitles.Starts(left).Single()["images"].Should().BeNull();
        if (delete) { return; }

        // A file of no title can be deleted later, and one that a title has can't be.
        string other = LibraryTitles.Text(Image(library, 0), "path") ?? "";
        LibraryImagesChange deleted = images.Delete([path, other]);
        deleted.Images.Should().Be(1);
        deleted.Left.Single().File.Should().Be(other);
        File.Exists(library.FullPathOf(path)).Should().BeFalse();
        File.Exists(library.FullPathOf(other)).Should().BeTrue();
    }

    /// <summary>
    ///  A file that another title has too stays when one of them goes.
    /// </summary>
    [TestMethod]
    public void ASharedFileStays()
    {
        MediaLibrary library = Make();
        LibraryEditor editor = new(library);
        string shared = LibraryTitles.Text(Image(library, 0), "path") ?? "";
        editor.Add([library.FullPathOf(shared) ?? ""], new() { Title = "Another" }, Local);
        LibraryImages images = new(library, Local, discard: null);

        images.Remove([Id(editor.Read().Titles[0])], deleteFiles: true).Images.Should().Be(1);

        File.Exists(library.FullPathOf(shared)).Should().BeTrue();
        LibraryTitles.Text(editor.Read().Titles.Single(), "name").Should().Be("Another");
    }

    /// <summary>
    ///  A file stays for a title that has it by its hash, as after its own was moved, and the last image takes its title.
    /// </summary>
    [TestMethod]
    public void AFileThatATitleHasByItsHashStays()
    {
        MediaLibrary library = Make();
        LibraryEditor editor = new(library);
        string shared = LibraryTitles.Text(Image(library, 0), "path") ?? "";
        string other = LibraryTitles.Text(Image(library, 1), "path") ?? "";
        editor.Add([library.FullPathOf(shared) ?? ""], new() { Title = "Another" }, Local);
        editor.Change(file =>
        {
            LibraryTitles.All(file.Titles).Last().Image["path"] = "gone/one.dsk";
            return true;
        });

        LibraryImages images = new(library, Local, discard: null);
        string[] ids = [Id(Image(library, 0)), Id(Image(library, 1))];
        images.FilesOf(ids).Should().Equal(other);
        images.Remove(ids, deleteFiles: true).Images.Should().Be(1);

        File.Exists(library.FullPathOf(shared)).Should().BeTrue();
        LibraryTitles.Text(editor.Read().Titles.Single(), "name").Should().Be("Another");

        // The title that is left has the file, wherever it says that it is.
        images.FilesOf([Id(Image(library, 0))]).Should().Equal(shared);
    }

    /// <summary>
    ///  What the library says of a file itself is said of the new one, and a file in use is neither converted nor deleted.
    /// </summary>
    [TestMethod]
    public void DetailsOfAFileAreKeptAndFilesInUseStay()
    {
        MediaLibrary library = Make();
        LibraryEditor editor = new(library);
        string id = Id(Image(library, 0));
        string was = LibraryTitles.Text(Image(library, 0), "path") ?? "";
        editor.Change(file =>
        {
            file.Items[was] = new() { ["notes"] = "Mine" };
            return true;
        });

        LibraryImages used = new(library, Local, discard: null, keep: _ => "It is used.", busy: _ => "It is busy.");
        LibraryFormat woz = used.Formats([id], CancellationToken.None).Single(format => format.Format == "WOZ" && format.Compress);
        LibraryImagesChange none = used.Convert([id], woz, deleteOriginals: true, CancellationToken.None);
        none.Images.Should().Be(0);
        none.Left.Should().Equal((was, "It is busy."));
        LibraryTitles.Text(Image(library, 0), "path").Should().Be(was);

        // Nothing is said to be deleted when what could be was not there.
        LibraryImages kept = new(library, Local, discard: null, keep: _ => "It is used.");
        LibraryImagesChange missing = kept.Delete([was, "gone.dsk"]);
        missing.Images.Should().Be(0);
        missing.Deleted.Should().BeEmpty();
        kept.Convert([id], woz, deleteOriginals: true, CancellationToken.None).Left.Should().Equal((was, "It is used."));
        File.Exists(library.FullPathOf(was)).Should().BeTrue();
        string now = LibraryTitles.Text(Image(library, 0), "path") ?? "";
        JsonObject item = editor.Read().Items[now];
        LibraryTitles.Text(item, "notes").Should().Be("Mine");
        LibraryTitles.Text(item, "sha256").Should().Be(ImageHashes.Of(library.FullPathOf(now) ?? ""));

        // Its details are said again when it could not be deleted.
        LibraryImages full = new(library, Local, _ => throw new IOException("There is no room."));
        full.Delete([was]).Left.Should().Equal((was, "There is no room."));
        LibraryTitles.Text(editor.Read().Items[was], "notes").Should().Be("Mine");
    }

    /// <summary>
    ///  An image of a kind that converts to no other can still be compressed, and one that can't be read stops no other.
    /// </summary>
    [TestMethod]
    public void AnImageThatDoesNotConvertIsCompressed()
    {
        MediaLibrary library = Make();
        string rom = Path.Join(_root, "cartridge.rom");
        File.WriteAllBytes(rom, new byte[4096]);
        new LibraryEditor(library).Add([rom], new() { Title = "Cartridge" }, Local);
        LibraryImages images = new(library, Local, discard: null);
        string id = Id(Image(library, 2));

        LibraryFormat same = images.Formats([id], CancellationToken.None).Single();

        same.Format.Should().BeNull();
        same.Compress.Should().BeTrue();
        string was = LibraryTitles.Text(Image(library, 2), "path") ?? "";
        LibraryImagesChange done = images.Convert([id], same, deleteOriginals: true, CancellationToken.None);
        done.Images.Should().Be(1);
        done.Left.Should().BeEmpty();
        done.Deleted.Should().Equal(was);
        File.Exists(library.FullPathOf(was)).Should().BeFalse();
        LibraryTitles.Text(Image(library, 2), "path").Should().Be($"{was}.gz");

        // And unpacked again.
        same = images.Formats([id], CancellationToken.None).Single();
        same.Compress.Should().BeFalse();
        done = images.Convert([id], same, deleteOriginals: true, CancellationToken.None);
        done.Left.Should().BeEmpty();
        done.Deleted.Should().Equal($"{was}.gz");
        LibraryTitles.Text(Image(library, 2), "path").Should().Be(was);
        File.ReadAllBytes(library.FullPathOf(was) ?? "").Should().Equal(new byte[4096]);
    }

    /// <summary>
    ///  Files go to the trash where there is one, and one that can't go there is left and is not deleted for good.
    /// </summary>
    [TestMethod]
    public void FilesGoToTheTrash()
    {
        MediaLibrary library = Make();
        string first = LibraryTitles.Text(Image(library, 0), "path") ?? "";
        string second = LibraryTitles.Text(Image(library, 1), "path") ?? "";
        string trash = Path.Join(_root, "trash.dsk");
        LibraryImages images = new(library, Local, Discard);

        LibraryImagesChange done = images.Remove([Id(Image(library, 0)), Id(Image(library, 1))], deleteFiles: true);

        done.Images.Should().Be(1);
        File.Exists(trash).Should().BeTrue();
        File.Exists(library.FullPathOf(first)).Should().BeFalse();
        done.Left.Should().Equal((second, "There is no room."));
        File.Exists(library.FullPathOf(second)).Should().BeTrue();

        void Discard(IReadOnlyList<string> files)
        {
            if (files.Single() == library.FullPathOf(second)) { throw new IOException("There is no room."); }
            File.Move(files.Single(), trash);
        }
    }

    private static string Id(JsonObject entry) => LibraryTitles.Text(entry, "id") ?? "";

    private static JsonObject Image(MediaLibrary library, int at) =>
        LibraryTitles.All(new LibraryEditor(library).Read().Titles).ElementAt(at).Image;

    // An archive of one title with two disks.
    private MediaLibrary Make()
    {
        Directory.CreateDirectory(Folder);
        new LibraryFile("Library") { Archive = true }.Save(Path.Join(Folder, MediaLibrary.FileName));
        MediaLibrary library = MediaLibrary.Read(Folder, "Library", readOnly: false, []);
        foreach (string name in (string[])["One", "Two"])
        {
            string disk = Path.Join(_root, $"{name}.dsk");
            NewImageFile.Write(disk, NewImage.All.First(kind => kind.Id == "dos33"), name: null, kilobytes: null, system: null, overwrite: false);
            byte[] image = File.ReadAllBytes(disk);
            image[^1] = (byte)name[0];
            File.WriteAllBytes(disk, image);
            new LibraryEditor(library).Add([disk], new() { Title = "Disks", Label = name }, Local);
        }

        return library;
    }
}
