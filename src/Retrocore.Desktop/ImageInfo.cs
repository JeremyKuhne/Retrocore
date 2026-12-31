// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  What is known of the image in a pane of the image explorer, under its files: a header that sums it up, and when it is
///  open, what the disk says of itself and what its library says of it.
/// </summary>
internal sealed class ImageInfo : Border
{
    private const double NameWidth = 88;

    // The two groups are one over the other when there isn't this much room.
    private const double SideBySide = 560;

    private readonly Panel _chevron = MediaWindow.Chevron();
    private readonly InfoRows _disk = new(NameWidth);
    private readonly InfoRows _library = new(NameWidth);
    private readonly ScrollViewer _body;
    private readonly Grid _groups = new();
    private readonly StackPanel _libraryPart;
    private string _editIcon = "edit";

    /// <summary>
    ///  Creates it.
    /// </summary>
    /// <param name="summary">What its header says of the image.</param>
    internal ImageInfo(TextBlock summary)
    {
        StackPanel disk = Group("Disk", _disk);
        _libraryPart = Group("Library", _library, Edit);
        _groups.Margin = new Thickness(28, 2, 12, 10);
        _groups.Children.AddRange([disk, _libraryPart]);
        _body = new() { Content = _groups };

        Border heading = MediaWindow.Heading("Info", "Show or hide the info", _chevron, summary, tools: null, () => IsOpen = !IsOpen);
        DockPanel.SetDock(heading, Dock.Top);
        Child = new DockPanel { Children = { heading, _body } };
        BorderThickness = new Thickness(0, 1, 0, 0);
        this.Themed(BorderBrushProperty, Palette.Border);
        _disk.Failed += message => Failed?.Invoke(message);
        _library.Failed += message => Failed?.Invoke(message);
        SizeChanged += (_, e) => Lay(e.NewSize.Width >= SideBySide);
        Lay(isWide: true);
        Paint();
    }

    /// <summary>
    ///  Raised when the user opens or collapses it.
    /// </summary>
    internal event Action? Folded;

    /// <summary>
    ///  Raised with why a file's folder could not be shown.
    /// </summary>
    internal event Action<string>? Failed;

    /// <summary>
    ///  Gets the button that edits the details in the image's library, or adds it to one.
    /// </summary>
    internal FlatButton Edit { get; } = FlatButton.Icon("edit", "Edit…");

    /// <summary>
    ///  Gets the rows of what the disk says of itself, for the tour.
    /// </summary>
    internal IReadOnlyList<InfoRow> Disk => _disk.Shown;

    /// <summary>
    ///  Gets or sets whether it is open.
    /// </summary>
    internal bool IsOpen
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            Paint();
            Folded?.Invoke();
        }
    }

    /// <summary>
    ///  Sets the most room that it takes when it is open, past which it scrolls.
    /// </summary>
    internal double Most
    {
        set => _body.MaxHeight = value;
    }

    /// <summary>
    ///  Shows what is known of an image.
    /// </summary>
    /// <param name="disk">What it says of itself.</param>
    /// <param name="library">What its library says of it, and where its file is.</param>
    /// <param name="facts">What the button that edits it goes by.</param>
    internal void Show(IReadOnlyList<InfoRow> disk, IReadOnlyList<InfoRow> library, ImageFacts facts)
    {
        _disk.Show(disk);
        _library.Show(library);

        // One with no title has no details to edit yet, so it is offered to a library in their place.
        string icon = facts.Title is null ? Codicon.LibraryAdd : "edit";
        if (_editIcon != icon)
        {
            _editIcon = icon;
            Edit.Child = Codicon.Create(icon);
            AutomationProperties.SetName(Edit, facts.EditTip);
        }

        Edit.Tip = facts.EditTip;
        Edit.Blocked = facts.Blocked;
        if (Edit.Child is { } glyph) { glyph.Opacity = facts.Blocked is null ? 1 : 0.35; }
    }

    private static StackPanel Group(string name, InfoRows rows, FlatButton? tool = null)
    {
        TextBlock heading = new TextBlock
        {
            Text = name, FontSize = 12, FontWeight = FontWeight.SemiBold, VerticalAlignment = VerticalAlignment.Center
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        // As high with a button as without, so that the groups' rows line up beside each other.
        StackPanel line = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 4, Height = 24, Children = { heading }
        };

        if (tool is not null) { line.Children.Add(tool); }
        return new() { Children = { line, rows } };
    }

    private void Lay(bool isWide)
    {
        if (isWide == (_groups.ColumnDefinitions.Count == 2)) { return; }
        _groups.ColumnDefinitions = isWide ? ColumnDefinitions.Parse("*,*") : [];
        _groups.RowDefinitions = isWide ? [] : RowDefinitions.Parse("Auto,Auto");
        _groups.ColumnSpacing = isWide ? 24 : 0;
        Grid.SetColumn(_libraryPart, isWide ? 1 : 0);
        Grid.SetRow(_libraryPart, isWide ? 0 : 1);
    }

    private void Paint()
    {
        _body.IsVisible = IsOpen;
        _chevron.Children.Clear();
        _chevron.Children.Add(Codicon.Create(IsOpen ? "chevron-down" : "chevron-right"));
    }
}
