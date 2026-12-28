// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The image explorer's changes that were not saved, kept for when it does not close as it should.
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

    /// <summary>
    ///  The newest change is kept although another window has the list open as it is written.
    /// </summary>
    /// <returns>When the change is kept and found.</returns>
    [TestMethod]
    public async Task AListThatIsBeingReadIsStillReplaced()
    {
        ImageEdit edit = Changed("a.dsk", [1], [2]);
        UnsavedImages window = new();
        window.Keep([edit.Unsaved]);
        string folder = Directory.EnumerateDirectories(Path.Join(LocalData.Root, "Unsaved Images"))
            .Single(folder => File.Exists(Path.Join(folder, "1.image")));

        string list = Path.Join(folder, "images.json");
        edit.Apply("More", [3]);
        UnsavedImage newest = edit.Unsaved;

        // Only Windows refuses to replace an open file. Elsewhere a folder in its place is refused, until it is gone.
        FileStream? reader = null;
        if (OperatingSystem.IsWindows())
        {
            reader = new(list, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
        }
        else
        {
            File.Delete(list);
            Directory.CreateDirectory(list);
        }

        Task keeping = Task.Run(() => window.Keep([newest]));
        try
        {
            // The new list is written whole beside the old one before it replaces it.
            SpinWait.SpinUntil(() => keeping.IsCompleted || Directory.EnumerateFiles(folder, "images.json.*.saving").Any(), 10_000)
                .Should().BeTrue();

            await Task.WhenAny(keeping, Task.Delay(100));
            keeping.IsCompleted.Should().BeFalse("the list cannot be replaced yet");
        }
        finally
        {
            if (reader is null) { Directory.Delete(list); }
            else { await reader.DisposeAsync(); }
        }

        await keeping;
        window.Dispose();
        UnsavedImages left = UnsavedImages.Left().Should().ContainSingle().Subject;
        left.Images.Should().ContainSingle().Which.Bytes.Should().Equal(3);
        left.Discard();
    }

    /// <summary>
    ///  A file moved to a machine's disk is kept in its image until it is in the drive.
    /// </summary>
    [TestMethod]
    public void AMoveToADriveIsKeptOnceItIsInTheDrive()
    {
        DiskStamp first = new(new(), 1);
        DiskStamp second = new(new(), 1);
        DiskStamp expected = first;
        DriveDisk drive = new("Machine", "drive1", "disk.dsk", "Machine: Drive 1", "dsk", first, () => null, Write);
        ImageEdit to = new(drive, [0]);
        ImageEdit from = Changed("from.dsk", [1, 2], [1, 3]);
        List<ImageEdit> together = [];
        to.Apply("Move", [2], together);
        from.Apply("Move", [1, 0], together);
        from.Apply("Change", [9, 0]);
        to.ToKeep().Should().BeNull("a drive's changes are not kept");
        from.ToKeep()?.Bytes.Should().Equal(1, 3);
        from.Undo();
        from.Undo();
        from.Undo();
        from.ToKeep().Should().BeNull();
        from.Redo();
        from.Redo();

        // The machine has the disk anew, and writes to it again before the answer to the question.
        expected = second;
        to.Save().Write.Outcome.Should().Be("conflict");
        expected = second with { Version = 2 };
        to.Save(new Overwrite(Sha256: null)).Write.Outcome.Should().Be("conflict", "it is not the disk asked about");
        to.Save(new Overwrite(Sha256: null)).Write.Outcome.Should().Be("written");
        to.IsChanged.Should().BeFalse();
        from.ToKeep()?.Bytes.Should().Equal(1, 0);

        // Undone past a save, the other image is kept as if the move, and what was done before it, were not undone.
        from.Save().Write.Outcome.Should().Be("written");
        from.Undo();
        to.Undo();
        from.ToKeep().Should().BeNull();
        from.Undo();
        from.ToKeep().Should().BeNull();
        from.Apply("Change", [7, 7]);
        from.ToKeep().Should().BeNull();
        to.Redo();
        from.ToKeep()?.Bytes.Should().Equal(7, 7);

        // It is known as it was read, too, for what still shows that.
        to.IsOf(drive).Should().BeTrue();

        DriveWrite Write(byte[] image, DiskStamp replace) => new(replace == expected, expected, Undo: null);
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
