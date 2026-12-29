// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Enumeration;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Searches the files of disk images by name, and by what they hold.
/// </summary>
/// <remarks>
///  <para>
///   A name matches when it has the text sought in it, or fits it when that has a <c>*</c> or <c>?</c>. Contents are
///   searched as <see cref="FilePreview"/> shows them, a program in its listing, and the bytes of any other file as
///   characters, with their top bits left out; there a <c>*</c> or <c>?</c> is only itself. Case never counts.
///  </para>
///  <para>
///   A folder is searched with the folders in it, 32 deep. An image is searched the first way it reads that has a
///   volume. A file that is not an image or cannot be opened is passed over, and so are hidden ones in it and links to
///   other folders.
///  </para>
/// </remarks>
public static class MediaSearch
{
    // The largest images made are an Alto's T-300 pack, of 276 MB, and blank disks of 256 MB. A larger one isn't searched.
    private const long LongestImage = 288 * 1024 * 1024;

    private const int LongestLine = 120;

    /// <summary>
    ///  Finds files.
    /// </summary>
    /// <param name="text">The text sought.</param>
    /// <param name="places">Images and folders.</param>
    /// <param name="contents">Whether to search what files hold too.</param>
    /// <param name="cancellation">Stops the search.</param>
    /// <param name="changed">Gives an image to search in its file's stead, by its path, or null for the file.</param>
    /// <returns>The files, as they are found.</returns>
    /// <exception cref="OperationCanceledException">The search was stopped.</exception>
    public static IEnumerable<MediaMatch> Find(
        string text,
        IEnumerable<string> places,
        bool contents = false,
        CancellationToken cancellation = default,
        Func<string, byte[]?>? changed = null)
    {
        ArgumentException.ThrowIfNullOrEmpty(text);
        ArgumentNullException.ThrowIfNull(places);
        return places
            .SelectMany(place => Images(place, cancellation))
            .SelectMany(image => InImage(text, image, contents, changed, cancellation));
    }

    // A folder's files in order, so that a search shows its matches the same way each time.
    private static IEnumerable<string> Images(string place, CancellationToken cancellation)
    {
        if (!Directory.Exists(place)) { return [place]; }
        EnumerationOptions options = new()
        {
            RecurseSubdirectories = true,
            IgnoreInaccessible = true,
            MaxRecursionDepth = 32
        };

        FileSystemEnumerable<string> files = new(place, (ref FileSystemEntry entry) => entry.ToSpecifiedFullPath(), options)
        {
            ShouldIncludePredicate = (ref FileSystemEntry entry) =>
            {
                cancellation.ThrowIfCancellationRequested();
                return !entry.IsDirectory;
            },

            // A link to a folder can loop. OneDrive's folders are reparse points too, with no target, and are followed.
            ShouldRecursePredicate = (ref FileSystemEntry entry) =>
                (entry.Attributes & FileAttributes.ReparsePoint) == 0 || !MediaLibrary.IsLink(entry.ToFullPath())
        };

        // A KryoFlux disk's tracks are a file each, and any of them opens the disk.
        return KryoFluxImage.OnePerDisk(files.Order(StringComparer.OrdinalIgnoreCase));
    }

    private static IEnumerable<MediaMatch> InImage(
        string text,
        string image,
        bool contents,
        Func<string, byte[]?>? changed,
        CancellationToken cancellation)
    {
        cancellation.ThrowIfCancellationRequested();
        IReadOnlyList<IMediaVolume> volumes = Volumes(image, changed?.Invoke(image));
        for (int number = 1; number <= volumes.Count; number++)
        {
            IMediaVolume volume = volumes[number - 1];
            Stack<string> directories = new([""]);
            while (directories.TryPop(out string? directory))
            {
                IReadOnlyList<MediaFile> files = Attempt(() => volume.List(directory)) ?? [];
                foreach (MediaFile file in files)
                {
                    cancellation.ThrowIfCancellationRequested();
                    if (file.IsDirectory) { directories.Push(file.Path); }
                    if (Named(text, file.Name))
                    {
                        yield return new(image, number, volume.FileSystem, file);
                    }
                    else if (contents && !file.IsDirectory && Line(text, volume, file) is { } line)
                    {
                        yield return new(image, number, volume.FileSystem, file, line);
                    }
                }
            }
        }
    }

    private static IReadOnlyList<IMediaVolume> Volumes(string image, byte[]? bytes)
    {
        try
        {
            FileInfo file = new(image);
            if (bytes is null && (!file.Exists || file.Length > LongestImage)) { return []; }
            (byte[] read, string extension) = bytes is null ? PackedImage.ReadFile(image) : (bytes, PackedImage.ExtensionOf(image));
            return MediaRecognizer.Read(read, extension)
                .FirstOrDefault(reading => reading.Volumes.Count > 0)?.Volumes ?? [];
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException or UnauthorizedAccessException)
        {
            return [];
        }
    }

    private static bool Named(string text, string name) => text.AsSpan().ContainsAny('*', '?')
        ? FileSystemName.MatchesSimpleExpression(text, name, ignoreCase: true)
        : name.Contains(text, StringComparison.OrdinalIgnoreCase);

    // The first line of a file's text that has the text sought, or as much of it as shows, or null.
    private static string? Line(string text, IMediaVolume volume, MediaFile file)
    {
        if (Attempt(() => volume.Read(file.Path)) is not { } bytes) { return null; }
        FilePreview preview = FilePreview.Of(volume.FileSystem, file, bytes);
        if (preview.Kind == FilePreviewKind.Bytes)
        {
            string characters = string.Create(bytes.Length, bytes, static (span, bytes) =>
            {
                for (int index = 0; index < span.Length; index++)
                {
                    int value = bytes[index] & 0x7F;
                    span[index] = value is >= 0x20 and < 0x7F ? (char)value : '\n';
                }
            });

            return LineWith(text, characters);
        }

        return LineWith(text, preview.Text);
    }

    private static string? LineWith(string text, string within)
    {
        int at = within.IndexOf(text, StringComparison.OrdinalIgnoreCase);
        if (at < 0) { return null; }
        int start = at == 0 ? 0 : within.LastIndexOf('\n', at - 1) + 1;
        int end = within.IndexOf('\n', at);
        if (end < 0) { end = within.Length; }

        // Of a long line, as a program's messages can be, the part about the text.
        start = Math.Max(start, at - (LongestLine / 4));
        return within[start..Math.Min(end, Math.Max(start + LongestLine, at + text.Length))];
    }

    private static T? Attempt<T>(Func<T> read) where T : class
    {
        try
        {
            return read();
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or NotSupportedException)
        {
            return null;
        }
    }
}
