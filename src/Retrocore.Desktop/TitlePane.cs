// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

/// <summary>
///  What is shown beside the machine of the library's title that it was started from: its cheat sheet, its manuals and
///  pictures to open, and that its disk has changed.
/// </summary>
internal sealed class TitlePane : Border
{
    /// <summary>
    ///  How wide it is, before the zoom.
    /// </summary>
    internal const double PaneWidth = 308;

    private readonly TextBlock _title = new TextBlock
    {
        FontSize = 13, FontWeight = FontWeight.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    // Its bar is beside the text, not over the ends of the lines.
    private readonly ScrollViewer _scroll = new() { Padding = new Thickness(0, 0, 4, 0) };
    private readonly StackPanel _sheets = new() { Spacing = 14 };
    private readonly StackPanel _links = new() { Spacing = 2, Margin = new Thickness(-5, 8, 0, 0) };
    private readonly TextBlock _changed = Said("");
    private readonly TextBlock _heading = Said("");
    private readonly TextBlock _saveText = Said("Save Disk");
    private readonly Border _disk;
    private readonly FlatButton _screenshot = FlatButton.Text("Use as Screenshot", primary: false, "Keep the machine's picture with the title, in its library");
    private DeviceState? _drive;

    // The title, by its library's folder and its id.
    private (string Root, string Id) _shown;

    /// <summary>
    ///  Creates the pane, of no title.
    /// </summary>
    internal TitlePane()
    {
        FlatButton close = FlatButton.Icon("close", "Close");
        close.Click += (_, _) => CloseAsked?.Invoke(this, EventArgs.Empty);
        DockPanel.SetDock(close, Dock.Right);
        DockPanel top = new() { Margin = new Thickness(0, 0, 0, 10), Children = { close, _title } };
        _heading.Themed(TextBlock.ForegroundProperty, Palette.Text);
        _saveText.FontSize = 13;
        _saveText.Themed(TextBlock.ForegroundProperty, Palette.SecondaryButtonText);
        FlatButton save = new(
            new StackPanel
            {
                Orientation = Orientation.Horizontal, Spacing = 6, Children = { Codicon.Create("save"), _saveText }
            },
            "Save",
            Palette.SecondaryButton,
            Palette.SecondaryButtonHover)
        {
            Padding = new Thickness(10, 3), CornerRadius = new CornerRadius(2), HorizontalAlignment = HorizontalAlignment.Left
        };

        save.Click += (_, _) =>
        {
            if (_drive is { } drive) { SaveAsked?.Invoke(this, drive); }
        };

        _disk = new Border
        {
            Margin = new Thickness(0, 12, 0, 0),
            Padding = new Thickness(12),
            CornerRadius = new CornerRadius(3),
            BorderThickness = new Thickness(1),
            IsVisible = false,
            Child = new StackPanel { Spacing = 8, Children = { _heading, _changed, save } },
        }.Themed(BackgroundProperty, Palette.Widget).Themed(BorderBrushProperty, Palette.WidgetBorder);

        _screenshot.HorizontalAlignment = HorizontalAlignment.Left;
        _screenshot.Margin = new Thickness(0, 12, 0, 0);
        _screenshot.Click += (_, _) => ScreenshotAsked?.Invoke(this, EventArgs.Empty);
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(_disk, Dock.Bottom);
        DockPanel.SetDock(_screenshot, Dock.Bottom);
        _scroll.Content = new StackPanel { Children = { _sheets, _links } };
        BorderThickness = new Thickness(1, 0, 0, 0);
        Padding = new Thickness(16, 10, 12, 14);
        Child = new DockPanel
        {
            Children =
            {
                top,
                _disk,
                _screenshot,
                _scroll
            }
        };

        this.Themed(BackgroundProperty, Palette.SideBar).Themed(BorderBrushProperty, Palette.Border);
    }

    /// <summary>
    ///  Raised to close it.
    /// </summary>
    internal event EventHandler? CloseAsked;

    /// <summary>
    ///  Raised to open a manual or pictures.
    /// </summary>
    internal event EventHandler<IReadOnlyList<TitleExtra>>? ExtrasAsked;

    /// <summary>
    ///  Raised to keep the machine's picture with the title.
    /// </summary>
    internal event EventHandler? ScreenshotAsked;

    /// <summary>
    ///  Raised to save the disk that it says has changed.
    /// </summary>
    internal event EventHandler<DeviceState>? SaveAsked;

    /// <summary>
    ///  Shows a title.
    /// </summary>
    /// <param name="title">The title.</param>
    internal void Show(PlayedTitle title)
    {
        string name = title.Sheets.Count == 1 ? $"{title.Name} cheat sheet" : title.Name;
        if (_shown != (title.Library.Root, title.Id)) { _scroll.ScrollToHome(); }
        _shown = (title.Library.Root, title.Id);
        _title.Text = name;
        AutomationProperties.SetName(this, name);
        _sheets.Children.Clear();
        foreach ((string sheetName, string text) in title.Sheets)
        {
            StackPanel sheet = MarkdownView.Render(text);
            if (title.Sheets.Count > 1)
            {
                TextBlock heading = Said(sheetName);
                heading.FontWeight = FontWeight.SemiBold;
                sheet.Children.Insert(0, heading);
            }

            _sheets.Children.Add(sheet);
        }

        if (title.Sheets.Count == 0) { _sheets.Children.Add(Said("The library has no cheat sheet for it.")); }
        _links.Children.Clear();
        foreach (ExtraLink link in ExtraLink.Of(title.Linked))
        {
            FlatButton button = link.Button();
            button.HorizontalAlignment = HorizontalAlignment.Left;
            button.Click += (_, _) => ExtrasAsked?.Invoke(this, link.Extras);
            _links.Children.Add(button);
        }

        _screenshot.IsVisible = !LibraryFolders.IsReadOnly(title.Library.Root);
    }

    /// <summary>
    ///  Says that a disk or tape has changed, with a button that saves it.
    /// </summary>
    /// <param name="drive">Its drive, or null when none has.</param>
    /// <param name="running">Whether the machine runs, which a screenshot needs.</param>
    internal void Follow(DeviceState? drive, bool running)
    {
        _screenshot.IsEnabled = running;
        _screenshot.Opacity = running ? 1 : 0.5;
        _drive = drive;
        _disk.IsVisible = drive is not null;
        if (drive is null) { return; }
        string what = drive.Kind == DeviceKind.TapeDrive ? "tape" : "disk";
        _heading.Text = $"The {what} has changed";
        _saveText.Text = $"Save {(what == "tape" ? "Tape" : "Disk")}";
        string kept = drive.Recovery is
            {
            Behind: false
        } ? "What you saved on it is kept with this machine, even if you close it. " : "";

        _changed.Text = drive.Archive is null
            ? $"{kept}{_saveText.Text} writes it to {Path.GetFileName(drive.Media?.Label)}."
            : $"{kept}{_saveText.Text} puts it in the machine's own copy. The library's {what} never changes.";
    }

    private static TextBlock Said(string text) => new TextBlock
    {
        Text = text, FontSize = 13, LineHeight = 19, TextWrapping = TextWrapping.Wrap
    }.Themed(TextBlock.ForegroundProperty, Palette.Dim);
}
