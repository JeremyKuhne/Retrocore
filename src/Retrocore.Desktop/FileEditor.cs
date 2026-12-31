// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Input;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of a file of an image, in the preview's place, or of one of its sectors, beside or under the map.
/// </summary>
internal abstract class FileEditor : DockPanel
{
    /// <summary>
    ///  Opens a file, or another part of an image.
    /// </summary>
    /// <param name="target">What is edited.</param>
    /// <param name="contents">Its contents.</param>
    private protected FileEditor(EditTarget target, byte[] contents)
    {
        Target = target;
        Contents = contents;
    }

    /// <summary>
    ///  Raised as what is edited changes.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets what is edited.
    /// </summary>
    internal EditTarget Target { get; }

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
    ///  Gets or sets whether the changes are being put in the image, while nothing can be typed.
    /// </summary>
    internal abstract bool IsStoring { get; set; }

    /// <summary>
    ///  Gets what is said to be wrong with what was typed, or null.
    /// </summary>
    internal virtual string? Problem => null;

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
    internal void FocusContents() => Keyboard.Focus();

    /// <summary>
    ///  Gets what the keyboard types in.
    /// </summary>
    internal abstract InputElement Keyboard { get; }

    /// <summary>
    ///  Goes on where the preview was, as typing in it opened the editor in its place.
    /// </summary>
    /// <param name="shown">The preview.</param>
    /// <param name="start">Where its selection starts, or its caret is.</param>
    /// <param name="end">Where its selection ends.</param>
    /// <param name="top">The first line that it showed.</param>
    internal virtual void Follow(string shown, int start, int end, int top) { }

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
