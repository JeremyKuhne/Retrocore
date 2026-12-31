// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Tests;

/// <summary>
///  Images that are compressed, alone in a gzip file or the only one in a .zip file: read by the image explorer and the
///  commands, and put in drives as copies.
/// </summary>
[TestClass]
[DoNotParallelize]
public class PackedImageTests
{
    private readonly string _root = Directory.CreateTempSubdirectory("retrocore-packed-").FullName;
    private string? _localBefore;

    /// <summary>
    ///  Makes the process's local data the test's, where the copies go.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _localBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.LocalDataVariable);
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Path.Join(_root, "Local"));
    }

    /// <summary>
    ///  Puts local data back and deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, _localBefore);
        Directory.Delete(_root, recursive: true);
    }

    /// <summary>
    ///  An image's kind is by the name without <c>.gz</c>, or by the name in the gzip file's header when that has none.
    /// </summary>
    [TestMethod]
    public void AGzipFileReadsAsItsImage()
    {
        byte[] disk = MediaVolumeTests.Dos();
        (byte[] bytes, string extension) = PackedImage.ReadFile(Gzip("games.DSK.gz", disk));
        bytes.Should().Equal(disk);
        extension.Should().Be(".DSK");

        // RFC 1952: a header with an extra field of three bytes and then the name, which .NET writes neither of.
        byte[] plain = File.ReadAllBytes(Gzip("plain.gz", disk));
        byte[] named = [0x1F, 0x8B, 8, 4 | 8, .. plain[4..10], 3, 0, 1, 2, 3, .. "old/GAMES.WOZ\0"u8, .. plain[10..]];
        string other = Write("my games.gz", named);
        PackedImage.NameIn(other).Should().Be("my games.WOZ");
        PackedImage.ExtensionOf(other).Should().Be(".WOZ");
        PackedImage.ReadFile(other).Bytes.Should().Equal(disk);
        ArchivedImages.List(other).Should().Equal("my games.WOZ");

        ArchivedImages.IsArchive("files.tar.gz").Should().BeFalse();
        StartFile.Refusal("files.tar.gz").Should().Contain("is an archive. Extract it");
        ArchivedImages.List(Gzip("track00.0.raw.gz", disk)).Should().BeEmpty("a track is no disk");
        ArchivedImages.List(Write("empty.gz", [])).Should().BeEmpty();
    }

    /// <summary>
    ///  One that is damaged or cut short is refused, and leaves no copy.
    /// </summary>
    [TestMethod]
    public void DamageIsRefused()
    {
        byte[] disk = new byte[143360];
        new Random(1).NextBytes(disk);
        byte[] good = File.ReadAllBytes(Gzip("good.dsk.gz", disk));
        byte[] wrong = [.. good];
        wrong[^6] ^= 1;
        string copies = Path.Join(_root, "copies");
        foreach (byte[] bad in (byte[][])[wrong, good[..^4], good[..50_000], [1, 2, 3], []])
        {
            string path = Write("bad.dsk.gz", bad);
            FluentActions.Invoking(() => PackedImage.ReadFile(path)).Should().Throw<InvalidDataException>();
            FluentActions.Invoking(() => ArchivedImages.Extract(path, "bad.dsk", copies)).Should().Throw<InvalidDataException>();
            FluentActions.Invoking(() => ArchivedImages.TakeOnly(path)).Should().Throw<ArgumentException>().WithMessage("bad.dsk.gz cannot be opened*");
        }

        Directory.EnumerateFiles(copies, "*", SearchOption.AllDirectories).Should().BeEmpty();
        using MemoryStream small = new();
        FluentActions.Invoking(() => PackedImage.Unpack(Gzip("big.dsk.gz", disk), small, disk.Length - 1)).Should().Throw<InvalidDataException>().WithMessage("*too large*");
    }

    /// <summary>
    ///  A .zip file with one image reads as it; one with several says so, and one with none reads as before.
    /// </summary>
    [TestMethod]
    public void AZipFileOfOneImageReadsAsIt()
    {
        byte[] disk = MediaVolumeTests.Dos();
        (byte[] bytes, string extension) = PackedImage.ReadFile(Zip("one.zip", ("readme.txt", [1]), ("in/games.dsk", disk), ("__MACOSX/in/._games.dsk", [1])));
        bytes.Should().Equal(disk);
        extension.Should().Be(".dsk");

        PackedImage.ReadFile(Zip("amiga.zip", ("games.ADF", disk))).Extension.Should().Be(".ADF", "no machine need start with it");

        PackedImage.ReadFile(Zip("both.zip", ("games.adf", [1]), ("games.dsk", disk))).Bytes.Should().Equal(disk);

        string two = Zip("two.zip", ("a.dsk", disk), ("b.dsk", disk));
        FluentActions.Invoking(() => PackedImage.ReadFile(two)).Should().Throw<InvalidDataException>().WithMessage("two.zip has 2 images*");
        FluentActions.Invoking(() => ArchivedImages.TakeOnly(two)).Should().Throw<ArgumentException>().WithMessage("two.zip has 2 images*");
        PackedImage.ReadFile(Zip("none.zip", ("readme.txt", [1]))).Extension.Should().Be(".zip");
        PackedImage.ReadFile(Zip("flux.zip", ("track00.0.raw", [1]), ("track01.0.raw", [1]))).Extension.Should().Be(".zip");
    }

    /// <summary>
    ///  The commands read a compressed image and convert it to one that is not. They change one in a gzip file, which stays
    ///  compressed, and none in a .zip file.
    /// </summary>
    [TestMethod]
    public void TheCommandsReadIt()
    {
        string disk = Gzip("games.dsk.gz", MediaVolumeTests.Dos());
        byte[] before = File.ReadAllBytes(disk);
        Run(0, "info", disk).Should().StartWith("DOS order\n  Volume 1: DOS 3.3");
        Run(0, "ls", Zip("games.zip", ("games.dsk", MediaVolumeTests.Dos()))).Should().Contain("MAZE");
        Run(0, "sectors", disk).Should().StartWith("DOS order, 560 sectors");
        Run(0, "convert", disk, Path.Join(_root, "games.po")).Should().NotBeEmpty();
        Run(0, "info", Path.Join(_root, "games.po")).Should().Contain("DOS 3.3");
        File.ReadAllBytes(disk).Should().Equal(before);
        Run(1, "rm", Path.Join(_root, "games.zip"), "MAZE").Should().Contain("Images inside zip files can't be changed.");
        MediaSearch.Find("MAZE", [_root]).Select(match => Path.GetFileName(match.Image)).Should().BeEquivalentTo("games.dsk.gz", "games.zip", "games.po");
        Run(0, "rm", disk, "MAZE");
        Run(0, "ls", disk).Should().NotContain("MAZE").And.Contain("NOTES");
        PackedImage.ReadFile(disk).Bytes.Length.Should().Be(MediaVolumeTests.Dos().Length);
    }

    /// <summary>
    ///  Both image explorers open it and change one in a gzip file whose name says what it is.
    /// </summary>
    [TestMethod]
    public void TheImageExplorersOpenIt()
    {
        string disk = Gzip("games.dsk.gz", MediaVolumeTests.Dos());
        using MediaImages images = new();
        JsonObject opened = images.Open(new() { ["path"] = disk });
        ((string?)opened["readings"]?[0]?["volumes"]?[0]?["fileSystem"]).Should().Be("DOS 3.3");
        opened["readOnly"].Should().BeNull();

        // It can still be changed after a change that is not saved.
        JsonObject maze = new() { ["file"] = "MAZE" };
        JsonObject delete = new()
        {
            ["path"] = disk,
            ["action"] = "delete",
            ["files"] = new JsonArray(maze)
        };

        images.Change(delete);
        images.Open(new() { ["path"] = disk })["readOnly"].Should().BeNull();
        string other = Zip("other.zip", ("games.dsk", MediaVolumeTests.Dos()));
        images.Open(new() { ["path"] = other })["readOnly"].Should().NotBeNull();
        MediaImage image = MediaImage.Open(disk);
        image.Volumes.Should().ContainSingle().Which.FileSystem.Should().Be("DOS 3.3");
        image.Extension.Should().Be(".dsk");
        MediaImage.IsImageName("games.dsk.gz").Should().BeTrue();
        MediaImage.IsImageName("games.tar.gz").Should().BeFalse();
        ImageEdits.CanChange(image).Should().BeTrue();
        ImageEdits.For(image).CheckWritable();

        MediaImage zipped = MediaImage.Open(Zip("games.zip", ("games.dsk", MediaVolumeTests.Dos())));
        ImageEdits.CanChange(zipped).Should().BeFalse();
        FluentActions.Invoking(() => ImageEdits.For(zipped)).Should().Throw<NotSupportedException>().WithMessage("*zip files can't be changed*");
        ImageEdit.WhyPacked(Gzip("plain.gz", MediaVolumeTests.Dos())).Should().Contain("doesn't say what kind");
        ImageEdit.WhyPacked(disk).Should().BeNull();
    }

    /// <summary>
    ///  A change to one in a gzip file is saved compressed, is known for what the file has, and is not saved over a file
    ///  that something else changed.
    /// </summary>
    [TestMethod]
    public void AChangedOneIsCompressedAgain()
    {
        byte[] first = MediaVolumeTests.Dos();
        string disk = Gzip("games.dsk.gz", first);
        ImageEdit edit = new(disk, first);
        byte[] changed = [.. first];
        changed[^1] ^= 0xFF;
        edit.Apply("Change", changed);
        edit.Save().Write.Outcome.Should().Be("written");
        edit.IsChanged.Should().BeFalse();
        File.ReadAllBytes(disk).AsSpan(0, 2).ToArray().Should().Equal(0x1F, 0x8B);
        ImageEdit.FileImage(disk).Should().Equal(changed);
        (edit.IsOf(changed), edit.IsOf(first)).Should().Be((true, false));

        edit.Undo();
        Gzip("games.dsk.gz", new byte[first.Length]);
        edit.Save().Write.Outcome.Should().Be("conflict");
        ImageEdit.FileImage(disk).Should().Equal(new byte[first.Length]);
        FluentActions.Invoking(() => new ImageEdit(disk, first)).Should().Throw<IOException>().WithMessage("*changed since it was read*");
    }

    /// <summary>
    ///  A drive and a launch take a copy of it, which has what is saved, and the file stays as it was.
    /// </summary>
    [TestMethod]
    public void ADriveSavesToACopy()
    {
        byte[] disk = MediaVolumeTests.Dos();
        string packed = Gzip("games.dsk.gz", disk);
        string other = Zip("other.zip", ("in/other.dsk", disk));
        byte[] before = File.ReadAllBytes(packed);
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, "games.dsk");
        LaunchMedia.ChangePaths(configuration, _ => packed);
        string asked = configuration.ToJsonString();
        using MachineHost host = new(configuration);
        configuration.ToJsonString().Should().Be(asked);
        DeviceState drive = host.DeviceStates().First(device => device.Media is not null);
        string copy = drive.Media?.Label ?? "";
        Path.GetFileName(copy).Should().Be("games.dsk");
        copy.Should().StartWith(Path.Join(_root, "Local", "Unzipped"));
        File.ReadAllBytes(copy).Should().Equal(disk);

        host.DeviceAction(drive.Id, "insert", new() { ["path"] = other });
        Label().Should().EndWith("other.dsk");
        File.WriteAllBytes(copy, new byte[disk.Length]);
        host.DeviceAction(drive.Id, "insert", new() { ["path"] = packed });
        Label().Should().Be(copy, "what was saved to it stays");
        File.ReadAllBytes(packed).Should().Equal(before);

        string two = Zip("two.zip", ("a.dsk", disk), ("b.dsk", disk));
        FluentActions.Invoking(() => host.DeviceAction(drive.Id, "insert", new()
        {
            ["path"] = two
        })).Should().Throw<ArgumentException>();

        Label().Should().Be(copy);

        // A cartridge is given with the hash of the file chosen, and put in with that of the one in it.
        string rom = Gzip("game.rom.gz", [1, 2, 3]);
        ThrowingSlot device = new(new ThrowingMedium());
        JsonObject chosen = new() { ["path"] = rom, ["sha256"] = MediaActions.CartridgeImage(rom).Hash };
        string? taken = MediaActions.UseCopy(device, "insert", chosen);
        ((string?)chosen["sha256"]).Should().Be(MediaActions.CartridgeHash([1, 2, 3])).And.Be(MediaActions.CartridgeImage(taken ?? "").Hash);

        string? Label() => host.DeviceStates().First(device => device.Id == drive.Id).Media?.Label;
    }

    /// <summary>
    ///  A list of a launch's images has the copies in their places, and what isn't compressed stays.
    /// </summary>
    [TestMethod]
    public void ALaunchTakesCopies()
    {
        string packed = Gzip("games.dsk.gz", MediaVolumeTests.Dos());
        JsonObject launch = new()
        {
            ["disks"] = new JsonArray(null, packed, "plain.dsk"),
            ["cassette"] = packed,
            ["programFiles"] = new JsonArray(packed)
        };

        JsonObject changed = LaunchMedia.Unpacked(launch);
        ((string?)changed["disks"]?[1]).Should().EndWith("games.dsk");
        ((string?)changed["disks"]?[2]).Should().Be("plain.dsk");
        changed["disks"]?[0].Should().BeNull();
        ((string?)changed["cassette"]).Should().EndWith("games.dsk");
        ((string?)changed["programFiles"]?[0]).Should().Be(packed);
        ((string?)launch["disks"]?[1]).Should().Be(packed);
        JsonObject plain = new() { ["disks"] = new JsonArray("plain.dsk", "gone.gz") };
        LaunchMedia.Unpacked(plain).Should().BeSameAs(plain);
        ((string?)LaunchMedia.Unpacked(new()
        {
            ["diskImage"] = "a/gone.hdv.gz"
        })["diskImage"]).Should().Be("a/gone.hdv", "its name still says what it was");

        string flux = Zip("flux.zip", ("track00.0.raw", [1]), ("track00.1.raw", [1]), ("other.dsk", [1]));
        ArchivedImages.TakeOnly(flux).Should().BeNull("a drive reads the tracks from the .zip file");
    }

    /// <summary>
    ///  Images are sorted from it into a library, and one that the library misses is found in it, by the unpacked image's
    ///  hash.
    /// </summary>
    [TestMethod]
    public void ALibraryTakesIt()
    {
        string data = Path.Join(_root, "Local");
        Directory.CreateDirectory(data);
        string root = Directory.CreateDirectory(Path.Join(_root, "Games")).FullName;
        File.WriteAllText(Path.Join(root, MediaLibrary.FileName), """{ "format": 1, "name": "Games", "archive": true }""");
        MediaLibrary library = MediaLibrary.Read(root, root, readOnly: false, []);
        string packed = Gzip("Maze (1983)(Example).dsk.gz", MediaVolumeTests.Dos());
        using (ImageSorter sorter = new(library, data))
        {
            SortedImages sorted = sorter.Sort([packed], [], CancellationToken.None);
            SortedTitle title = sorted.Titles.Should().ContainSingle().Which;
            (title.Name, title.Year).Should().Be(("Maze", 1983));
            sorter.Add(title);
        }

        string unnamed = Gzip("maze.dsk.gz", [.. MediaVolumeTests.Dos().Select(each => (byte)(each ^ 1))]);
        using (ImageSorter sorter = new(library, data))
        {
            sorter.Sort([unnamed], [], CancellationToken.None).Titles.Should().ContainSingle().Which.Name.Should().Be("maze");
        }

        string first = Gzip("QuestA.dsk.gz", [.. MediaVolumeTests.Dos().Select(each => (byte)(each ^ 2))]);
        string second = Gzip("QuestB.dsk.gz", [.. MediaVolumeTests.Dos().Select(each => (byte)(each ^ 3))]);
        using (ImageSorter sorter = new(library, data))
        {
            sorter.Sort([first, second], [], CancellationToken.None).Titles.Should().ContainSingle("they are two sides").Which.Images.Should().HaveCount(2);
        }

        string image = Directory.EnumerateFiles(root, "*.dsk", SearchOption.AllDirectories).Should().ContainSingle().Which;
        File.ReadAllBytes(image).Should().Equal(MediaVolumeTests.Dos());
        File.Delete(image);
        FoundMissing found = new MissingImages(library, data).Find([packed], CancellationToken.None);
        found.Copied.Should().ContainSingle();
        File.ReadAllBytes(image).Should().Equal(MediaVolumeTests.Dos());
        Directory.EnumerateFiles(Path.GetTempPath(), "retrocore-found-*").Should().BeEmpty();
    }

    /// <summary>
    ///  What a launch takes from an image's name or size it takes from the compressed one's, there or gone.
    /// </summary>
    [TestMethod]
    public void AMachineIsSetUpForTheImage()
    {
        AltairDebugTarget.ImpliedController([Gzip("mini.dsk.gz", new byte[76_800])])?.ToString().Should().Be(AltairDebugTarget.Minidisk);
        AltairDebugTarget.ImpliedController([Zip("mini.zip", ("mini.dsk", new byte[76_800]))]).Should().BeNull();
        AltairDebugTarget.ImpliedController(["cpm.nsi.gz"])?.ToString().Should().Be(AltairDebugTarget.NorthStar);
        MachineCatalog.StartsWithDoubleSidedDisk(new() { ["disks"] = new JsonArray("cpm.d71.gz") }).Should().BeTrue();

        // Its drive is left for the disk that the recovery journal kept of it.
        string packed = Gzip("games.dsk.gz", MediaVolumeTests.Dos());
        JsonObject launch = new() { ["machine"] = "coco", ["disks"] = new JsonArray(packed) };
        string copy = (string?)LaunchMedia.Unpacked(launch)["disks"]?[0] ?? "";
        OffMachine.WithoutGoneImages(LaunchMedia.Unpacked(launch), [copy], [])["disks"]?[0].Should().NotBeNull();
        File.Delete(packed);
        List<string> problems = [];
        OffMachine.WithoutGoneImages(LaunchMedia.Unpacked(launch), [copy], problems)["disks"]?[0].Should().BeNull();
        problems.Should().ContainSingle();
    }

    private static string Run(int code, params string[] args)
    {
        using StringWriter output = new() { NewLine = "\n" };
        MediaCommand.Run(args, output, output).Should().Be(code);
        return output.ToString();
    }

    private string Write(string name, byte[] bytes)
    {
        string path = Path.Join(_root, name);
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private string Gzip(string name, byte[] bytes)
    {
        using MemoryStream packed = new();
        using (GZipStream to = new(packed, CompressionLevel.Optimal, leaveOpen: true)) { to.Write(bytes); }
        return Write(name, packed.ToArray());
    }

    private string Zip(string name, params (string Name, byte[] Bytes)[] files)
    {
        string path = Path.Join(_root, name);
        using ZipArchive zip = ZipFile.Open(path, ZipArchiveMode.Create);
        foreach ((string file, byte[] bytes) in files)
        {
            using Stream entry = zip.CreateEntry(file).Open();
            entry.Write(bytes);
        }

        return path;
    }
}
