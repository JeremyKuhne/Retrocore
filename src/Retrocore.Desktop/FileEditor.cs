// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of a file of an image, in the preview's place.
/// </summary>
internal abstract class FileEditor : DockPanel
{
    /// <summary>
    ///  Opens a file.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file, as its volume lists it.</param>
    /// <param name="contents">Its contents.</param>
    private protected FileEditor(ImageLocation on, MediaFile file, byte[] contents)
    {
        On = on;
        File = file;
        Contents = contents;
    }

    /// <summary>
    ///  Raised as what is edited changes.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets where the file is.
    /// </summary>
    internal ImageLocation On { get; }

    /// <summary>
    ///  Gets the image's path.
    /// </summary>
    internal string ImagePath => On.Image.Path ?? throw new InvalidOperationException("The image is no file.");

    /// <summary>
    ///  Gets the file, as its volume listed it.
    /// </summary>
    internal MediaFile File { get; }

    /// <summary>
    ///  Gets the contents the file had when it was read or last stored.
    /// </summary>
    internal byte[] Contents { get; private set; }

    /// <summary>
    ///  Gets what the file is edited as, for the title.
    /// </summary>
    internal abstract string Kind { get; }

    /// <summary>
    ///  Gets whether there are changes that the image does not have.
    /// </summary>
    internal abstract bool IsChanged { get; }

    /// <summary>
    ///  Gets whether a box that finds text is open, which Escape closes first.
    /// </summary>
    internal virtual bool IsSearching => false;

    /// <summary>
    ///  Gets or sets whether the changes are being put in the image, while nothing can be typed.
    /// </summary>
    internal abstract bool IsStoring { get; set; }

    /// <summary>
    ///  Gets what is said to be wrong with what was typed, or null.
    /// </summary>
    internal virtual string? Problem => null;

    /// <summary>
    ///  Gets whether a file is the one being edited.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsOf(ImageLocation on, MediaFile file) =>
        file.Path == File.Path && on.Number == On.Number && on.Image.Path is { } path && ImageEdits.IsSame(path, ImagePath);

    /// <summary>
    ///  Gives the file's contents with the changes, and says what is wrong with them.
    /// </summary>
    /// <returns>The contents, or null when they cannot be stored.</returns>
    internal abstract byte[]? Read();

    /// <summary>
    ///  Takes note that the image has what is shown.
    /// </summary>
    /// <param name="contents">The file's contents now, as its volume reads them.</param>
    internal virtual void Stored(byte[] contents)
    {
        Contents = contents;
        RaiseChanged();
    }

    /// <summary>
    ///  Gives what is edited the keyboard.
    /// </summary>
    internal abstract void FocusContents();

    /// <summary>
    ///  Goes to what is wrong with what was typed.
    /// </summary>
    internal virtual void GoToProblem() => FocusContents();

    /// <summary>
    ///  Stops what the editor does in the background, as it closes.
    /// </summary>
    internal virtual void Stop() { }

    /// <summary>
    ///  Raises <see cref="Changed"/>.
    /// </summary>
    private protected void RaiseChanged() => Changed?.Invoke(this, EventArgs.Empty);
}
