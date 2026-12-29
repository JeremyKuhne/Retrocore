// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests how the image explorer shows what differs between images, and how a release is given another machine.
/// </summary>
[TestClass]
public sealed class DesktopComparisonTests
{
    private readonly string _root = Directory.CreateTempSubdirectory("retrocore-compare-").FullName;

    /// <summary>
    ///  Deletes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    /// <summary>
    ///  Each file of either image has a row, which says how the second's differs, and the sectors of no file have another.
    /// </summary>
    [TestMethod]
    public void EveryFileHasARow()
    {
        IEditableVolume made = Open(NewImage.Create(Kind("dos33"), ".dsk"), ".dsk");
        foreach ((string name, int seed) in new[] { ("SAME", 1), ("BYTES", 2), ("LONGER", 3), ("GONE", 4), ("OLD", 5) })
        {
            made = Open(made.Write(name, Contents(600, seed)), ".dsk");
        }

        byte[] first = made.Write("SAME", made.Read("SAME"), overwrite: true);
        byte[] bytes = made.Read("BYTES");
        bytes[300] ^= 1;
        IEditableVolume other = Open(made.Write("BYTES", bytes, overwrite: true), ".dsk");
        other = Open(other.Write("LONGER", [.. made.Read("LONGER"), .. new byte[10]], overwrite: true), ".dsk");
        other = Open(other.Delete("GONE"), ".dsk");
        other = Open(other.Rename("OLD", "RENAMED"), ".dsk");
        byte[] second = other.Write("NEW", Contents(700, seed: 6));

        ImageComparison compared = ImageComparison.Of(Place("a.dsk", first), Place("b.dsk", second));
        Dictionary<string, CompareRow> rows = compared.Rows.Where(row => row.Name is null).ToDictionary(row => (row.First ?? row.Second)?.Path ?? "");
        rows.Keys.Should().BeEquivalentTo("SAME", "BYTES", "LONGER", "GONE", "OLD", "NEW");
        (rows["SAME"].Says, rows["SAME"].Differs).Should().Be(("same", false));
        rows["BYTES"].Says.Should().Be("1 byte differs");
        rows["LONGER"].Says.Should().EndWith("longer");
        rows["GONE"].Says.Should().Be("only on the left");
        (rows["OLD"].Says, rows["OLD"].Second?.Path).Should().Be(("another name", "RENAMED"));
        rows["NEW"].Says.Should().Be("only here");
        (compared.Files, compared.Same, compared.Badge).Should().Be((5, 1, "5 differ"));
        compared.Summary.Should().StartWith("5 files differ, 1 is the same");

        CompareBlock block = rows["BYTES"].Read().Single();
        block.Differing().Count.Should().Be(1);
        rows["NEW"].Read().Single().First.Should().BeEmpty();

        compared = ImageComparison.Of(Place("c.dsk", first), Place("d.dsk", first));
        (compared.Badge, compared.Summary).Should().Be(("same", "No files differ, 5 are the same"));
    }

    /// <summary>
    ///  Volumes with other names differ, and disks of two systems are not the same as their sectors can't be compared. An
    ///  image of which nothing was compared is farther than any other.
    /// </summary>
    [TestMethod]
    public void ImagesThatAreNotTheSameSaySo()
    {
        ImageLocation work = Place("a.po", NewImage.Create(Kind("prodos"), ".po", "WORK"));
        ImageComparison renamed = ImageComparison.Of(work, Place("b.po", NewImage.Create(Kind("prodos"), ".po", "PLAY")));
        (renamed.IsRenamed, renamed.Files).Should().Be((true, 0));
        renamed.Badge.Should().NotBe("same");
        renamed.Summary.Should().ContainEquivalentOf("the volumes' names differ");

        ImageComparison other = ImageComparison.Of(work, Place("c.dsk", NewImage.Create(Kind("dos33"), ".dsk")));
        other.IsPartial.Should().BeTrue();
        other.Badge.Should().NotBe("same");
        other.Distance.CompareTo(renamed.Distance).Should().BePositive();
    }

