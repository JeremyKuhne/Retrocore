// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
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
        copy.Problems.Should().ContainSingle().Which.Copied.Should().BeFalse();
        copy = Copy(NameTaken.Skip);
        copy.Copies.Should().BeEmpty();
        copy.Problems.Should().BeEmpty();
        Copy(NameTaken.KeepBoth).Copies.Should().Equal($"{path} (2)");
        Copy(NameTaken.KeepBoth).Copies.Should().Equal($"{path} (3)");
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

        using CancellationTokenSource stop = new();
        stop.Cancel();
        Action search = () => _ = MediaSearch.Find("tree", [disk], cancellation: stop.Token).ToList();
        search.Should().Throw<OperationCanceledException>();
    }
}
