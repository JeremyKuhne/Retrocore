// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Media.Partitions;

namespace Retrocore.Tests;

// What the editor's Disk Images view does with a hard disk's partitions.
public partial class MediaImagesTests
{
    private const int Megabyte = 1024 * 1024 / PartitionedDisk.BlockSize;

    /// <summary>
    ///  A blank disk gets a table, and partitions that are changed one edit at a time, until none is left to undo.
    /// </summary>
    [TestMethod]
    public void PartitionsAreEdited()
    {
        string disk = Blank("blank.hda", 20);
        ((bool?)_images.Open(Of(disk))["partitions"]).Should().BeTrue();
        Each(_images.Partitions(Of(disk))["machines"], "id").Should().Equal("Macintosh", "AppleII", "AtariST", "IbmPcAt", "IbmPcXt", "Clone286", "Tandy1000");
        Names(Partition(disk, "create", ("machine", "AppleII"))["changed"]).Should().Equal("blank.hda");
        JsonObject shown = _images.Partitions(Of(disk));
        ((string?)shown["table"]).Should().Be("Apple partition map");
        shown["readOnly"].Should().BeNull();
        Each(shown["kinds"], "id").Should().Equal("hfs", "prodos");
        JsonNode free = Row(disk, 1);
        int start = (int?)free["start"] ?? 0;
        ((int?)free["most"]?["hfs"]).Should().Be((int?)free["blocks"]).And.Be((20 * Megabyte) - start);

        Partition(disk, "add", ("start", start), ("blocks", 4 * Megabyte), ("kind", "hfs"), ("name", "Work"));
        Partition(disk, "add", ("start", start + (4 * Megabyte)), ("kind", "prodos"));
        Each(_images.Partitions(Of(disk))["rows"], "name").Should().Equal("Apple", "Work", "PRODOS1");
        ((string?)Row(disk, 1)["holds"]).Should().StartWith("HFS, ").And.EndWith(" free");
        ((string?)Row(disk, 0)["holds"]).Should().Be("The partition table");
        ((string?)_images.Open(Of(disk))["undo"]).Should().Be("Add Partition");
        Volumes(disk).Should().Equal("Work", "PRODOS1");

        // Its free space is behind it once the other is gone, so it can have that, or start later.
        On(disk, 2, "delete");
        JsonNode work = Row(disk, 1);
        ((int?)work["most"]).Should().BeGreaterThan(4 * Megabyte);
        ((int?)work["least"]).Should().BeLessThan(4 * Megabyte);
        ((int?)work["places"]?[0]?["last"]).Should().Be(16 * Megabyte);
        On(disk, 1, "resize", ("blocks", 6 * Megabyte));
        On(disk, 1, "move", ("block", 10 * Megabyte));
        On(disk, 2, "rename", ("name", "Moved"));
        work = Row(disk, 2);
        ((int?)work["start"], (int?)work["blocks"], (string?)work["label"], (string?)work["name"])
            .Should().Be((10 * Megabyte, 6 * Megabyte, "Moved", "Work"));

        // Copied out, it is a disk of its own, which goes back into another partition.
        string alone = Path.Join(_folder, "alone.img");
        _images.PartitionOut(Of(disk, 2, ("target", alone)));
        Volumes(alone).Should().Equal("Work");
        Partition(disk, "add", ("start", (int?)Row(disk, 1)["start"]), ("blocks", 7 * Megabyte), ("kind", "prodos"), ("name", "OTHER"));
        On(disk, 1, "copyIn", ("file", alone));
        Volumes(disk).Should().BeEquivalentTo("Work", "Work");
        Partition(disk, "driver");
        Each(_images.Partitions(Of(disk))["rows"], "role").Should().ContainSingle(role => role == "driver");
        Partition(disk, "resizeDisk", ("blocks", 24 * Megabyte));
        ((int?)_images.Partitions(Of(disk))["blocks"]).Should().Be(24 * Megabyte);

        // The file is as it was until it is saved.
        File.ReadAllBytes(disk).Should().OnlyContain(value => value == 0);
        while (_images.Open(Of(disk))["undo"] is not null)
        {
            _images.Step(new() { ["path"] = disk, ["redo"] = false });
        }

        _images.Partitions(Of(disk))["machines"].Should().NotBeNull();
    }

