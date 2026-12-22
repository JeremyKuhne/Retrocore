// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The images the media window has changed, by their files, so an image open in several tabs is one.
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
    ///  Gets an image to change, as it is shown.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The image to change.</returns>
    /// <exception cref="IOException">Its file changed since it was read, or cannot be read.</exception>
    /// <exception cref="NotSupportedException">It is the disk in a machine's drive.</exception>
    /// <exception cref="UnauthorizedAccessException">Its file cannot be read.</exception>
    internal static ImageEdit For(MediaImage image)
    {
        if (image.Path is not { } path)
        {
            throw new NotSupportedException("The disk in a machine's drive is not changed here yet. Save it as an image, and open that.");
        }

        if (Find(path) is { IsChanged: true } edit) { return Same(edit.Bytes, edit); }
        byte[] now = File.ReadAllBytes(path);
        return Same(now, Find(path) is { } kept && kept.IsOf(now) ? kept : s_edits[Key(path)] = new(path, now));

        ImageEdit Same(byte[] bytes, ImageEdit edit) => bytes.AsSpan().SequenceEqual(image.Bytes)
            ? edit
            : throw new IOException($"{image.Name} changed since it was read. Read it again (Ctrl+R) first.");
    }

    /// <summary>
    ///  Takes back an image's last change, with those to other images that were made as one with it.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>The images changed.</returns>
    /// <exception cref="IOException">One of the others has a later change, to be undone first.</exception>
    internal static IReadOnlyList<ImageEdit> Undo(ImageEdit edit)
    {
        // A file moved here would be on neither image if only this one's part were taken back.
        if (edit.LastDone?.Part is { } part
            && s_edits.Values.FirstOrDefault(other => other != edit && other.Has(part) && other.LastDone?.Part != part) is { } later)
        {
            throw new IOException($"{later.Name} changed since. Undo that first: {later.LastDone?.Name}.");
        }

        return Step(edit, each => each.LastDone, each => each.Undo());
    }

    /// <summary>
    ///  Makes an image's change last taken back again, with those to other images that were made as one with it.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>The images changed.</returns>
    internal static IReadOnlyList<ImageEdit> Redo(ImageEdit edit) => Step(edit, each => each.NextUndone, each => each.Redo());

    /// <summary>
    ///  Forgets every image, and the changes to it that are not saved.
    /// </summary>
    internal static void Clear() => s_edits.Clear();

    private static List<ImageEdit> Step(ImageEdit edit, Func<ImageEdit, ImageStep?> next, Action<ImageEdit> step)
    {
        List<ImageEdit> changed = [];
        if (next(edit) is not { } first) { return changed; }
        do { step(edit); } while (first.Part is not null && next(edit)?.Part == first.Part);
        changed.Add(edit);
        if (first.Part is null) { return changed; }
        foreach (ImageEdit other in s_edits.Values)
        {
            if (other == edit || next(other)?.Part != first.Part) { continue; }
            do { step(other); } while (next(other)?.Part == first.Part);
            changed.Add(other);
        }

        return changed;
    }

    private static string Key(string path) => ImageWriter.Resolve(path);
}
