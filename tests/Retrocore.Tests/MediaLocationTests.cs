// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The media window's places, and the tabs that show them: local folders, images with their volumes and directories,
///  a search's files and a machine's drive.
/// </summary>
[TestClass]
public class MediaLocationTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-places-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A folder lists its folders, images and files, and an image in it opens and leads back to it.
    /// </summary>
    [TestMethod]
    public void FoldersLeadToImages()
    {
        Directory.CreateDirectory(Path.Join(_folder, "sub"));
        string disk = Write("work.po", MediaExplorerFixtures.ProDos(280));
        Write("notes.txt", "ONE\nTWO\n"u8.ToArray());
        MediaLocation folder = MediaLocation.Of(_folder);
        MediaListing listing = List(folder);
        listing.Items.Select(item => (item.Name, item.Kind, item.Type)).Should().Equal(
            ("notes.txt", MediaItemKind.File, "TXT"),
            ("sub", MediaItemKind.Folder, ""),
            ("work.po", MediaItemKind.Image, "PO"));

        listing.Summary.Should().Be("1 folder, 2 files");
        listing.Items[0].Preview(kind: null)?.Text.Should().Be("ONE\nTWO\n");
        listing.Items[2].Preview(kind: null)?.Text.Should().Contain("Volume 1: ProDOS \"WORK\"");
        listing.Items[2].Preview(FilePreviewKind.Bytes)?.Kind.Should().Be(FilePreviewKind.Bytes);

        listing.Items.Select(item => item.IsDocument()).Should().OnlyContain(document => !document);

        // A link to nothing lists, and so does the rest.
        if (!OperatingSystem.IsWindows())
        {
            File.CreateSymbolicLink(Path.Join(_folder, "nothing.dsk"), Path.Join(_folder, "gone.dsk"));
            FluentActions.Invoking(() => Open(List(folder), "nothing.dsk")).Should().Throw<IOException>();
        }

        // A document can end in an image's extension.
        Write("letter.do", "DEAR SIR\n"u8.ToArray());
        MediaItem letter = List(folder).Items.Single(item => item.Name == "letter.do");
        letter.Preview(kind: null)?.Text.Should().Be("DEAR SIR\n");
        letter.IsDocument().Should().BeTrue();

        MediaLocation image = Open(listing, "work.po");
        (image.Title, image.Path, image.SearchPath).Should().Be(("work.po", disk, disk));
        MediaLocation directory = Open(List(image), "DIR");
        directory.Path.Should().Be($"{disk} › DIR");
        MediaItem child = List(directory).Items.Single();
        (child.Name, child.Type, child.Size).Should().Be(("CHILD", "TXT", 5L));
        child.Preview(kind: null)?.Text.Should().Be("CHILD");

        listing.Items[0].Open.Should().BeNull("a file that is no image is only previewed");

        // Up, a step at a time, each naming what it came from.
        (directory.Parent?.Location.Path, directory.Parent?.Name).Should().Be((disk, "DIR"));
        (image.Parent?.Location.Path, image.Parent?.Name).Should().Be((_folder, "work.po"));
        (Open(listing, "sub").Parent?.Location.Path, Open(listing, "sub").Parent?.Name).Should().Be((_folder, "sub"));
    }

    /// <summary>
    ///  An image of several volumes lists them first, and each leads back to the list.
    /// </summary>
    [TestMethod]
    public void VolumesListFirst()
    {
        string disk = Write("two.dsd", TwoSides());
        MediaLocation image = MediaLocation.Of(disk);
        MediaListing volumes = List(image);
        volumes.Items.Select(item => (item.Name, item.Kind)).Should().Equal(
            ("Volume 1", MediaItemKind.Volume),
            ("Volume 2", MediaItemKind.Volume));

        volumes.Summary.Should().Be("2 volumes");
        MediaLocation second = Open(volumes, "Volume 2");
        second.Path.Should().Be($"{disk} › Volume 2");
        List(second).Items.Single().Name.Should().Be("$.OLD");
        (second.Parent?.Location.Path, second.Parent?.Name).Should().Be((disk, "Volume 2"));
        second.Again().Path.Should().Be(second.Path);
    }

    /// <summary>
    ///  Reading an image again gives what its file holds now, in the same directory while it is there.
    /// </summary>
    [TestMethod]
    public void ReadingAgainSeesChanges()
    {
        string disk = Write("work.po", MediaExplorerFixtures.ProDos(280));
        MediaLocation directory = Open(List(MediaLocation.Of(disk)), "DIR");
        directory.Again().Path.Should().Be(directory.Path);
        File.WriteAllBytes(disk, MediaVolumeTests.Dos());
        MediaLocation now = directory.Again();
        now.Path.Should().Be(disk);
        List(now).Items.Should().HaveCount(3);

        File.WriteAllBytes(disk, new byte[143360]);
        List(now.Again()).Problems.Should().ContainSingle(problem => problem.Contains("no file system", StringComparison.Ordinal));
        File.WriteAllBytes(disk, new byte[1000]);
        FluentActions.Invoking(now.Again).Should().Throw<InvalidDataException>().WithMessage("*holds no file system*");
    }

    /// <summary>
    ///  A search lists files from every image under a folder, each naming its image and the line found.
    /// </summary>
    [TestMethod]
    public void SearchesListTheirFiles()
    {
        Write("games.dsk", MediaVolumeTests.Dos());
        Write("work.po", MediaExplorerFixtures.ProDos(280));
        MediaListing names = List(new SearchLocation("maze", _folder, contents: false));
        MediaItem maze = names.Items.Single();
        (maze.Name, maze.File?.Name, names.Summary).Should().Be(("MAZE  ·  games.dsk", "MAZE", "1 file found"));
        maze.Preview(kind: null)?.Text.Should().StartWith("2000  ");
        List(new SearchLocation("child", _folder, contents: true)).Items.Should().ContainSingle()
            .Which.Name.Should().Be("DIR/CHILD  ·  work.po");

        using CancellationTokenSource stop = new();
        stop.Cancel();
        FluentActions.Invoking(() => new SearchLocation("maze", _folder, contents: false).List(stop.Token))
            .Should().Throw<OperationCanceledException>();
    }

    /// <summary>
    ///  A tab goes back and forward, sorts by a column up, down and not at all with folders first, and filters by name.
    /// </summary>
    [TestMethod]
    public void TabsRememberAndSort()
    {
        string disk = Write("work.po", MediaExplorerFixtures.ProDos(280));
        MediaLocation folder = MediaLocation.Of(_folder);
        MediaTab tab = new(folder);
        MediaLocation image = MediaLocation.Of(disk);
        tab.Go(image);
        tab.Back();
        (tab.Location, tab.CanGoBack, tab.CanGoForward).Should().Be((folder, false, true));
        tab.Select.Should().Equal(("work.po", null));
        tab.Forward();
        (tab.Location, tab.CanGoBack, tab.CanGoForward).Should().Be((image, true, false));

        tab.Listing = new(
            [
                new(MediaItemKind.File, "b", "TXT", 3),
                new(MediaItemKind.File, "A", "BIN", 9),
                new(MediaItemKind.Folder, "z"),
                new(MediaItemKind.File, "c", "ABC", 1)
            ],
            "",
            []);

        Names().Should().Be("z b A c");
        tab.SortBy(MediaSort.Name);
        Names().Should().Be("z A b c");
        tab.SortBy(MediaSort.Name);
        Names().Should().Be("z c b A");
        tab.SortBy(MediaSort.Size);
        Names().Should().Be("z c b A");
        tab.SortBy(MediaSort.Size);
        Names().Should().Be("z A b c");
        tab.SortBy(MediaSort.Size);
        Names().Should().Be("z b A c");
        tab.Filter = "a";
        Names().Should().Be("A");

        // Read again, the rows of the same files are selected, and Back leads to the image as it is now.
        tab.Go(Open(List(image), "DIR"));
        tab.Listing = List(tab.Location);
        tab.Selected = tab.Listing.Items;
        MediaLocation again = tab.Location.Again();
        tab.Refresh(again);
        tab.Listing.Should().BeNull();
        tab.Select.Should().Equal(("CHILD", "DIR/CHILD"));
        tab.Back();
        ((ImageLocation)tab.Location).Image.Should().BeSameAs(((ImageLocation)again).Image);

        string Names() => string.Join(' ', tab.Rows.Select(item => item.Name));
    }

    /// <summary>
    ///  A drive's disk reads as an image with what the machine wrote to it, as the disk was when it was taken.
    /// </summary>
    [TestMethod]
    public void DrivesReadAsImages()
    {
        DiskIIController controller = new();
        controller.SetFirmware(new(new byte[256], new byte[256]));
        Apple2FloppyDrive drive = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        MediaActions.ImageOf(drive).Should().BeNull("the drive is empty");

        drive.Insert(SectorDiskConverter.Convert(MediaVolumeTests.Dos(), proDosOrder: false), "games.dsk", "DSK");
        Func<DriveImage?>? make = MediaActions.ImageOf(drive);
        drive.Eject();
        (byte[] bytes, string extension, bool isWhole, _) = make?.Invoke() ?? throw new AssertFailedException("The disk makes no image.");
        extension.Should().Be("dsk");
        isWhole.Should().BeTrue();
        bytes.Should().Equal(MediaVolumeTests.Dos());

        // A drive's place has no path to search, and leads nowhere up.
        MediaLocation place = ImageLocation.Of(new MediaImage("Apple IIe: Drive 1", path: null, bytes, extension, () => throw new IOException()));
        (place.Title, place.SearchPath, place.Parent).Should().Be(("Apple IIe: Drive 1", null, null));
        List(place).Items.Should().HaveCount(3);
    }

    /// <summary>
    ///  The images opened last are kept with this PC's machines, the last first, each once, and no more than ten.
    /// </summary>
    [TestMethod]
    public void RecentImagesAreKept()
    {
        DesktopUser user = DesktopUser.In(_folder);
        DesktopMachines machines = user.Machines;
        for (int index = 0; index < 12; index++) { machines.AddRecentImage(Image(index)); }
        machines.AddRecentImage(Image(5));
        machines.Save(user.Machines).Should().BeTrue();
        user.Machines.RecentImages.Should().Equal(new[] { 5, 11, 10, 9, 8, 7, 6, 4, 3, 2 }.Select(Image));

        // A list that is not what it should be gives what of it is.
        File.WriteAllText(DesktopMachines.FileFor(user.Places), """{ "recentImages": [1, null, {}, "relative.dsk"] }""");
        user.Machines.RecentImages.Should().BeEmpty();

        string Image(int index) => Path.Join(_folder, $"{index}.dsk");
    }

    private static MediaListing List(MediaLocation location) => location.List(CancellationToken.None);

    private static MediaLocation Open(MediaListing listing, string name) =>
        listing.Items.Single(item => item.Name == name).Open?.Invoke() ?? throw new AssertFailedException($"{name} does not open.");

    // Two sides alike, whose tracks of ten 256-byte sectors alternate.
    private static byte[] TwoSides()
    {
        const int Track = 10 * 256;
        byte[] side = new byte[40 * Track];
        MediaExplorerFixtures.Ssd().AsSpan().CopyTo(side);
        return [.. side.Chunk(Track).SelectMany(track => (byte[])[.. track, .. track])];
    }

    private string Write(string name, byte[] contents)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, contents);
        return path;
    }
}