    /// <summary>
    ///  A change to partitions that are others by now, or that the disk does not take, is refused and changes
    ///  nothing.
    /// </summary>
    [TestMethod]
    public void OtherPartitionsAreNotChanged()
    {
        string disk = Blank("atari.img", 20);
        Partition(disk, "create", ("machine", "AtariST"));
        Partition(disk, "add", ("start", (int?)Row(disk, 0)["start"]), ("blocks", 5 * Megabyte), ("kind", "fat"));
        ((bool?)_images.Partitions(Of(disk))["names"]).Should().BeFalse();
        string? before = (string?)_images.Open(Of(disk))["undo"];
        JsonObject stale = Of(disk, 0);
        stale["start"] = 12345;
        stale["action"] = "delete";
        Refused<InvalidDataException>(() => _images.Partition(stale), "*changed meanwhile*");
        Refused<InvalidDataException>(() => Partition(disk, "add", ("start", 1)), "*changed meanwhile*");
        Refused<ArgumentException>(() => Partition(disk, "shuffle"), "*no such change*");
        Refused<ArgumentException>(() => On(disk, 0, "resize"), "*No blocks*");
        Refused<IOException>(() => _images.PartitionOut(Of(disk, 0, ("target", disk))), "*one of its own partitions*");
        Refused<IOException>(() => Partition(disk, "create", ("machine", "AtariST")), "*already*");
        ((string?)_images.Open(Of(disk))["undo"]).Should().Be(before);

        string floppy = Disk();
        ((bool?)_images.Open(Of(floppy))["partitions"]).Should().BeFalse();
        Refused<InvalidDataException>(() => _images.Partitions(Of(floppy)), "*no partition table*");
        Refused<InvalidDataException>(() => Partition(floppy, "repair"), "*no partition table*");

        static void Refused<T>(Action act, string message) where T : Exception => act.Should().Throw<T>().WithMessage(message);
    }

    /// <summary>
    ///  A new hard disk has the partitions asked for.
    /// </summary>
    [TestMethod]
    public void NewHardDisksHavePartitions()
    {
        string disk = Path.Join(_folder, "new.img");
        JsonObject request = new()
        {
            ["path"] = disk,
            ["kind"] = "atarist-hd",
            ["kilobytes"] = 20 * 1024,
            ["partitions"] = "5M,8M,rest"
        };

        _images.Create(request);
        Volumes(disk).Should().HaveCount(3);
        ((int?)Row(disk, 0)["blocks"]).Should().Be(5 * Megabyte);
    }

    private string Blank(string name, int megabytes)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, new byte[megabytes * Megabyte * PartitionedDisk.BlockSize]);
        return path;
    }

    private JsonNode Row(string disk, int index) =>
        _images.Partitions(Of(disk))["rows"]?[index] ?? throw new AssertFailedException("There is no such row.");

    private static IEnumerable<string?> Each(JsonNode? rows, string name) =>
        rows?.AsArray().Select(row => (string?)row?[name]) ?? [];

    private IEnumerable<string?> Volumes(string disk) =>
        _images.Open(Of(disk))["readings"]?.AsArray().SelectMany(reading => reading?["volumes"]?.AsArray() ?? [])
            .Select(volume => (string?)volume?["name"]) ?? [];

    private JsonObject Of(string disk, int row, params (string Name, JsonNode? Value)[] more)
    {
        JsonNode partition = Row(disk, row);
        JsonObject request = Of(disk);
        request["number"] = (int?)partition["number"];
        request["start"] = (int?)partition["start"];
        foreach ((string name, JsonNode? value) in more) { request[name] = value; }
        return request;
    }

    private void On(string disk, int row, string action, params (string Name, JsonNode? Value)[] more) =>
        _images.Partition(Of(disk, row, [("action", action), .. more]));

    private JsonObject Partition(string disk, string action, params (string Name, JsonNode? Value)[] more)
    {
        JsonObject request = Tool(disk, action);
        foreach ((string name, JsonNode? value) in more) { request[name] = value; }
        return _images.Partition(request);
    }
}