    /// <summary>
    ///  A sector that no file has is counted beside the files, and shows its bytes under its place.
    /// </summary>
    [TestMethod]
    public void SectorsOfNoFileAreARow()
    {
        IEditableVolume made = Open(NewImage.Create(Kind("dos33"), ".dsk"), ".dsk");
        byte[] first = made.Write("ONE", Contents(600, seed: 1));
        ISectorVolume sectors = (ISectorVolume)Open(first, ".dsk");
        SectorMap map = sectors.Map();
        int free = map.Sectors.Index().First(use => use.Item.Kind == SectorKind.Free).Index;
        ImageComparison compared = ImageComparison.Of(Place("a.dsk", first), Place("b.dsk", sectors.WriteSector(free, Contents(256, seed: 2))));
        (compared.Files, compared.Sectors, compared.Badge).Should().Be((0, 1, "1 sector"));
        compared.Summary.Should().Be("No files differ, 1 is the same, 1 sector outside them differs");
        CompareRow row = compared.Rows.Single(row => row.Differs);
        row.Name.Should().StartWith("1 sector");
        CompareBlock block = row.Read().Single();
        block.Heading.Should().Be(map.NameOf(free));
        block.Second.Should().Equal(Contents(256, seed: 2));
    }

    /// <summary>
    ///  A sector that did not read is no sector that is the same, though both images have it so.
    /// </summary>
    [TestMethod]
    public void ASectorThatDidNotReadIsNotTheSame()
    {
        byte[] damaged = NewImage.Create(Kind("dos33"), ".woz");

        // Takes out some of a track with no files, and the checksum of the whole.
        damaged.AsSpan(8, 4).Clear();
        damaged.AsSpan(1536 + 13 * 512 * 25 + 1000, 100).Clear();
        ImageComparison compared = ImageComparison.Of(Place("a.woz", damaged), Place("b.woz", damaged));
        (compared.IsPartial, compared.Badge).Should().Be((true, "partly compared"));
        compared.Note.Should().Contain("On the first: ").And.Contain("On the second: ");
        ImageComparison.Of(Place("c.woz", NewImage.Create(Kind("dos33"), ".woz")), Place("d.dsk", NewImage.Create(Kind("dos33"), ".dsk")))
            .IsPartial.Should().BeFalse();

        // Those of a 13-sector disk that were never written hold nothing.
        ImageLocation unwritten = Place("e.woz", NewImage.Create(Kind("dos32"), ".woz"));
        ImageComparison.Of(unwritten, unwritten).Badge.Should().Be("same");
    }

