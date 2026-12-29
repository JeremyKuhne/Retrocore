// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;

namespace Retrocore.Desktop;

/// <summary>
///  The buttons over a pane of the image explorer, which act on the image in that pane. Both panes have the same ones
///  in the same places.
/// </summary>
internal sealed class ImageTools : StackPanel
{
    /// <summary>
    ///  Creates the buttons.
    /// </summary>
    /// <param name="arrow">The Codicon of the arrow to the other pane.</param>
    internal ImageTools(string arrow)
    {
        Copy = FlatButton.Icon(arrow, "Copy to the Other Image (F5)");
        Orientation = Orientation.Horizontal;
        Spacing = 2;
        Children.AddRange([Open, New, Close, Eject, Line(), Save, Undo, Redo, Line(), Add, Extract, Line(), Copy, Compare, More]);

        static Border Line() => new Border
        {
            Width = 1, Height = 16, Margin = new Thickness(4, 0)
        }.Themed(Border.BackgroundProperty, Palette.Border);
    }

    /// <summary>
    ///  Gets the button that opens another image in the pane.
    /// </summary>
    internal FlatButton Open { get; } = FlatButton.Icon("folder-opened", "Open Image… (Ctrl+O)");

    /// <summary>
    ///  Gets the button that makes an image and opens it in the pane.
    /// </summary>
    internal FlatButton New { get; } = FlatButton.Icon("new-file", "New Image… (Ctrl+N)");

    /// <summary>
    ///  Gets the button that takes the image out of the pane, which then shows its next tab, or takes another image.
    /// </summary>
    internal FlatButton Close { get; } = FlatButton.Icon("close", "Close");

    /// <summary>
    ///  Gets the button in the place of <see cref="Close"/> for a disk in one of the machine's drives, which ejects it.
    /// </summary>
    internal FlatButton Eject { get; } = FlatButton.Icon("eject", "Eject");

    /// <summary>
    ///  Gets the button that saves the image.
    /// </summary>
    internal FlatButton Save { get; } = FlatButton.Icon("save", "Save Image (Ctrl+S)");

    /// <summary>
    ///  Gets the button that takes back its last change.
    /// </summary>
    internal FlatButton Undo { get; } = FlatButton.Icon("discard", "Undo (Ctrl+Z)");

    /// <summary>
    ///  Gets the button that makes that change again.
    /// </summary>
    internal FlatButton Redo { get; } = FlatButton.Icon("redo", "Redo (Ctrl+Y)");

    /// <summary>
    ///  Gets the button that copies files of the system's to the image.
    /// </summary>
    internal FlatButton Add { get; } = FlatButton.Icon("add", "Add Files…");

    /// <summary>
    ///  Gets the button that copies the files selected to a folder.
    /// </summary>
    internal FlatButton Extract { get; } = FlatButton.Icon("extract", "Extract…");

    /// <summary>
    ///  Gets the arrow, which copies the files selected to the image in the other pane.
    /// </summary>
    internal FlatButton Copy { get; }

    /// <summary>
    ///  Gets the button that shows the image beside another, with what differs.
    /// </summary>
    internal FlatButton Compare { get; } = FlatButton.Icon("diff", "Compare With…");

    /// <summary>
    ///  Gets the button that opens the rows' menu.
    /// </summary>
    internal FlatButton More { get; } = FlatButton.Icon("ellipsis", "More");

    /// <summary>
    ///  Gets the button that shows what is known of the image, which is beside its name rather than among these.
    /// </summary>
    internal FlatButton Info { get; } = FlatButton.Icon("info", "Info");
}
