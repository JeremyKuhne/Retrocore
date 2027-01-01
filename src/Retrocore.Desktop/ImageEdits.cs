// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting;
using Retrocore.Media.Floppy;

namespace Retrocore.Desktop;

/// <summary>
///  The images the image explorer has changed, by their files, so an image open in several tabs is one.
/// </summary>
internal static class ImageEdits
{
    private static readonly ConcurrentDictionary<string, ImageEdit> s_edits =
        new(StringComparer.FromComparison(LaunchMedia.PathComparison));

    /// <summary>
    ///  Gets the images with changes that are not saved, by name.
    /// </summary>
    internal static IReadOnlyList<ImageEdit> Unsaved =>
        [.. s_edits.Values.Where(edit => edit.IsChanged).OrderBy(edit => edit.Name, StringComparer.CurrentCultureIgnoreCase)];

    /// <summary>
    ///  Finds an image that was changed, though the change may be undone or saved since.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>The image, or null when it was not.</returns>
    internal static ImageEdit? Find(string path) => s_edits.GetValueOrDefault(Key(path));

    /// <summary>
    ///  Gets whether an image can be changed and saved.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it can.</returns>
    internal static bool CanChange(MediaImage image)
    {
        if (image.Drive is not { } drive)
        {
            return image.Path is { } path && ImageEdit.WhyFixed(path, image.Bytes) is null;
        }

        try
        {
            return drive.WhyFixed() is null;
        }
        catch (IOException)
        {
            // Its machine is not the one that is on, though what was read of the disk still shows.
            return false;
        }
    }

    /// <summary>
    ///  Gets an image to change, as it is shown.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The image to change.</returns>
    /// <exception cref="IOException">Its file changed since it was read, or cannot be read.</exception>
    /// <exception cref="NotSupportedException">It is no file, or one that is only read.</exception>
    /// <exception cref="UnauthorizedAccessException">Its file cannot be read.</exception>
    internal static ImageEdit For(MediaImage image)
    {
        if (image.Drive is { } drive)
        {
            if (Find(drive.Key) is { } found && (found.IsChanged || (found.IsOf(drive) && found.Bytes.AsSpan().SequenceEqual(image.Bytes))))
            {
                return Same(found.Bytes, found);
            }

            return s_edits[drive.Key] = new(drive, image.Bytes);
        }

        if (image.Path is not { } path)
        {
            throw new NotSupportedException($"{image.Name} is no file.");
        }

        // Its bytes are those of all the disk's files, and no one file's.
        if (KryoFluxImage.IsTrack(path) && KryoFluxImage.IsKryoFlux(image.Bytes))
        {
            throw new NotSupportedException($"{image.Name} is a track of a disk that a KryoFlux read, which is only read.");
        }

        if (ImageEdit.WhyPacked(path) is { } packed) { throw new NotSupportedException(packed); }

        if (Find(path) is { IsChanged: true } edit) { return Same(edit.Bytes, edit); }
        byte[] now = ImageEdit.FileImage(path);
        return Same(now, Find(path) is { } kept && kept.IsOf(now) ? kept : s_edits[Key(path)] = new(path, image.Bytes));

        ImageEdit Same(byte[] bytes, ImageEdit edit) => bytes.AsSpan().SequenceEqual(image.Bytes)
            ? edit
            : throw new IOException(AppKeys.Say($"{image.Name} changed since it was read. Read it again (Ctrl+R) first."));
    }

    /// <summary>
    ///  Gets whether two paths are one image, though they lead to it through different links.
    /// </summary>
    /// <param name="path">A path.</param>
    /// <param name="other">The other.</param>
    /// <returns>Whether they are.</returns>
    internal static bool IsSame(string path, string other) => string.Equals(Key(path), Key(other), LaunchMedia.PathComparison);

    /// <summary>
    ///  Takes back an image's last change, with those to other images that were made as one with it.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>The images changed.</returns>
    /// <exception cref="IOException">One of the others was changed since.</exception>
    internal static IReadOnlyCollection<ImageEdit> Undo(ImageEdit edit) => ImageEdit.Step(edit, Find, undo: true);

    /// <summary>
    ///  Makes an image's change last taken back again, with those to other images that were made as one with it.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>The images changed.</returns>
    /// <exception cref="IOException">One of the others was changed since.</exception>
    internal static IReadOnlyCollection<ImageEdit> Redo(ImageEdit edit) => ImageEdit.Step(edit, Find, undo: false);

    /// <summary>
    ///  Brings back the images that a window left with changes, as one change to undo: a file moved between two of them
    ///  could else be left on neither. An image that has changes here already is left alone.
    /// </summary>
    /// <param name="images">The images.</param>
    /// <returns>Those left alone.</returns>
    internal static IReadOnlyList<UnsavedImage> Recover(IEnumerable<UnsavedImage> images)
    {
        List<UnsavedImage> changed = [];
        List<ImageEdit> together = [];
        List<ImageEdit> back = [];
        foreach (UnsavedImage image in images)
        {
            if (Find(image.Path) is { IsChanged: true })
            {
                changed.Add(image);
                continue;
            }

            back.Add(ImageEdit.Recovered(image, together));
        }

        // Only once all of them are read, so that a failure brings back none.
        foreach (ImageEdit edit in back) { s_edits[Key(edit.Path)] = edit; }

        return changed;
    }

    /// <summary>
    ///  Takes note that an image's file was written with another disk, so that changes to the one before are not undone or
    ///  made again on it.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="bytes">The file's bytes.</param>
    internal static void Replace(string path, byte[] bytes) => s_edits[Key(path)] = new(path, bytes);

    /// <summary>
    ///  Forgets every image, and the changes to it that are not saved.
    /// </summary>
    internal static void Clear() => s_edits.Clear();

    private static string Key(string path) => DriveDisk.IsKey(path) ? path : ImageWriter.Resolve(path);
}
