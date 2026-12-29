// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  An image to compare with others.
/// </summary>
/// <param name="Name">What to call it.</param>
/// <param name="Open">Opens it, which reads it.</param>
internal sealed record ComparedImage(string Name, Func<MediaLocation> Open)
{
    /// <summary>
    ///  Gets its file's path, or null for a disk in a drive.
    /// </summary>
    internal string? Path { get; init; }

    /// <summary>
    ///  Gets the volume it is open on, from 1, or null when none was chosen.
    /// </summary>
    internal int? Volume { get; private init; }

    /// <summary>
    ///  Makes one of a file.
    /// </summary>
    /// <param name="name">What to call it.</param>
    /// <param name="path">Its path.</param>
    /// <returns>The image.</returns>
    internal static ComparedImage Of(string name, string path) => new(name, () => MediaLocation.Of(path))
    {
        Path = path
    };

    /// <summary>
    ///  Makes one of an image that is open.
    /// </summary>
    /// <param name="place">Its place.</param>
    /// <returns>The image.</returns>
    internal static ComparedImage Of(ImageLocation place) => new(place.Title, () => place)
    {
        Path = place.Image.Path, Volume = place.Number
    };

    /// <summary>
    ///  Reads it.
    /// </summary>
    /// <param name="volume">
    ///  The volume to compare, from 1, where it has several and none was chosen, or null for its first.
    /// </param>
    /// <returns>Its place.</returns>
    /// <exception cref="InvalidDataException">It is no image.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal ImageLocation Read(int? volume = null) => Open().Current() switch
    {
        ImageLocation { Number: null, Image.Volumes.Count: not 0 and int count } on =>
            new ImageLocation(on.Image, volume is { } number && number <= count ? number : 1),
        ImageLocation on => on,
        _ => throw new InvalidDataException($"{Name} is no image.")
    };
}
