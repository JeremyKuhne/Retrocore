// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

// What the editor's Disk Images view does with whole disks and tapes.
public partial class MediaImagesTests
{
    /// <summary>
    ///  A volume's map, a file's sectors on it, the disk's sectors and what differs from another image are told in text,
    ///  with changes that are not saved.
    /// </summary>
    [TestMethod]
    public void ReportsOnADisk()
    {
        string disk = Disk();
        Text(disk, "map").Should().Contain("DOS 3.3");
        Text(disk, "map", ("file", "MAZE")).Should().NotBe(Text(disk, "map"));
        Text(disk, "sectors").Should().Contain("Tracks 0 to 34: sectors 0 to 15 of 256 bytes");
        string other = Path.Join(_folder, "other.dsk");
        File.Copy(disk, other);
        JsonObject same = new() { ["path"] = other, ["volume"] = 1 };
        string alike = Text(disk, "compare", ("other", same.DeepClone()));
        Change(other, "delete", "A/B");
        Text(disk, "compare", ("other", same)).Should().Contain("A/B").And.NotBe(alike);
        Action unknown = () => Text(disk, "poem");
        unknown.Should().Throw<ArgumentException>();
        Action volume = () => Text(disk, "map", ("volume", 2));
        volume.Should().Throw<ArgumentException>().WithMessage("games.dsk has no volume 2.");
    }

