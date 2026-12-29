// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Has an archive store its images compressed with gzip, or as they are, and changes those it has.
/// </summary>
/// <remarks>
///  <para>
///   An image's hashes are the same either way, and it is still where a machine file or another library's copy says that it
///   was, but for its name's <c>.gz</c>. The library says where each image is now before the older files are deleted, so one
///   that can't be deleted, or that is there after this was stopped, is only a spare copy.
///  </para>
/// </remarks>
/// <param name="library">The library.</param>
/// <param name="localData">Local data's folder, where the library's index is kept.</param>
internal sealed class LibraryCompression(MediaLibrary library, string localData)
{
    /// <summary>
    ///  Counts what <see cref="Store"/> would do. An image that gets no smaller is counted with those to change.
    /// </summary>
    /// <param name="compress">Whether the images are to be compressed.</param>
    /// <param name="isKept">Whether an image stays as it is, by its full path.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>The counts.</returns>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal LibraryCompressible Count(bool compress, Func<string, bool> isKept, CancellationToken cancellation)
    {
        int images = 0;
        int kept = 0;
        int large = 0;
        int inCloud = 0;
        SortedDictionary<string, int> formats = [with(StringComparer.Ordinal)];
        foreach ((string path, IndexedImage image) in new LibraryEditor(library).Own(LibraryIndex.Refresh(library, localData)))
        {
            cancellation.ThrowIfCancellationRequested();
            if (library.FullPathOf(path) is not { } full) { continue; }
            if (compress && PackedImage.CompressedFormat(full) is { } format)
            {
                formats[format] = formats.GetValueOrDefault(format) + 1;
            }
            else if (compress && image.Length > LibraryIndex.MostRead)
            {
                large++;
            }
            else if (Changed(full, compress) is not null)
            {
                if (image.InCloud) { inCloud++; }
                else if (isKept(full)) { kept++; }
                else { images++; }
            }
        }

        return new(images, kept, large, inCloud, formats);
    }

    /// <summary>
    ///  Changes how the library stores its images.
    /// </summary>
    /// <param name="compress">Whether compressed.</param>
    /// <param name="cancellation">Stops it before anything is changed.</param>
    /// <param name="keep">Says why an image stays as it is, by its full path, or null when it can be changed.</param>
    /// <returns>What was changed.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only, or is shared and can't have compressed images, or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal LibraryCompressed Store(bool compress, CancellationToken cancellation, Func<string, string?>? keep = null)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        if (compress && !library.Archive)
        {
            throw new InvalidOperationException(
                $"{library.Name} is shared, so machines write its images, which stay as they are. Only an archive's can be compressed.");
        }

        LibraryEditor editor = new(library);
        List<(string Was, string Now)> made = [];
        List<(string Image, string Why)> left = [];
        long before = 0;
        long after = 0;
        try
        {
            editor.Change(file =>
            {
                file.Compress = compress;
                foreach ((string path, IndexedImage image) in editor.Own(LibraryIndex.Refresh(library, localData)))
                {
                    cancellation.ThrowIfCancellationRequested();
                    if (image.InCloud || library.FullPathOf(path) is not { } full) { continue; }
                    if (Changed(full, compress) is not { } now) { continue; }
                    if (keep?.Invoke(full) is { } why)
                    {
                        left.Add((path, why));
                        continue;
                    }

                    try
                    {
                        Make(full, now);
                    }
                    catch (Exception exception) when (exception is IOException or InvalidDataException or UnauthorizedAccessException)
                    {
                        left.Add((path, exception.Message));
                        continue;
                    }

                    long length = new FileInfo(now).Length;
                    if (compress && length >= image.Length)
                    {
                        File.Delete(now);
                        continue;
                    }

                    made.Add((full, now));
                    before += image.Length;
                    after += length;
                }

                Dictionary<string, string> moved = [with(LibraryFile.PathComparer)];
                foreach ((string was, string now) in made)
                {
                    if (library.PathOf(was) is { } from && library.PathOf(now) is { } to) { moved[from] = to; }
                }

                foreach ((string from, string to) in moved)
                {
                    if (file.Items.Remove(from, out JsonObject? item)) { file.Items[to] = item; }
                }

                foreach ((_, _, JsonObject image) in LibraryTitles.All(file.Titles))
                {
                    string path = LibraryTitles.Text(image, "path") ?? "";
                    if (moved.TryGetValue(path, out string? to)) { image["path"] = to; }
                }

                return true;
            });
        }
        catch
        {
            foreach ((_, string now) in made) { LibraryCopier.TryDelete(now); }
            throw;
        }

        MediaLibraries.LookAgain();
        foreach ((string was, _) in made)
        {
            try
            {
                File.SetAttributes(was, File.GetAttributes(was) & ~FileAttributes.ReadOnly);
                File.Delete(was);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                left.Add((library.PathOf(was) ?? was, $"It is stored again, but this one can't be deleted: {exception.Message}"));
            }
        }

        return new(made.Count, before, after, left);
    }

    // The other form's path, or null for an image that is stored as it is to be, or stays as it is.
    private static string? Changed(string full, bool compress)
    {
        if (new FileInfo(full).LinkTarget is not null) { return null; }
        if (compress) { return PackedImage.CompressedPath(full); }
        return PackedImage.IsCompressed(full) ? PackedImage.PlainPath(full) : null;
    }

    // Makes the other file whole or not at all, and reads it back, as the first one is deleted.
    private static void Make(string from, string to)
    {
        if (Path.Exists(to)) { throw new IOException($"{Path.GetFileName(to)} is there already."); }
        string sha256 = ImageHashes.Of(from) ?? throw new IOException("It cannot be read.");
        string making = $"{to}.{Guid.NewGuid():N}.saving";
        try
        {
            PackedImage.CopyAs(from, making, to);
            File.Move(making, to);
        }
        finally
        {
            File.Delete(making);
        }

        if (ImageHashes.Of(to) != sha256)
        {
            File.Delete(to);
            throw new IOException("It changed while it was read.");
        }
    }
}
