// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Asks, over the media library, what a pack of a library is to have in it, and shows how far making it is.
/// </summary>
internal sealed class MakePackView : Grid
{
    private const double BoxWidth = 520;
    private const double LabelWidth = 90;

    private readonly PackContents _contents;
    private readonly StackPanel _choices = new() { Spacing = 10 };
    private readonly RadioButton _whole;
    private readonly RadioButton _details;
    private readonly TextBox _name;
    private readonly TextBox _version;
    private readonly TextBlock _said = Label(12, Palette.Dim);
    private readonly ProgressBar _progress = new()
    {
        Height = 4, MinHeight = 4, IsVisible = false, Margin = new Thickness(0, 12, 0, 0)
    };
    private readonly FlatButton _save = FlatButton.Text("Save Pack…", primary: true, "Choose where to save it (Enter)");
    private readonly FlatButton _cancel = FlatButton.Text("Cancel", primary: false, "Cancel (Escape)");

    /// <summary>
    ///  Makes the view.
    /// </summary>
    /// <param name="layer">The window's overlay layer, which it goes on.</param>
    /// <param name="library">The library's name.</param>
    /// <param name="contents">What a pack of it would have.</param>
    internal MakePackView(Panel layer, string library, PackContents contents)
    {
        _contents = contents;
        TextBlock heading = Label(15, Palette.Text);
        heading.Text = $"Make a Pack from {library}";
        heading.FontWeight = FontWeight.SemiBold;
        heading.Margin = new Thickness(0, 0, 0, 12);
        string titles = Count(contents.Titles, "title");
        int all = contents.Images + contents.Missing;
        string images = contents.Missing == 0 ? Count(all, "image") : $"{contents.Images:N0} of {Count(all, "image")}";
        _whole = Choice("With images", $"{titles}, {images}, {Size(contents.Length)} before it is compressed");
        _details = Choice("Details only", "Titles and each image's hash. Whoever gets it supplies the images.");
        (contents.Images == 0 ? _details : _whole).IsChecked = true;
        _whole.IsEnabled = contents.Images != 0;
        _name = Box(library);
        _version = Box(contents.Version ?? "");
        _version.PlaceholderText = "1.0";
        _choices.Children.AddRange([_whole, _details, Row("Name", _name), Row("Version", _version)]);
        _said.TextWrapping = TextWrapping.Wrap;
        _said.Margin = new Thickness(0, 12);
        _name.TextChanged += (_, _) => Check();
        _save.Click += (_, _) => Save();
        _cancel.Click += (_, _) => Cancel();
        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 8, Children =
            {
                _save, _cancel
            }
        };

