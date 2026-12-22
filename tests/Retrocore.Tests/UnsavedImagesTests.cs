// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The media window's changes that were not saved, kept for when it does not close as it should.
/// </summary>
[TestClass]
[DoNotParallelize]
public class UnsavedImagesTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-unsaved-").FullName;

    /// <summary>
    ///  Deletes the test's files, and what it kept.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        foreach (UnsavedImages left in UnsavedImages.Left()) { left.Discard(); }
        Directory.Delete(_folder, recursive: true);
    }

    /// <summary>
    ///  What a window kept last is found once it is gone, and only then, and by one window at a time.
    /// </summary>
    [TestMethod]
    public void AStoppedWindowsImagesAreFound()
    {
        ImageEdit first = Changed("a.dsk", [1, 2, 3], [1, 2, 4]);
        ImageEdit second = Changed("b.dsk", [5], [6]);
        UnsavedImages window = new();
        window.Keep([first.Unsaved]);
        first.Apply("More", [9, 9, 9]);
        window.Keep([first.Unsaved, second.Unsaved]);
        UnsavedImages.Left().Should().BeEmpty("the window is still open");
        window.Dispose();

        UnsavedImages left = UnsavedImages.Left().Should().ContainSingle().Subject;
        UnsavedImages.Left().Should().BeEmpty("another window has it");
        left.Images.Select(image => (Path.GetFileName(image.Path), image.Bytes[0])).Should().BeEquivalentTo([("a.dsk", (byte)9), ("b.dsk", (byte)6)]);

        // Not answered: it is there the next time, and so is what is left of it when only some came back.
        left.Dispose();
        left = UnsavedImages.Left().Should().ContainSingle().Subject;
        left.Keep([left.Images.Single(image => image.Path == second.Path)]);
        left.Dispose();
        left = UnsavedImages.Left().Should().ContainSingle().Subject;
        left.Images.Should().ContainSingle().Which.Bytes.Should().Equal(6);
        left.Discard();
        UnsavedImages.Left().Should().BeEmpty();
    }

    /// <summary>
    ///  A window that closes leaves nothing, and neither do changes that were saved.
    /// </summary>
    [TestMethod]
    public void WhatWasSavedIsNotFound()
    {
        ImageEdit edit = Changed("a.dsk", [1], [2]);
        UnsavedImages closed = new();
        closed.Keep([edit.Unsaved]);
        closed.Discard();
        closed.Keep([edit.Unsaved]);
        UnsavedImages.Left().Should().BeEmpty("a window that has closed keeps no more");

        // Stopped after the save, before what was kept was deleted.
        UnsavedImages stopped = new();
        stopped.Keep([edit.Unsaved]);
        edit.Save().Write.Outcome.Should().Be("written");
        stopped.Dispose();
        UnsavedImages.Left().Should().BeEmpty();
    }

    /// <summary>
    ///  An image comes back with its changes as one to undo, or, when its file is another now, with a save that asks.
    /// </summary>
    [TestMethod]
    public void AnImageComesBack()
    {
        UnsavedImage kept = Changed("a.dsk", [1, 2, 3], [1, 2, 4]).Unsaved;
        ImageEdit back = ImageEdit.Recovered(kept, []);
        back.IsChanged.Should().BeTrue();
        back.Bytes.Should().Equal(1, 2, 4);
        back.Undo();
        back.IsChanged.Should().BeFalse();
        back.Bytes.Should().Equal(1, 2, 3);
        back.Redo();
        back.Save().Write.Outcome.Should().Be("written");

        File.WriteAllBytes(kept.Path, [7, 7, 7]);
        ImageEdit other = ImageEdit.Recovered(kept, []);
        other.IsChanged.Should().BeTrue();
        other.LastDone.Should().BeNull();
        other.Save().Write.Outcome.Should().Be("conflict");
        File.ReadAllBytes(kept.Path).Should().Equal(7, 7, 7);

        File.Delete(kept.Path);
        ImageEdit gone = ImageEdit.Recovered(kept, []);
        gone.Bytes.Should().Equal(1, 2, 4);
        ImageWrite write = gone.Save().Write;
        write.Outcome.Should().Be("conflict");
        write.Revision.Should().BeNull();
    }

    /// <summary>
    ///  Images brought back together are one change, and one whose file cannot be read hides no other.
    /// </summary>
    [TestMethod]
    public void ImagesComeBackAsOneChange()
    {
        ImageEdit first = Changed("a.dsk", [1], [2]);
        ImageEdit second = Changed("b.dsk", [3], [4]);
        List<ImageEdit> together = [];
        ImageEdit[] back = [ImageEdit.Recovered(first.Unsaved, together), ImageEdit.Recovered(second.Unsaved, together)];
        together.Should().Equal(back);
        back.Select(edit => edit.LastDone?.Images).Should().AllBeEquivalentTo(together);

        // A folder in its place stands for a file that does not read.
        File.Delete(second.Path);
        Directory.CreateDirectory(second.Path);
        UnsavedImages stopped = new();
        stopped.Keep([first.Unsaved, second.Unsaved]);
        stopped.Dispose();
        UnsavedImages left = UnsavedImages.Left().Should().ContainSingle().Subject;
        left.Images.Should().HaveCount(2);
        ImageEdit.Recovered(left.Images.Last(), []).Bytes.Should().Equal(4);
        left.Discard();
    }

    /// <summary>
    ///  Images that cannot be kept leave those kept before, and nothing of their own.
    /// </summary>
    [TestMethod]
    public void AFailedKeepLeavesTheOneBefore()
    {
        ImageEdit edit = Changed("a.dsk", [1], [2]);
        UnsavedImages window = new();
        window.Keep([edit.Unsaved]);
        string folder = Directory.EnumerateDirectories(Path.Join(LocalData.Root, "Unsaved Images"))
            .Single(folder => File.Exists(Path.Join(folder, "1.image")));

        // A folder where the third image's file goes stops the write, after the second's is written.
        Directory.CreateDirectory(Path.Join(folder, "3.image"));
        UnsavedImage[] images = [Changed("b.dsk", [3], [4]).Unsaved, Changed("c.dsk", [5], [6]).Unsaved];
        ((Action)(() => window.Keep(images))).Should().Throw<Exception>().Which.Should().Match(thrown => thrown is IOException || thrown is UnauthorizedAccessException);
        Directory.EnumerateFiles(folder).Select(Path.GetFileName).Should().BeEquivalentTo(["images.json", "window.lock", "1.image"]);
        window.Dispose();
        UnsavedImages left = UnsavedImages.Left().Should().ContainSingle().Subject;
        left.Images.Should().ContainSingle().Which.Bytes.Should().Equal(2);
        left.Discard();
    }

    private ImageEdit Changed(string name, byte[] before, byte[] after)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, before);
        ImageEdit edit = new(path, before);
        edit.Apply("Change", after);
        return edit;
    }
}
