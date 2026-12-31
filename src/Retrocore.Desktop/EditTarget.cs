// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  What of an image a <see cref="FileEditor"/> edits.
/// </summary>
/// <param name="on">Where in the image explorer it is.</param>
/// <param name="name">What tells it from others of its kind there.</param>
internal abstract class EditTarget(ImageLocation on, string name)
{
    /// <summary>
    ///  Gets the place it is edited from.
    /// </summary>
    internal ImageLocation On => on;

    /// <summary>
    ///  Takes note that its image was read again, and has it as before.
    /// </summary>
    /// <param name="now">The place in the image as that is now.</param>
    internal void Renew(ImageLocation now) => on = now;

    /// <summary>
    ///  Gets the image's path.
    /// </summary>
    internal string ImagePath => on.Image.Key ?? throw new InvalidOperationException("The image is no file.");

    /// <summary>
    ///  Gets what tells it from others of its kind.
    /// </summary>
    private string Name => name;

    /// <summary>
    ///  Gets its name, for people.
    /// </summary>
    internal abstract string Title { get; }

    /// <summary>
    ///  Gets the image's volume it is on.
    /// </summary>
    private protected int Number => on.Number ?? 1;

    /// <summary>
    ///  Tells whether another is the same part of the same image.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsSame(EditTarget other) =>
        other.GetType() == GetType()
            && other.Name == Name
            && other.On.Number == on.Number
            && other.On.Image.Key is { } path
            && ImageEdits.IsSame(path, ImagePath);

    /// <summary>
    ///  Reads it from its image as that is now.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="IOException">The image has it no longer.</exception>
    /// <exception cref="InvalidDataException">It does not read.</exception>
    internal abstract byte[] Read(ImageEdit edit);

    /// <summary>
    ///  Checks that a change to it could be stored.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <param name="contents">Its bytes.</param>
    /// <exception cref="IOException">The image is locked.</exception>
    /// <exception cref="InvalidDataException">The image does not take changes.</exception>
    internal virtual void Check(ImageEdit edit, byte[] contents) { }

    /// <summary>
    ///  Puts it in its image, as one change.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <param name="contents">Its new bytes.</param>
    /// <returns>Its bytes as the image has them now.</returns>
    /// <exception cref="IOException">The image does not take it.</exception>
    /// <exception cref="InvalidDataException">The image is damaged.</exception>
    internal abstract byte[] Store(ImageEdit edit, byte[] contents);
}
