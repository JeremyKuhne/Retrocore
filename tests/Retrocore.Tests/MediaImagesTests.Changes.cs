// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Language;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

// The changes to images that the editor's Disk Images view makes.
public partial class MediaImagesTests
{
    /// <summary>
    ///  Text put in a file changes the image here, and its file once it is saved; Undo takes it back after that too.
    /// </summary>
    [TestMethod]
    public void TextIsWrittenAndSaved()
    {
        string disk = Disk();
        byte[] before = File.ReadAllBytes(disk);
        ((bool?)View(disk, "NOTES", show: null)["editable"]).Should().BeFalse("it is locked");
        Change(disk, "unlock", "NOTES");
        ((bool?)View(disk, "NOTES", show: null)["editable"]).Should().BeTrue();
        ((bool?)View(disk, "NOTES", "bytes")["editable"]).Should().BeFalse();
        Names(Edit(disk, "NOTES", "text", "HELLO\nWORLD\n")["changed"]).Should().Equal("games.dsk");
        ((string?)View(disk, "NOTES", show: null)["text"]).Should().Be("HELLO\nWORLD\n");
        File.ReadAllBytes(disk).Should().Equal(before);

        JsonObject opened = _images.Open(Of(disk));
        ((bool?)opened["changed"]).Should().BeTrue();
        ((string?)opened["undo"]).Should().Be("Edit NOTES");
        Names(_images.Save(Of(disk))["changed"]).Should().Equal("games.dsk");
        File.ReadAllBytes(disk).Should().NotEqual(before);
        ((bool?)_images.Open(Of(disk))["changed"]).Should().BeFalse();

        _images.Step(Of(disk));
        _images.Step(Of(disk));
        opened = _images.Open(Of(disk));
        ((string?)opened["redo"]).Should().Be("Unlock NOTES");
        ((bool?)opened["changed"]).Should().BeTrue();
        _images.Save(Of(disk));
        File.ReadAllBytes(disk).Should().Equal(before);
    }

    /// <summary>
    ///  A file's own bytes read and are written; the same bytes are no change.
    /// </summary>
    [TestMethod]
    public void RawBytesAreWritten()
    {
        string disk = Disk();
        string? data = (string?)View(disk, "MAZE", "raw")["data"];
        byte[] bytes = Convert.FromBase64String(data ?? "");
        bytes.Should().HaveCount(300);
        Names(Edit(disk, "MAZE", "data", data)["changed"]).Should().BeEmpty();
        bytes[0] = 0xEA;
        Edit(disk, "MAZE", "data", Convert.ToBase64String(bytes));
        ((string?)View(disk, "MAZE", "raw")["data"]).Should().Be(Convert.ToBase64String(bytes));
        ((string?)View(disk, "MAZE", "code")["text"]).Should().StartWith("2000");
    }

    /// <summary>
    ///  Files are renamed and deleted, and what a system does not do is refused with the reason.
    /// </summary>
    [TestMethod]
    public void DirectoryChanges()
    {
        string disk = Disk();
        JsonObject rename = Named(disk, "rename", "MAZE");
        rename["name"] = "GAME";
        _images.Change(rename);
        Change(disk, "delete", "A/B", "GAME");
        Listed(disk).Should().Equal("NOTES");
        ((string?)_images.Open(Of(disk))["undo"]).Should().Be("Delete 2 Files");
        JsonObject directory = Named(disk, "makeDirectory");
        directory["name"] = "WORK";
        Action make = () => _images.Change(directory);
        make.Should().Throw<NotSupportedException>().WithMessage("*no directories*");
        Listed(disk).Should().Equal("NOTES");
    }

    /// <summary>
    ///  Local files go in, once it is said what to do about a name that is taken.
    /// </summary>
    [TestMethod]
    public void LocalFilesAreAdded()
    {
        string disk = Disk();
        string local = Path.Join(_folder, "MAZE#062000");
        File.WriteAllBytes(local, [0x60]);
        JsonObject request = Of(disk);
        request["files"] = new JsonArray(local);
        JsonObject asks = _images.Add(request);
        (asks["taken"]?.AsArray().Count).Should().Be(1);
        ((bool?)_images.Open(Of(disk))["changed"]).Should().NotBeTrue();

        request["taken"] = "replace";
        request["convert"] = false;
        ((int?)_images.Add(request)["copied"]).Should().Be(1);
        ((string?)View(disk, "MAZE", "raw")["data"]).Should().Be("YA==");
    }

