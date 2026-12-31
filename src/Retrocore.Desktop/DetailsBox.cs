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
///  Asks for the details of a title, a release or an image over a window.
/// </summary>
internal static class DetailsBox
{
    private const double Width = 520;
    private const double LabelWidth = 90;

    /// <summary>
    ///  Shows the details and waits for them to be saved.
    /// </summary>
    /// <param name="layer">The window's overlay layer.</param>
    /// <param name="title">What they are of.</param>
    /// <param name="details">The details.</param>
    /// <param name="mustHaveName">Whether the name can't be taken out.</param>
    /// <returns>
    ///  The text of each that was changed, by its key, or null when it was canceled. An empty text takes the detail out.
    /// </returns>
    internal static async Task<IReadOnlyDictionary<string, string>?> Show(Panel layer, string title, IReadOnlyList<LibraryDetail> details, bool mustHaveName)
    {
        DetailField[] fields = [.. details.Select(detail => new DetailField(DetailNames.Of(detail.Key), detail, mustHaveName && detail.Key == "name"))];
        return (await Ask(layer, title, [new(Name: null, fields)]))?.ToDictionary(each => each.Detail.Key, each => each.Text);
    }

    /// <summary>
    ///  Shows details in groups, which can be of more than one entry, and waits for them to be saved.
    /// </summary>
    /// <param name="layer">The window's overlay layer.</param>
    /// <param name="title">What they are of.</param>
    /// <param name="groups">The details.</param>
    /// <returns>Those that were changed, as they were and as they are to be, or none when it was canceled.</returns>
    internal static async Task<(LibraryDetail Was, LibraryDetail Now)[]> Show(Panel layer, string title, IReadOnlyList<DetailGroup> groups) =>
        [.. (await Ask(layer, title, groups) ?? []).Select(each => (each.Detail, MediaWindow.As(each.Detail, each.Text)))];

    private static Task<IReadOnlyList<(LibraryDetail Detail, string Text)>?> Ask(Panel layer, string title, IReadOnlyList<DetailGroup> groups)
    {
        TaskCompletionSource<IReadOnlyList<(LibraryDetail Detail, string Text)>?> done = new();
        IInputElement? before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();
        TextBlock heading = Label(15, Palette.Text);
        heading.Text = title;
        heading.FontWeight = FontWeight.SemiBold;
        heading.Margin = new Thickness(0, 0, 0, 12);
        StackPanel rows = new() { Spacing = 6 };
        Grid host = new();
        List<(DetailField Field, TextBox Box, string Was)> boxes = [];
        FlatButton save = FlatButton.Text("Save", primary: true, "Save (Enter)");
        FlatButton cancel = FlatButton.Text("Cancel", primary: false, "Cancel (Escape)");
        TextBlock said = Label(12, Palette.Dim);
        said.TextWrapping = TextWrapping.Wrap;
        foreach (DetailGroup group in groups)
        {
            if (group.Name is { } of)
            {
                TextBlock over = Label(12, Palette.Dim);
                over.Text = of;
                over.Margin = new Thickness(0, rows.Children.Count == 0 ? 0 : 10, 0, 0);
                rows.Children.Add(over);
            }

            foreach (DetailField field in group.Fields) { AddRow(field); }
        }

        void AddRow(DetailField field)
        {
            LibraryDetail detail = field.Detail;
            TextBox box = new()
            {
                Text = detail.Text,
                PlaceholderText = DetailNames.Example(detail.Key),
                FontSize = 13,
                MinHeight = 26,
                Padding = new Thickness(6, 3),
                CornerRadius = new CornerRadius(2),
                VerticalContentAlignment = VerticalAlignment.Center,
                AcceptsReturn = detail.Key == "notes",
                TextWrapping = detail.Key == "notes" ? TextWrapping.Wrap : TextWrapping.NoWrap,
                MaxHeight = detail.Key == "notes" ? 90 : 26,
            };

            AutomationProperties.SetName(box, field.Name);
            TextBlock name = Label(13, Palette.Text);
            name.Text = field.Name;
            name.Width = LabelWidth;
            DockPanel row = new() { Children = { name, box } };
            if (detail.From is { } from) { Tip.Set(row, Tip.Escape($"Found in: {from}")); }
            box.TextChanged += (_, _) => Check();
            boxes.Add((field, box, Text(box)));
            rows.Children.Add(row);
        }

        save.Click += (_, _) => Save();
        cancel.Click += (_, _) => Close(answer: null);
        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right, Children =
            {
                save, cancel
            }
        };

        Border frame = new Border
        {
            Width = Width,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            MaxHeight = Math.Max(200, layer.Bounds.Height - 64),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 32, 0, 0),
            Padding = new Thickness(16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = Docked(heading, rows, said, buttons),
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        host.Children.AddRange([new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) }, frame]);
        KeyboardNavigation.SetTabNavigation(host, KeyboardNavigationMode.Cycle);
        host.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { Close(answer: null); }
            else if (e.Key == Key.Enter && e.Source is not FlatButton) { Save(); }
            else { return; }
            e.Handled = true;
        };

        layer.Children.Add(host);
        Check();
        Dispatcher.UIThread.Post(
            () =>
            {
                if (boxes.FirstOrDefault().Box is not { } first) { return; }
                first.Focus();
                first.SelectAll();
            },
            DispatcherPriority.Input);

        return done.Task;

        void Check()
        {
            string? why = boxes.Select(each => Problem(each.Field.Detail.Key, Text(each.Box), each.Was, each.Field.MustStay)).FirstOrDefault(problem => problem is not null);
            save.Blocked = why;
            said.Text = why ?? "What you change is yours, and needs no review.";
            said.Themed(TextBlock.ForegroundProperty, why is null ? Palette.Dim : Palette.Error);
        }

        void Save()
        {
            if (save.Blocked is not null) { return; }
            Close([.. boxes.Where(each => Text(each.Box) != each.Was).Select(each => (each.Field.Detail, Text(each.Box)))]);
        }

        void Close(IReadOnlyList<(LibraryDetail Detail, string Text)>? answer)
        {
            if (done.Task.IsCompleted) { return; }
            layer.Children.Remove(host);
            before?.Focus();
            done.SetResult(answer);
        }
    }

    /// <summary>
    ///  Says why a detail can't be a text.
    /// </summary>
    /// <param name="key">The detail's key.</param>
    /// <param name="text">The text.</param>
    /// <param name="was">What it is. A text that is not changed is never wrong.</param>
    /// <param name="mustHaveName">Whether a name can't be taken out.</param>
    /// <returns>Why, or null when it can.</returns>
    internal static string? Problem(string key, string text, string was, bool mustHaveName)
    {
        if (text == was) { return null; }
        if (mustHaveName && key == "name" && text.Length == 0) { return "It must have a name."; }
        bool isYear = int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int year) && year is >= 1000 and <= 9999;
        return key == "year" && text.Length != 0 && !isYear ? "A year is a number such as 1983." : null;
    }

    private static string Text(TextBox box) => (box.Text ?? "").Trim();

    private static DockPanel Docked(Control heading, Control rows, Control said, Control buttons)
    {
        said.Margin = new Thickness(0, 12, 0, 12);
        DockPanel panel = new();
        DockPanel.SetDock(heading, Dock.Top);
        DockPanel.SetDock(buttons, Dock.Bottom);
        DockPanel.SetDock(said, Dock.Bottom);
        panel.Children.AddRange([heading, buttons, said, new ScrollViewer { Content = rows }]);
        return panel;
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, colour);
}
