// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  An image in the image explorer: its list of volumes when it has several, or a directory on one.
/// </summary>
/// <param name="image">The image.</param>
/// <param name="volume">
///  The volume's number, from 1, or null for the list of them, or an image no files read from.
/// </param>
/// <param name="directory">The directory's path on the volume, empty for its root.</param>
internal sealed class ImageLocation(MediaImage image, int? volume, string directory = "") : MediaLocation
{
    /// <summary>
    ///  Gets the image.
    /// </summary>
    internal MediaImage Image => image;

    /// <summary>
    ///  Gets the volume's number, from 1, or null when this is the list of them, or an image no files read from.
    /// </summary>
    internal int? Number => volume;

    /// <summary>
    ///  Gets the directory's path on the volume, empty for its root.
    /// </summary>
    internal string Directory => directory;

    /// <summary>
    ///  Gets the volume, or null when this is the list of them, or an image no files read from.
    /// </summary>
    internal IMediaVolume? Volume => volume is { } number ? image.Volumes[number - 1] : null;

    /// <summary>
    ///  Gets whether it is files that can be changed: a volume's that Retrocore changes, on an image file or in a drive.
    /// </summary>
    internal bool CanChange => Volume is IEditableVolume && image.Key is not null;

    /// <inheritdoc/>
    internal override string Title => image.Name;

    /// <inheritdoc/>
    internal override string Path
    {
        get
        {
            string whole = image.Path ?? image.Name;
            string side = volume is { } number && image.Volumes.Count > 1 ? $" › Volume {number}" : "";
            return directory.Length == 0 ? $"{whole}{side}" : $"{whole}{side} › {directory.Replace("/", " › ", StringComparison.Ordinal)}";
        }
    }

    /// <inheritdoc/>
    internal override string Icon => image.Path is null ? "device-desktop" : "save";

    /// <inheritdoc/>
    internal override bool IsUnsaved => image.Key is { } path && ImageEdits.Find(path) is { IsChanged: true };

    /// <inheritdoc/>
    internal override string DetailHeading => volume is null ? "" : "Address";

    /// <inheritdoc/>
    internal override string? SearchPath => image.Path;

    /// <inheritdoc/>
    internal override (MediaLocation Location, string Name)? Parent
    {
        get
        {
            if (directory.Length != 0)
            {
                int slash = directory.LastIndexOf('/');
                return (new ImageLocation(image, volume, slash < 0 ? "" : directory[..slash]), directory[(slash + 1)..]);
            }

            if (volume is { } number && image.Volumes.Count > 1)
            {
                return (new ImageLocation(image, volume: null), VolumeName(number));
            }

            return image.Path is { } path && System.IO.Path.GetDirectoryName(path) is { } folder
                ? (new LocalLocation(folder), image.Name)
                : null;
        }
    }

    /// <summary>
    ///  Opens an image at its only volume, or at the list of them.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The place.</returns>
    /// <exception cref="InvalidDataException">
    ///  It has no volume Retrocore reads, and is no recording and no disk whose sectors do.
    /// </exception>
    internal static ImageLocation Of(MediaImage image)
    {
        // A recording's sound shows, whatever it is of, and a disk's sectors do though its files don't.
        if (image.Volumes.Count == 0 && !image.IsRecording)
        {
            try
            {
                _ = image.Sectors(volume: null);
            }
            catch (InvalidDataException exception)
            {
                string notes = string.Concat(image.Readings.SelectMany(reading => reading.Notes).Select(note => $" {note}"));
                throw new InvalidDataException($"{image.Name} holds no file system that Retrocore reads.{notes} {exception.Message}", exception);
            }
        }

        return new(image, image.Volumes.Count == 1 ? 1 : null);
    }

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        if (volume is not { } number)
        {
            if (image.Volumes.Count == 0)
            {
                if (image.IsRecording)
                {
                    return new([], "A recording", [$"No files read from {image.Name}. Tape shows its sound."]);
                }

                RawDisk disk = image.Sectors(volume: null);
                if (disk.Sectors.Count == 0)
                {
                    return new([], $"{disk.Format} · not formatted", [$"{image.Name} is not formatted. Format Disk… in the menu formats it."]);
                }

                string what = $"{image.Name} has no file system that Retrocore reads. Sectors shows what it holds.";
                return new([], $"{disk.Format} · {disk.Sectors.Count:N0} {disk.Unit}s", [what, .. image.Readings[0].Notes]);
            }

            MediaItem[] volumes =
            [
                .. image.Volumes.Select((each, index) => new MediaItem(MediaItemKind.Volume, VolumeName(index + 1), MediaImage.Describe(each))
                {
                    DetailOrder = index,
                    Open = () => new ImageLocation(image, index + 1)
                })
            ];

            return new(volumes, $"{volumes.Length} volumes", [.. image.Readings.SelectMany(reading => reading.Notes)]);
        }

        IMediaVolume on = image.Volumes[number - 1];
        string? startup = (on as IStartupVolume)?.Startup().File;
        MediaItem[] items =
        [
            .. on.List(directory).Select(file => MediaItem.Of(image, number, file) with
            {
                IsStartup = startup is not null && file.Path == startup
            })
        ];

        MediaReading reading = image.ReadingOf(number);
        string room = on.Space is { } space ? $" · {space.Free:N0} of {space.Total:N0} {space.Unit} free" : "";
        return new(items, $"{on.FileSystemVersion} · {Count(items)}{room}", [.. on.Problems, .. reading.Notes]);
    }

    /// <inheritdoc/>
    internal override MediaLocation Again() => On(image.Again());

    /// <inheritdoc/>
    internal override MediaLocation Current() =>
        image.Key is not { } path || ImageEdits.Find(path) is not { } edit || edit.Bytes.AsSpan().SequenceEqual(image.Bytes)
            ? this
            : Again();

    /// <summary>
    ///  Gets the same place on the image as it was read again.
    /// </summary>
    /// <param name="now">The image as it is now.</param>
    /// <returns>The place, or the nearest one over it that is there.</returns>
    /// <exception cref="InvalidDataException">The image has nothing to show now.</exception>
    internal ImageLocation On(MediaImage now)
    {
        if (volume is not { } number || number > now.Volumes.Count) { return Of(now); }

        // A directory that has gone leaves its volume's root.
        try
        {
            _ = now.Volumes[number - 1].List(directory);
            return new ImageLocation(now, number, directory);
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException)
        {
            return new ImageLocation(now, number);
        }
    }

    private static string VolumeName(int number) => $"Volume {number}";
}