    /// <summary>
    ///  Files moved to another image are one change on both, which Undo takes back on both.
    /// </summary>
    [TestMethod]
    public void AMoveIsOneChange()
    {
        string disk = Disk();
        string other = Path.Join(_folder, "other.dsk");
        File.WriteAllBytes(other, NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "dos33"), ".dsk"));
        JsonObject source = Of(disk);
        source["files"] = new JsonArray((JsonNode)new JsonObject { ["file"] = "MAZE" });
        JsonObject request = Of(other);
        request["sources"] = new JsonArray((JsonNode)source);
        request["move"] = true;
        JsonObject moved = _images.Add(request);
        Names(moved["changed"]).Should().BeEquivalentTo("games.dsk", "other.dsk");
        ((int?)moved["stayed"]).Should().Be(0);
        Listed(other).Should().Equal("MAZE");
        Listed(disk).Should().Equal("NOTES", "A/B");
        Names(_images.Step(Of(disk))["changed"]).Should().BeEquivalentTo("games.dsk", "other.dsk");
        Listed(other).Should().BeEmpty();
        Listed(disk).Should().Equal("MAZE", "NOTES", "A/B");
    }

    /// <summary>
    ///  Files moved from both volumes of an image are one change, and a move is brought back, undone, listed to save and
    ///  forgotten on both of its images.
    /// </summary>
    [TestMethod]
    public void AMoveStaysOneChange()
    {
        // A disk with a volume on each side.
        string sides = Path.Join(_folder, "sides.dsd");
        File.WriteAllBytes(sides, NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "acorn"), ".dsd"));
        string other = Path.Join(_folder, "other.dsk");
        File.WriteAllBytes(other, NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "dos33"), ".dsk"));
        foreach (int volume in new[] { 1, 2 })
        {
            string local = Path.Join(_folder, $"FILE{volume}");
            File.WriteAllText(local, "HELLO");
            JsonObject add = Of(sides);
            add["volume"] = volume;
            add["files"] = new JsonArray(local);
            ((int?)_images.Add(add)["copied"]).Should().Be(1);
        }

        _images.Save(Of(sides));
        JsonObject first = Of(sides);
        first["volume"] = 1;
        JsonObject second = Of(sides);
        second["volume"] = 2;
        JsonObject move = Of(other);
        move["sources"] = new JsonArray(first, second);
        move["move"] = true;
        move["convert"] = false;
        move["taken"] = "keepBoth";
        Names(_images.Add(move)["changed"]).Should().Equal("other.dsk", "sides.dsd");
        Files(_images).Should().Equal(2, 0, 0);
        Names(_images.Open(Of(sides))["together"]).Should().Equal("other.dsk");

        _images.Dispose();
        using MediaImages next = new();
        Files(next).Should().Equal(2, 0, 0);
        Names(next.Step(Of(other))["changed"]).Should().BeEquivalentTo("other.dsk", "sides.dsd");
        Files(next).Should().Equal(0, 1, 1);
        JsonObject redo = Of(sides);
        redo["undo"] = false;
        next.Step(redo);
        Files(next).Should().Equal(2, 0, 0);
        JsonObject discard = Of(other);
        discard["discard"] = true;
        Names(next.Close(discard)["changed"]).Should().BeEquivalentTo("other.dsk", "sides.dsd");
        Files(next).Should().Equal(0, 1, 1);

        int[] Files(MediaImages images)
        {
            JsonObject back = Of(sides);
            back["volume"] = 2;
            return [Listed(images, other).Count(), Listed(images, sides).Count(), images.List(back)["files"]?.AsArray().Count ?? -1];
        }
    }

    /// <summary>
    ///  A saved move that is undone, with more changes after, is still saved on both images or on none.
    /// </summary>
    [TestMethod]
    public void AnUndoneMoveIsSavedOnBoth()
    {
        (string disk, string other) = Moved(Disk());
        Names(_images.Save(Of(other))["changed"]).Should().BeEquivalentTo("games.dsk", "other.dsk");
        _images.Open(Of(disk))["together"].Should().BeNull();
        _images.Step(Of(other));
        string local = Path.Join(_folder, "NEW");
        File.WriteAllText(local, "NEW");
        JsonObject add = Of(other);
        add["files"] = new JsonArray(local);
        add["convert"] = false;
        _images.Add(add);

        // The disk that gets the file back has another file now, so neither is written before that is answered.
        byte[] others = [.. File.ReadAllBytes(disk)];
        others[0] ^= 1;
        File.WriteAllBytes(disk, others);
        byte[] before = File.ReadAllBytes(other);
        JsonNode? conflict = _images.Save(Of(other))["conflict"];
        ((string?)conflict?["path"]).Should().Be(disk);
        File.ReadAllBytes(other).Should().Equal(before);
        JsonObject save = Of(other);
        save["replace"] = new JsonObject { [disk] = (string?)conflict?["hash"] };
        Names(_images.Save(save)["changed"]).Should().BeEquivalentTo("games.dsk", "other.dsk");
        Listed(disk).Should().Equal("MAZE", "NOTES", "A/B");
    }

    /// <summary>
    ///  Closing an image without changes leaves those of another that went together with it.
    /// </summary>
    [TestMethod]
    public void ClosingAnUnchangedImageLeavesOthers()
    {
        string disk = Disk();
        Change(disk, "unlock", "NOTES");
        (_, string other) = Moved(disk);
        _images.Step(Of(other));
        _images.Close(Of(other));
        ((bool?)_images.Open(Of(disk))["changed"]).Should().BeTrue();
    }

    /// <summary>
    ///  When one image of a move cannot be written, the other is not either.
    /// </summary>
    [TestMethod]
    public void AMoveIsSavedWholeOrNotAtAll()
    {
        (string disk, string other) = Moved(Disk());
        byte[] before = File.ReadAllBytes(disk);
        File.SetAttributes(other, FileAttributes.ReadOnly);
        try
        {
            foreach (string each in new[] { disk, other })
            {
                Action save = () => _images.Save(Of(each));
                save.Should().Throw<IOException>();
            }

            File.ReadAllBytes(disk).Should().Equal(before);
        }
        finally
        {
            File.SetAttributes(other, FileAttributes.Normal);
        }

        Names(_images.Save(Of(disk))["changed"]).Should().BeEquivalentTo("games.dsk", "other.dsk");
        Directory.EnumerateFiles(_folder).Should().HaveCount(2);
    }

    /// <summary>
    ///  A move is brought back as one also when one of its files changed meanwhile, when nothing of it can be undone.
    /// </summary>
    [TestMethod]
    public void ARecoveredMoveIsNeverSplit()
    {
        (string disk, string other) = Moved(Disk());
        _images.Dispose();
        byte[] others = [.. File.ReadAllBytes(other)];
        others[0] ^= 1;
        File.WriteAllBytes(other, others);
        using MediaImages next = new();
        JsonObject opened = next.Open(Of(disk));
        Names(opened["together"]).Should().Equal("other.dsk");
        opened["undo"].Should().BeNull();
        next.Open(Of(other))["undo"].Should().BeNull();
        Names(next.Close(Of(disk))["changed"]).Should().BeEquivalentTo("games.dsk", "other.dsk");
        Listed(next, disk).Should().Equal("MAZE", "NOTES", "A/B");
        Listed(next, other).Should().BeEmpty();
    }

    /// <summary>
    ///  Whether files are converted is asked first, and then about the names that those have.
    /// </summary>
    [TestMethod]
    public void NamesAreAskedForAsTheyWillBe()
    {
        string other = Path.Join(_folder, "other.ssd");
        File.WriteAllBytes(other, NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "acorn"), ".ssd"));
        JsonObject source = Of(Disk());
        source["files"] = new JsonArray((JsonNode)new JsonObject { ["file"] = "NOTES" });
        JsonObject add = Of(other);
        add["sources"] = new JsonArray((JsonNode)source);
        ((string?)_images.Add(add)["converts"]).Should().Be("NOTES");
        add["convert"] = false;
        ((int?)_images.Add(add)["copied"]).Should().Be(1);
        Names(_images.Add(add)["taken"]).Should().ContainSingle();
    }

    /// <summary>
    ///  A new image does not take the place of an open one with changes.
    /// </summary>
    [TestMethod]
    public void ANewImageLeavesChanges()
    {
        string disk = Disk();
        Change(disk, "delete", "MAZE");
        JsonObject request = Of(disk);
        request["kind"] = "dos33";
        Action create = () => _images.Create(request);
        create.Should().Throw<IOException>().WithMessage("*not saved*");

        // Also changes that a server left, of an image that is not open.
        _images.Dispose();
        using MediaImages next = new();
        create = () => next.Create(request);
        create.Should().Throw<IOException>().WithMessage("*not saved*");
        next.Close(Of(disk));
        create.Should().NotThrow();
        Listed(next, disk).Should().BeEmpty();
    }

    /// <summary>
    ///  A file that something else wrote is replaced only when that is agreed to.
    /// </summary>
    [TestMethod]
    public void AnotherFileIsNotReplacedUnasked()
    {
        string disk = Disk();
        Change(disk, "delete", "MAZE");
        byte[] others = [.. MediaVolumeTests.Dos()];
        others[0] ^= 1;
        File.WriteAllBytes(disk, others);
        Listed(disk).Should().Equal("NOTES", "A/B");
        string? conflict = (string?)_images.Save(Of(disk))["conflict"]?["hash"];
        conflict.Should().NotBeNullOrEmpty();
        File.ReadAllBytes(disk).Should().Equal(others);
        JsonObject save = Of(disk);
        save["replace"] = new JsonObject { [disk] = conflict };
        Names(_images.Save(save)["changed"]).Should().Equal("games.dsk");
        File.ReadAllBytes(disk).Should().NotEqual(others);
    }

    /// <summary>
    ///  Changes that were not saved as the server stopped are there for the next one, for the images it opens.
    /// </summary>
    [TestMethod]
    public void ChangesOutliveTheServer()
    {
        string disk = Disk();
        string other = Path.Join(_folder, "other.dsk");
        File.Copy(disk, other);
        Change(disk, "delete", "MAZE");
        Change(other, "unlock", "NOTES");
        Change(other, "delete", "NOTES");
        Change(other, "delete", "A/B");
        _images.Step(Of(other));
        _images.Dispose();

        using (MediaImages next = new())
        {
            Listed(next, disk).Should().Equal("NOTES", "A/B");
            ((bool?)next.Open(Of(disk))["changed"]).Should().BeTrue();
        }

        using MediaImages last = new();
        Listed(last, other).Should().Equal("MAZE", "A/B");
        Listed(last, disk).Should().Equal("NOTES", "A/B");
        last.Step(Of(disk));
        Listed(last, disk).Should().Equal("MAZE", "NOTES", "A/B");
        last.Close(Of(other));
    }

    /// <summary>
    ///  Changes that are closed are gone.
    /// </summary>
    [TestMethod]
    public void ClosingForgetsChanges()
    {
        string disk = Disk();
        Change(disk, "delete", "MAZE");
        _images.Close(Of(disk));
        Listed(disk).Should().Equal("MAZE", "NOTES", "A/B");
        using MediaImages next = new();
        Listed(next, disk).Should().Equal("MAZE", "NOTES", "A/B");
    }

    /// <summary>
    ///  A read-only image opens, says so, and takes no change.
    /// </summary>
    [TestMethod]
    public void AReadOnlyImageTakesNoChange()
    {
        string disk = Disk();
        File.SetAttributes(disk, FileAttributes.ReadOnly);
        try
        {
            ((string?)_images.Open(Of(disk))["readOnly"]).Should().NotBeNullOrEmpty();
            Action change = () => Change(disk, "delete", "MAZE");
            change.Should().Throw<Exception>();
            Listed(disk).Should().HaveCount(3);
        }
        finally
        {
            File.SetAttributes(disk, FileAttributes.Normal);
        }
    }

    /// <summary>
    ///  New images are made of each kind listed, and open.
    /// </summary>
    [TestMethod]
    public void NewImagesAreMade()
    {
        JsonArray? kinds = MediaImages.Kinds()["kinds"]?.AsArray();
        kinds.Should().NotBeNull().And.HaveCount(NewImage.All.Count);
        string path = Path.Join(_folder, "blank.po");
        JsonObject request = Of(path);
        request["kind"] = "prodos";
        request["name"] = "WORK";
        _images.Create(request);
        JsonNode? volume = _images.Open(Of(path))["readings"]?[0]?["volumes"]?[0];
        ((string?)volume?["name"]).Should().Be("WORK");
        ((bool?)volume?["makesDirectories"]).Should().BeTrue();
        JsonNode? prodos = kinds?.First(kind => (string?)kind?["id"] == "prodos");
        ((int?)prodos?["kilobytes"]?["least"]).Should().Be(140);
        request["kilobytes"] = 800;
        _images.Create(request);
        new FileInfo(path).Length.Should().Be(800 * 1024);
        request["system"] = Path.Join(_folder, "none.po");
        Action lost = () => _images.Create(request);
        lost.Should().Throw<IOException>();
    }

    // A disk whose MAZE moved to another one.
    private (string From, string To) Moved(string disk)
    {
        string other = Path.Join(_folder, "other.dsk");
        File.WriteAllBytes(other, NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "dos33"), ".dsk"));
        JsonObject source = Of(disk);
        source["files"] = new JsonArray((JsonNode)new JsonObject { ["file"] = "MAZE" });
        JsonObject move = Of(other);
        move["sources"] = new JsonArray((JsonNode)source);
        move["move"] = true;
        _images.Add(move);
        return (disk, other);
    }

    private static JsonObject Of(string disk) => new() { ["path"] = disk };

    private static JsonObject Named(string disk, string action, params string[] files)
    {
        JsonObject request = Of(disk);
        request["action"] = action;
        request["files"] = new JsonArray([.. files.Select(file => (JsonNode)new JsonObject { ["file"] = file })]);
        return request;
    }

    private void Change(string disk, string action, params string[] files) => _images.Change(Named(disk, action, files));

    private JsonObject Edit(string disk, string file, string kind, string? contents)
    {
        JsonObject request = Of(disk);
        request["file"] = file;
        request[kind] = contents;
        return _images.Write(request);
    }

    private IEnumerable<string?> Listed(string disk) => Listed(_images, disk);

    private static IEnumerable<string?> Listed(MediaImages images, string disk) =>
        images.List(Of(disk))["files"]?.AsArray().Select(file => (string?)file?["path"]) ?? [];
}
