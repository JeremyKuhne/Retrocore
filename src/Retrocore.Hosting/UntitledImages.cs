// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Text.Json.Nodes;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  The images of libraries that are in no title.
/// </summary>
internal static class UntitledImages
{
    // The platforms told from what images hold, by their hashes, or their paths and times without one, so that each is
    // read for it once.
    private static readonly ConcurrentDictionary<string, string?> s_platforms = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>
    ///  Finds a library's images that are in no title.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <param name="problems">Where to say what cannot be read.</param>
    /// <returns>
    ///  The images, as <see cref="MediaLibrary.Browse"/> gives them. A file that no machine takes, such as a text or a .zip
    ///  file, is not one, and a capture's first track stands for the others.
    /// </returns>
    internal static List<JsonObject> Of(MediaLibrary library, string localData, List<string> problems)
    {
        List<JsonObject> images = library.Browse(localData, problems);
        Dictionary<string, JsonObject> untitled = [with(LibraryFile.PathComparer)];
        List<string> titled = [];
        foreach (JsonObject image in images)
        {
            if (image.String("path") is not { } path || library.IsInner(path)) { continue; }
            if (image["titleId"] is null) { untitled[path] = image; } else { titled.Add(path); }
        }

        return [.. Among(titled, untitled.Keys).Select(path => untitled[path])];
    }

    /// <summary>
    ///  Gets which files that are in no title are images.
    /// </summary>
    /// <param name="titled">The library's files that are in a title.</param>
    /// <param name="others">Its other files.</param>
    /// <returns>The images among the others.</returns>
    internal static IEnumerable<string> Among(IReadOnlyCollection<string> titled, IEnumerable<string> others)
    {
        // Those with a title come first, so that the other tracks of a capture that has one are left out with it.
        HashSet<string> has = [with(LibraryFile.PathComparer), .. titled];
        return KryoFluxImage.OnePerDisk(titled.Concat(others.Order(StringComparer.Ordinal)))
            .Where(path => !has.Contains(path) && ArchivedImages.IsImage(path));
    }

    /// <summary>
    ///  Gets the platform an image is most likely for. It can read the image, so not on the UI thread.
    /// </summary>
    /// <param name="image">The image, as <see cref="Of"/> gives it.</param>
    /// <returns>The platform, or null when it could as well be another's or only the cloud has the image.</returns>
    internal static string? PlatformOf(JsonObject image)
    {
        if (image.String("file") is not { } file || image["inCloud"] is not null) { return null; }
        try
        {
            string key = $"{image.String("sha256") ?? $"{file}|{File.GetLastWriteTimeUtc(file).Ticks}"}{PackedImage.KindOf(file)}";
            if (s_platforms.TryGetValue(key, out string? known)) { return known; }
            return s_platforms[key] = ImageSorter.PlatformOf(file, image).Platform;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or NotSupportedException)
        {
            return null;
        }
    }
}