    /// <summary>
    ///  A sector's bytes read and are written as an edit of the image, whatever file they are of.
    /// </summary>
    [TestMethod]
    public void SectorsAreEdited()
    {
        string disk = Disk();
        JsonObject view = View(disk, "17/0", "sector");
        ((bool?)view["editable"]).Should().BeTrue();
        byte[] bytes = Convert.FromBase64String((string?)view["data"] ?? "");
        bytes.Should().HaveCount(256);
        bytes[6] = 123;
        Names(EditSector(disk, "17/0", bytes)["changed"]).Should().Equal("games.dsk");
        ((string?)View(disk, "17/0", "sector")["data"]).Should().Be(Convert.ToBase64String(bytes));
        ((string?)_images.Open(Of(disk))["undo"]).Should().Be("Edit track 17, sector 0");
        Names(EditSector(disk, "17/0", bytes)["changed"]).Should().BeEmpty("they are the same");
        // A volume directory of ProDOS written over leaves a disk that would be read in DOS's order, and the sector is still
        // the same one.
        string proDos = Path.Join(_folder, "work.dsk");
        NewImageKind kind = NewImage.Kinds.First(each => each.Id == "prodos");
        byte[] ordered = NewImage.Create(kind, ".po");
        File.WriteAllBytes(proDos, ordered);
        view = View(proDos, "0/11", "sector");
        string format = (string?)view["format"] ?? "";
        byte[] first = Convert.FromBase64String((string?)view["data"] ?? "");
        EditSector(proDos, "0/11", new byte[256], format);
        ((string?)View(proDos, "0/11", "sector")["format"]).Should().NotBe(format);
        JsonObject again = Of(proDos);
        again["file"] = "0/11";
        again["show"] = "sector";
        again["directory"] = format;
        ((string?)_images.View(again)["data"]).Should().Be(Convert.ToBase64String(new byte[256]));
        EditSector(proDos, "0/11", first, format);
        ((string?)_images.Open(Of(proDos))["readings"]?[0]?["volumes"]?[0]?["fileSystem"]).Should().Be("ProDOS");

        Action lost = () => View(disk, "99/0", "sector");
        lost.Should().Throw<ArgumentException>();
        Action more = () => EditSector(disk, "17/0", new byte[257]);
        more.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A fault is listed with its repair, which is made by both their texts, and undone.
    /// </summary>
    [TestMethod]
    public void AFaultIsRepaired()
    {
        string disk = Disk();
        Faults(disk).Should().BeEmpty();

        // Sector 0 of track 34, which no file has, is taken in the VTOC's map of free sectors.
        byte[] map = Convert.FromBase64String((string?)View(disk, "17/0", "sector")["data"] ?? "");
        map[0x38 + 34 * 4 + 1] &= 0xFE;
        EditSector(disk, "17/0", map);
        JsonNode? fault = Faults(disk).Should().ContainSingle().Which;
        JsonObject request = Tool(disk, "repair");
        request["fault"] = (string?)fault?["text"];
        request["repair"] = "Something else";
        Action wrong = () => _images.Tool(request);
        wrong.Should().Throw<ArgumentException>().WithMessage("The disk has no such fault now.");
        request["repair"] = (string?)fault?["repair"];
        Names(_images.Tool(request)["changed"]).Should().Equal("games.dsk");
        Faults(disk).Should().BeEmpty();
        ((string?)_images.Open(Of(disk))["undo"]).Should().Be((string?)fault?["repair"]);
    }

    /// <summary>
    ///  Deleted files are listed and recovered together, as one change.
    /// </summary>
    [TestMethod]
    public void DeletedFilesAreRecovered()
    {
        string disk = Disk();
        Change(disk, "unlock", "NOTES");
        byte[] whole = Convert.FromBase64String((string?)View(disk, "MAZE", "raw")["data"] ?? "");
        Change(disk, "delete", "MAZE", "NOTES");
        JsonArray? files = _images.Deleted(Of(disk))["files"]?.AsArray();
        files.Should().HaveCount(2);
        JsonObject request = Tool(disk, "recover");
        request["files"] = new JsonArray([.. files?.Select(file => (JsonNode)new JsonObject
        {
            ["place"] = file?["place"]?.DeepClone(),
            ["file"] = file?["path"]?.DeepClone()
        }) ?? []]);

        JsonObject done = _images.Tool(request);
        done["note"].Should().BeNull();
        Listed(disk).Should().BeEquivalentTo("MAZE", "NOTES", "A/B");
        ((string?)View(disk, "MAZE", "raw")["data"]).Should().Be(Convert.ToBase64String(whole));
        ((string?)_images.Open(Of(disk))["undo"]).Should().Be("Recover 2 Files");

        // They are there now, and no longer deleted.
        done = _images.Tool(request);
        Names(done["changed"]).Should().BeEmpty();
        ((string?)done["note"]).Should().NotBeEmpty();
    }

    /// <summary>
    ///  A disk is formatted as another kind of its size, and Undo brings its files back.
    /// </summary>
    [TestMethod]
    public void ADiskIsFormatted()
    {
        string disk = Disk();
        JsonArray? kinds = _images.FormatKinds(Of(disk))["kinds"]?.AsArray();
        (kinds?.Select(kind => (string?)kind?["id"])).Should().Contain(["dos33", "prodos"]);
        JsonObject request = Tool(disk, "format");
        request["kind"] = "prodos";
        request["name"] = "WORK";
        Names(_images.Tool(request)["changed"]).Should().Equal("games.dsk");
        JsonNode? volume = _images.Open(Of(disk))["readings"]?[0]?["volumes"]?[0];
        ((string?)volume?["name"]).Should().Be("WORK");
        _images.Step(new() { ["path"] = disk, ["undo"] = true });
        Listed(disk).Should().Equal("MAZE", "NOTES", "A/B");
        request["kind"] = "ti99-90k";
        Action other = () => _images.Tool(request);
        other.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  An image converts to another format with its unsaved changes, but not over itself or one with changes of its own.
    /// </summary>
    [TestMethod]
    public void AnImageIsConverted()
    {
        string disk = Disk();
        Change(disk, "delete", "A/B");
        JsonArray? formats = _images.Formats(Of(disk))["formats"]?.AsArray();
        (formats?.Select(format => (string?)format?["extension"])).Should().Contain(".woz");
        string target = Path.Join(_folder, "games.woz");
        JsonObject request = Of(disk);
        request["format"] = ".woz";
        request["target"] = target;
        _images.ConvertTo(request);
        Listed(target).Should().Equal("MAZE", "NOTES");
        (((bool?)_images.Open(Of(target))["changed"]) ?? false).Should().BeFalse();

        Change(target, "delete", "MAZE");
        Action over = () => _images.ConvertTo(request);
        over.Should().Throw<IOException>().WithMessage("games.woz has changes that are not saved.*");
        Listed(target).Should().Equal("NOTES");
        request["target"] = disk;
        over.Should().Throw<IOException>().WithMessage("*another file than its own.");
    }

    /// <summary>
    ///  A file goes along its tape by one place, and stays where the tape ends. A disk's files have no such order.
    /// </summary>
    [TestMethod]
    public void AFileMovesAlongItsTape()
    {
        string tape = Path.Join(_folder, "work.tap");
        NewImageKind kind = NewImage.Tapes.First(kind => kind.Id == "tape-c64");
        File.WriteAllBytes(tape, NewImage.Create(kind, ".tap"));
        foreach (string name in (string[])["first.txt", "second.txt"])
        {
            string file = Path.Join(_folder, name);
            File.WriteAllText(file, "HELLO\n");
            JsonObject add = Of(tape);
            add["files"] = new JsonArray(file);
            add["convert"] = true;
            _images.Add(add);
        }

        ((bool?)_images.Open(Of(tape))["readings"]?[0]?["volumes"]?[0]?["tape"]).Should().BeTrue();
        string?[] before = [.. Listed(tape)];
        before.Should().HaveCount(2);
        JsonObject request = Tool(tape, "later");
        request["file"] = before[0];
        Names(_images.Tool(request)["changed"]).Should().Equal("work.tap");
        Listed(tape).Should().Equal(before[1], before[0]);
        Names(_images.Tool(request)["changed"]).Should().BeEmpty("it is the last");
        request["action"] = "earlier";
        _images.Tool(request);
        Listed(tape).Should().Equal(before);

        JsonObject onDisk = Tool(Disk(), "later");
        onDisk["file"] = "MAZE";
        Action order = () => _images.Tool(onDisk);
        order.Should().Throw<NotSupportedException>();
    }

    private static JsonObject Tool(string disk, string action) => new() { ["path"] = disk, ["action"] = action };

    private JsonObject EditSector(string disk, string address, byte[] bytes, string format = "") => _images.Write(new()
    {
        ["path"] = disk,
        ["directory"] = format,
        ["file"] = address,
        ["show"] = "sector",
        ["data"] = Convert.ToBase64String(bytes)
    });

    private JsonNode?[] Faults(string disk) => [.. _images.Faults(Of(disk))["faults"]?.AsArray() ?? []];

    private string Text(string disk, string report, params (string Name, JsonNode Value)[] more)
    {
        JsonObject request = Of(disk);
        request["report"] = report;
        foreach ((string name, JsonNode value) in more) { request[name] = value; }
        return (string?)_images.Report(request)["text"] ?? "";
    }
}