    /// <summary>
    ///  Images whose files don't read are compared by their sectors, when both have the same ones.
    /// </summary>
    [TestMethod]
    public void ImagesWithNoFilesAreComparedBySectors()
    {
        byte[] first = Contents(143360, seed: 1);
        byte[] second = [.. first];
        second[5000] ^= 1;
        second[90000] ^= 1;
        ImageComparison compared = ImageComparison.Of(Place("a.dsk", first), Place("b.dsk", second));
        (compared.Sectors, compared.Rows.Count, compared.Summary).Should().Be((2, 1, "2 sectors outside files differ"));
        compared.Note.Should().StartWith("Only the sectors are compared");
        ImageComparison.Of(Place("c.dsk", first), Place("d.dsk", first)).Summary.Should().Be("Nothing differs");

        // A copy-protected disk can have no sector that reads, or few, so two of them are not the same.
        ImageLocation blank = Place("g.woz", NewImage.Create(NewImage.Unformatted.First(kind => kind.Id == "blank-apple2"), ".woz"));
        FluentActions.Invoking(() => ImageComparison.Of(blank, blank)).Should().Throw<InvalidDataException>().WithMessage("No sectors*");

        ImageLocation small = Place("e.d64", Contents(174848, seed: 3));
        FluentActions.Invoking(() => ImageComparison.Of(Place("f.dsk", first), small)).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Bytes that only one image has differ, and the first line that differs is the one to show.
    /// </summary>
    [TestMethod]
    public void LinesStartWhereBytesDiffer()
    {
        CompareBlock same = new("One", new byte[20], new byte[20]);
        byte[] changed = new byte[40];
        changed[33] = 1;
        CompareBlock longer = new("Two", new byte[36], changed);
        same.Differing().Should().Be((0, -1));
        longer.Differing().Should().Be((5, 33));
        new CompareBlock(Heading: null, First: null, new byte[3]).Differing().Should().Be((3, 0));

        // A heading and two lines, and then a heading and the third of three lines.
        (List<CompareLine> lines, int first) = CompareLine.Of([same, longer], length: 16);
        (lines.Count, first).Should().Be((7, 6));
        (lines[3].Start, lines[6].Start).Should().Be((-1, 32));
        CompareLine.Of([same], length: 16).First.Should().Be(-1);
    }

    /// <summary>
    ///  An image with two volumes is compared on its first, or on the one open of the other image, and says that it is not
    ///  all that was compared. What is no image says so.
    /// </summary>
    [TestMethod]
    public void OneVolumeIsCompared()
    {
        string path = Path.Join(_root, "a.dsd");
        File.WriteAllBytes(path, NewImage.Create(Kind("acorn"), ".dsd"));
        ComparedImage image = ComparedImage.Of("A", path);
        (image.Volume, image.Read().Number, image.Read(volume: 2).Number, image.Read(volume: 3).Number).Should().Be((null, 1, 2, 1));

        ComparedImage open = ComparedImage.Of(new ImageLocation(image.Read().Image, 2));
        (open.Volume, open.Read().Number).Should().Be((2, 2));

        ImageComparison compared = ImageComparison.Of(open.Read(), image.Read(open.Volume));
        (compared.IsPartial, compared.Badge, compared.Note).Should().Be((true, "partly compared", "Only volume 2 of each is compared."));
        compared.Summary.Should().Be("Nothing that was compared differs");
        FluentActions.Invoking(() => ComparedImage.Of("Folder", _root).Read()).Should().Throw<InvalidDataException>().WithMessage("Folder is no image.");
    }

    /// <summary>
    ///  Another machine keeps the settings it has too, and drops the others. A start that says nothing is not kept.
    /// </summary>
    [TestMethod]
    public void AnotherMachineKeepsTheSettingsItHas()
    {
        Directory.CreateDirectory(Path.Join(_root, "In"));
        string image = Path.Join(_root, "In", "maze.dsk");
        File.WriteAllBytes(image, NewImage.Create(Kind("dos33"), ".dsk"));
        string games = Path.Join(_root, "Games");
        Directory.CreateDirectory(games);
        Directory.CreateDirectory(Path.Join(_root, "Local"));
        new LibraryFile("Games").Save(Path.Join(games, MediaLibrary.FileName));
        MediaLibrary library = MediaLibrary.Read(games, "Games", readOnly: false, []);
        LibraryEditor editor = new(library);
        editor.Add([image], new ImageOf("Maze"), Path.Join(_root, "Local"));
        string id = LibraryTitles.Text(LibraryTitles.Releases(editor.Read().Titles.Single()).Single(), "id") ?? "";
        StartupRelease release = StartupRelease.Read(library, id);

        JsonObject start = StartupView.Another(StartupRelease.PlainName);
        StartupRelease.ToKeep([start]).Should().BeEmpty();
        release.SetMachine(start, "apple2-iie");
        StartupRelease.ToKeep([start]).Should().ContainSingle();
        start["settings"] = new JsonObject { ["diskSpeed"] = "normal", ["video"] = "pal" };
        release.SetMachine(start, "apple2-iic");
        LibraryTitles.Text(start, "machine").Should().Be("apple2-iic");
        start["settings"]?.ToJsonString().Should().Be("""{"diskSpeed":"normal"}""");
        release.SetMachine(start, machine: null);
        start["machine"].Should().BeNull();
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.First(kind => kind.Id == id);

    private static byte[] Contents(int length, int seed)
    {
        byte[] bytes = new byte[length];
        new Random(seed).NextBytes(bytes);
        return bytes;
    }

    private static IEditableVolume Open(byte[] image, string extension) => (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];

    private ImageLocation Place(string name, byte[] image)
    {
        string path = Path.Join(_root, name);
        File.WriteAllBytes(path, image);
        return ComparedImage.Of(name, path).Read();
    }
}
