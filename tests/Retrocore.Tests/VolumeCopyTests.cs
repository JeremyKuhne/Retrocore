// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Copying files out of a volume, and searching volumes' contents.
/// </summary>
[TestClass]
public class VolumeCopyTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-copy-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A name that is taken is refused, replaced, skipped or numbered, as asked.
    /// </summary>
    [TestMethod]
    public void TakenNames()
    {
        IMediaVolume volume = MediaRecognizer.Read(MediaVolumeTests.Dos(), "dsk")[0].Volumes[0];
        IReadOnlyList<MediaFile> maze = [volume.List().Single(file => file.Name == "MAZE")];
        string path = Path.Join(_folder, "MAZE#062000");
        File.WriteAllText(path, "MINE");

        VolumeCopy copy = Copy(NameTaken.Refuse);
        copy.Copies.Should().BeEmpty();
        copy.Problems.Should().ContainSingle().Which.Should().Match<VolumeCopyProblem>(problem => !problem.Copied && problem.Taken);
        copy = Copy(NameTaken.Skip);
        copy.Copies.Should().BeEmpty();
        copy.Problems.Should().BeEmpty();
        Copy(NameTaken.KeepBoth).Copies.Should().Equal(Path.Join(_folder, "MAZE (2)#062000"));
        Copy(NameTaken.KeepBoth).Copies.Should().Equal(Path.Join(_folder, "MAZE (3)#062000"));
        File.ReadAllText(path).Should().Be("MINE");
        Copy(NameTaken.Replace).Copies.Should().Equal(path);
        File.ReadAllBytes(path).Should().Equal(volume.Read("MAZE"));

        VolumeCopy Copy(NameTaken taken)
        {
            VolumeCopy made = new(volume, taken);
            made.Files(maze, _folder);
            return made;
        }
    }

    /// <summary>
    ///  What to do about a taken name can be asked, once for each file whose name is taken, and stops the copy when the
    ///  answer is to stop.
    /// </summary>
    [TestMethod]
    public void TakenNamesAreAskedAbout()
    {
        IMediaVolume volume = MediaRecognizer.Read(MediaVolumeTests.Dos(), "dsk")[0].Volumes[0];
        string path = Path.Join(_folder, "MAZE#062000");
        File.WriteAllText(path, "MINE");
        List<string> asked = [];
        VolumeCopy copy = new(volume, taken =>
        {
            asked.Add(taken);
            return NameTaken.KeepBoth;
        });

        copy.Files(volume.List(), _folder);
        asked.Should().Equal(path);
        copy.Copies.Should().HaveCount(3).And.Contain(Path.Join(_folder, "MAZE (2)#062000"));

        // A copy that goes on from another keeps the other's files, whatever is said about names from before.
        VolumeCopy first = new(volume, NameTaken.Replace);
        first.Files(volume.List(), _folder);
        VolumeCopy second = new(volume, _ => NameTaken.Replace, first);
        second.Files(volume.List(), _folder);
        second.Copies.Should().HaveCount(3).And.NotIntersectWith(first.Copies);
        File.WriteAllText(path, "MINE");

        VolumeCopy stopped = new(volume, _ => throw new OperationCanceledException());
        FluentActions.Invoking(() => stopped.Files(volume.List(), _folder)).Should().Throw<OperationCanceledException>();
        File.ReadAllText(path).Should().Be("MINE");
    }

    /// <summary>
    ///  A file does not take the name of another's <c>.inf</c> file.
    /// </summary>
    [TestMethod]
    public void InfFilesKeepTheirNames()
    {
        AcornDfsDisk disk = AcornDfsDisk.Create();
        disk.Add(new('$', "AXinf", 0, 0, [2]));
        disk.Add(new('$', "A", 0, 0, [1]));
        byte[] image = AcornDiskImage.Encode(disk.ToDisk(), doubleSided: false).Bytes;

        // DFS does not make such a name, but a disk can have it.
        image[image.AsSpan().IndexOf("AXinf"u8) + 1] = (byte)'.';
        VolumeCopy copy = new(MediaRecognizer.Read(image, "ssd")[0].Volumes[0], NameTaken.Replace);
        copy.Directory("", _folder);
        copy.Problems.Should().BeEmpty();
        copy.Copies.Should().HaveCount(2);
        Directory.GetFiles(_folder).Should().HaveCount(4);
        copy.Copies.SelectMany(File.ReadAllBytes).Order().Should().Equal(1, 2);
    }

    /// <summary>
    ///  A directory joins one that is there, and takes a number when a file has its name.
    /// </summary>
    [TestMethod]
    public void DirectoriesJoinOrTakeANumber()
    {
        IMediaVolume volume = MediaRecognizer.Read(MediaVolumeTests.Dos(), "dsk")[0].Volumes[0];

        // The disk has no directories: this one's files are the root's.
        MediaFile[] files = [new("GAMES", "", "DIR", IsDirectory: true)];
        string games = Path.Join(_folder, "GAMES");
        Copy(NameTaken.Refuse).Copies.Should().HaveCount(3).And.OnlyContain(path => Path.GetDirectoryName(path) == games);
        Copy(NameTaken.KeepBoth).Copies.Should().HaveCount(3).And.OnlyContain(path => Path.GetDirectoryName(path) == games && path.Contains("(2)"));
        Directory.Delete(games, recursive: true);
        File.WriteAllText(games, "MINE");
        Copy(NameTaken.KeepBoth).Copies.Should().HaveCount(3).And.OnlyContain(path => Path.GetDirectoryName(path) == $"{games} (2)");
        Copy(NameTaken.Skip).Problems.Should().BeEmpty();

        // Replacing would not help: a directory does not replace a file.
        Copy(NameTaken.Refuse).Problems.Should().ContainSingle().Which.Taken.Should().BeFalse();
        File.ReadAllText(games).Should().Be("MINE");

        VolumeCopy Copy(NameTaken taken)
        {
            VolumeCopy made = new(volume, taken);
            made.Files(files, _folder);
            return made;
        }
    }

    /// <summary>
    ///  A search stops when it is cancelled, and looks in a listing and in a binary file's characters.
    /// </summary>
    [TestMethod]
    public void SearchesContents()
    {
        byte[] image = DosDisk.Create(
            new byte[3 * 16 * 256],
            [DosFile.Binary("CODE", 0x2000, [0xA9, 0xD4, 0xD2, 0xC5, 0xC5, 0x00]), DosFile.Text("LOG", "ONE\nA TREE\nTWO\n")],
            16);

        string disk = Path.Join(_folder, "a.dsk");
        File.WriteAllBytes(disk, image);
        MediaMatch[] found = [.. MediaSearch.Find("tree", [_folder], contents: true)];
        found.Select(match => (match.File.Name, match.Line)).Should().Equal(("CODE", ")TREE"), ("LOG", "A TREE"));
        MediaSearch.Find("tree", [disk]).Should().BeEmpty();

        // An image given in its file's stead is the one searched.
        MediaSearch.Find("log", [_folder], changed: path => path == disk ? new byte[image.Length] : null).Should().BeEmpty();

        // A link back to the folder is not followed.
        if (!OperatingSystem.IsWindows()) { Directory.CreateSymbolicLink(Path.Join(_folder, "again"), _folder); }
        MediaSearch.Find("log", [_folder]).Should().ContainSingle().Which.Image.Should().Be(disk);

        using CancellationTokenSource stop = new();
        stop.Cancel();
        Action search = () => _ = MediaSearch.Find("tree", [disk], cancellation: stop.Token).ToList();
        search.Should().Throw<OperationCanceledException>();
        search = () => _ = MediaSearch.Find("tree", [_folder], cancellation: stop.Token).ToList();
        search.Should().Throw<OperationCanceledException>();
    }
}