        DockPanel body = new();
        DockPanel.SetDock(heading, Dock.Top);
        foreach (Control bottom in (Control[])[buttons, _said, _progress]) { DockPanel.SetDock(bottom, Dock.Bottom); }
        body.Children.AddRange([heading, buttons, _said, _progress, new ScrollViewer { Content = _choices }]);
        Border box = new Border
        {
            Width = BoxWidth,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            MaxHeight = Math.Max(200, layer.Bounds.Height - 64),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 32, 0, 0),
            Padding = new Thickness(16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = body,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Children.AddRange([new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) }, box]);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        Focusable = true;
        KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { Cancel(); }
            else if (e.Key == Key.Enter && e.Source is not FlatButton) { Save(); }
            else { return; }
            e.Handled = true;
        };

        Check();
    }

    /// <summary>
    ///  Raised to save the pack as it was chosen.
    /// </summary>
    internal event EventHandler<PackChoice>? SaveAsked;

    /// <summary>
    ///  Raised to close the view, or to stop what is being done.
    /// </summary>
    internal event EventHandler? CancelAsked;

    /// <summary>
    ///  Gets whether the pack is being made.
    /// </summary>
    internal bool IsBusy { get; private set; }

    /// <summary>
    ///  Takes the keyboard from what is under it.
    /// </summary>
    internal void TakeFocus() => Dispatcher.UIThread.Post(() => (IsBusy ? _cancel : (Control)(_details.IsChecked == true ? _details : _whole)).Focus(), DispatcherPriority.Input);

    /// <summary>
    ///  Chooses how the pack is made.
    /// </summary>
    /// <param name="choice">The choice.</param>
    internal void Choose(PackChoice choice)
    {
        (choice.DetailsOnly ? _details : _whole).IsChecked = true;
        _name.Text = choice.Name;
        _version.Text = choice.Version;
    }

    /// <summary>
    ///  Asks for the pack to be saved, as the button does.
    /// </summary>
    internal void Save()
    {
        if (IsBusy || _save.Blocked is not null) { return; }
        SaveAsked?.Invoke(this, new(_details.IsChecked == true, Text(_name), Text(_version)));
    }

    /// <summary>
    ///  Says how far making the pack is, while nothing can be chosen.
    /// </summary>
    /// <param name="done">How many images are done.</param>
    /// <param name="of">Of how many, or 0 while they are read.</param>
    internal void ShowProgress(int done, int of)
    {
        bool isFirst = !IsBusy;
        IsBusy = true;
        _choices.IsEnabled = false;
        _save.IsVisible = false;
        _progress.IsVisible = true;
        _progress.IsIndeterminate = of == 0;
        _progress.Maximum = Math.Max(1, of);
        _progress.Value = done;
        _said.Text = of == 0 ? "Reading images…" : $"Packing images: {done:N0} of {of:N0}";
        if (isFirst) { TakeFocus(); }
    }

    /// <summary>
    ///  Lets the pack be chosen again, once it was not made.
    /// </summary>
    internal void ShowChoices()
    {
        IsBusy = false;
        _choices.IsEnabled = true;
        _save.IsVisible = true;
        _progress.IsVisible = false;
        Check();
        TakeFocus();
    }

    private void Cancel() => CancelAsked?.Invoke(this, EventArgs.Empty);

    private void Check()
    {
        _save.Blocked = Text(_name).Length == 0 ? "It must have a name." : null;
        List<string> said = [];
        if (_contents.Missing != 0)
        {
            said.Add($"{Count(_contents.Missing, "image")} {(_contents.Missing == 1 ? "is" : "are")} missing, and will be known by {(_contents.Missing == 1 ? "its hash" : "their hashes")}.");
        }

        if (_contents.ToReview != 0)
        {
            said.Add($"{Count(_contents.ToReview, "detail")} from an agent or a program {(_contents.ToReview == 1 ? "is" : "are")} not reviewed. {(_contents.ToReview == 1 ? "It" : "They")} will be marked so in the pack.");
        }

        _said.Text = _save.Blocked ?? string.Join(" ", said);
        _said.Themed(TextBlock.ForegroundProperty, _save.Blocked is null ? Palette.Dim : Palette.Error);
    }

    private static RadioButton Choice(string name, string what)
    {
        TextBlock title = Label(13, Palette.Text);
        title.Text = name;
        TextBlock said = Label(12, Palette.Dim);
        said.Text = what;
        said.TextWrapping = TextWrapping.Wrap;
        RadioButton button = new()
        {
            GroupName = "pack",
            Content = new StackPanel
            {
                Spacing = 2, Children =
                {
                    title, said
                }
            }
        };

        AutomationProperties.SetName(button, $"{name}. {what}");
        return button;
    }

    private static TextBox Box(string text) => new()
    {
        Text = text,
        FontSize = 13,
        MinHeight = 26,
        Padding = new Thickness(6, 3),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center,
    };

    private static DockPanel Row(string name, TextBox box)
    {
        AutomationProperties.SetName(box, name);
        TextBlock label = Label(13, Palette.Text);
        label.Text = name;
        label.Width = LabelWidth;
        return new() { Children = { label, box } };
    }

    private static string Text(TextBox box) => (box.Text ?? "").Trim();

    private static string Count(int count, string what) => $"{count.ToString("N0", CultureInfo.CurrentCulture)} {what}{(count == 1 ? "" : "s")}";

    /// <summary>
    ///  Says a length in K or MB.
    /// </summary>
    /// <param name="length">The length in bytes.</param>
    /// <returns>The text.</returns>
    internal static string Size(long length) => length < 1024 * 1024 ? $"{(length + 1023) / 1024:N0} K" : $"{length / (1024.0 * 1024):N1} MB";

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
    }.Themed(TextBlock.ForegroundProperty, colour);
}
