// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.LogicalTree;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  VS Code's quick pick: a box at the top of the window with a title, a filter and a list, which the keyboard or the
///  pointer picks from and Escape or a click outside it dismisses.
/// </summary>
internal static class QuickPick
{
    // VS Code's quick input is 600 pixels wide in a window that has room, and lists about twenty rows before scrolling.
    private const double Width = 600;
    private const double ListHeight = 440;

    // Marks the text that keeps its own colour.
    private const string LaterText = "later";

    // As wide as a drop-down is.
    private const double DropWidth = 480;

    // How many rows are made: a library can have thousands of images, and typing finds the rest.
    private const int MostRows = 200;

    /// <summary>
    ///  Shows a quick pick and waits for a choice.
    /// </summary>
    /// <typeparam name="T">What an item gives.</typeparam>
    /// <param name="layer">The window's overlay layer.</param>
    /// <param name="items">The items, separators among them.</param>
    /// <param name="title">The title, or null.</param>
    /// <param name="placeholder">The filter's placeholder.</param>
    /// <param name="coming">
    ///  All of the items, where finding them takes a while, shown in place of the first ones when they come; none picks
    ///  the first item, as there is then nothing else to pick. Or null.
    /// </param>
    /// <param name="answer">Where to say what was typed and which keys picked the item, or null.</param>
    /// <param name="hint">What the keys do, under the list, or null.</param>
    /// <param name="at">What it opens under, as a drop-down does, or null for the top of the window.</param>
    /// <returns>The item picked, or null when dismissed.</returns>
    internal static Task<QuickPickItem<T>?> Show<T>(
        Panel layer,
        IReadOnlyList<QuickPickItem<T>> items,
        string? title,
        string placeholder,
        Task<IReadOnlyList<QuickPickItem<T>>>? coming = null,
        QuickPickAnswer? answer = null,
        string? hint = null,
        Control? at = null)
    {
        TaskCompletionSource<QuickPickItem<T>?> done = new();
        IInputElement? before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();

        // A click outside the box dismisses it, as VS Code's does.
        Border shade = new() { Background = Brushes.Transparent };
        TextBox filter = new()
        {
            PlaceholderText = coming is null ? placeholder : "Loading libraries...",
            FontSize = 13,
            MinHeight = 26,
            Height = 26,
            Padding = new Thickness(6, 3),
            CornerRadius = new CornerRadius(2),
            BorderThickness = new Thickness(1),
            Margin = new Thickness(6, title is null ? 6 : 0, 6, 6),
            VerticalContentAlignment = VerticalAlignment.Center,
        };

        AutomationProperties.SetName(filter, title ?? placeholder);
        StackPanel list = new();
        ScrollViewer scroller = new()
        {
            MaxHeight = ListHeight,
            Content = list,
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Disabled
        };

        StackPanel box = new();
        if (title is not null)
        {
            box.Children.Add(new TextBlock
            {
                Text = title,
                FontSize = 13,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 6, 0, 6),
            }.Themed(TextBlock.ForegroundProperty, Palette.Text));
        }

        box.Children.Add(filter);
        box.Children.Add(scroller);
        if (hint is not null)
        {
            box.Children.Add(new Border
            {
                BorderThickness = new Thickness(0, 1, 0, 0),
                Margin = new Thickness(0, 6, 0, 0),
                Padding = new Thickness(11, 6, 11, 0),
                Child = new TextBlock { Text = hint, FontSize = 11 }.Themed(TextBlock.ForegroundProperty, Palette.Dim)
            }.Themed(Border.BorderBrushProperty, Palette.Border));
        }

        Border frame = new Border
        {
            Width = Width,
            MaxWidth = Math.Max(200, layer.Bounds.Width - 32),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 8, 0, 0),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(0, 0, 0, 6),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = box,
            ClipToBounds = true,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        if (at?.TranslatePoint(new Point(0, at.Bounds.Height + 2), layer) is { } under)
        {
            frame.Width = Math.Min(DropWidth, frame.MaxWidth);
            frame.HorizontalAlignment = HorizontalAlignment.Left;
            frame.Margin = new Thickness(Math.Clamp(under.X, 0, Math.Max(0, layer.Bounds.Width - frame.Width - 8)), under.Y, 0, 0);
            double below = layer.Bounds.Height - under.Y;
            double above = under.Y - at.Bounds.Height - 4;

            // Over its control when the list has more room there than the little that is left under it.
            if (below < Math.Min(ListHeight, items.Count * 24) + 60 && above > below)
            {
                frame.VerticalAlignment = VerticalAlignment.Bottom;
                frame.Margin = new Thickness(frame.Margin.Left, 0, 0, layer.Bounds.Height - above);
                below = above;
            }

            scroller.MaxHeight = Math.Clamp(below - 60, 100, ListHeight);
        }

        Grid host = new() { Children = { shade, frame } };
        layer.Children.Add(host);

        List<(QuickPickItem<T> Item, Border Row)> shown = [];
        int focused = -1;

        // The group opened, or null for the first list, and the rows that stand for each group in it.
        string? opened = null;
        Dictionary<QuickPickItem<T>, string> groups = [];

        void Close(QuickPickItem<T>? picked)
        {
            if (done.Task.IsCompleted) { return; }
            layer.Children.Remove(host);
            before?.Focus();
            answer?.Text = filter.Text?.Trim() ?? "";
            done.SetResult(picked);
        }

        void Paint()
        {
            for (int index = 0; index < shown.Count; index++)
            {
                (QuickPickItem<T> item, Border row) = shown[index];
                if (item.Separator) { continue; }
                bool on = index == focused;
                if (on)
                {
                    row.Themed(Border.BackgroundProperty, Palette.ListSelection);
                }
                else if (row.IsPointerOver)
                {
                    row.Themed(Border.BackgroundProperty, Palette.ListHover);
                }
                else
                {
                    row.Themed(Border.BackgroundProperty, Palette.Clear);
                }

                foreach (TextBlock text in row.GetLogicalDescendants().OfType<TextBlock>())
                {
                    if (text.Tag is LaterText) { continue; }
                    text.Themed(TextBlock.ForegroundProperty, on ? Palette.ListSelectionText : Palette.Text);
                }
            }
        }

        void Focus(int index)
        {
            if (shown.Count == 0) { return; }
            index = Math.Clamp(index, 0, shown.Count - 1);
            focused = index;
            Paint();
            shown[index].Row.BringIntoView();
        }

        void Move(int step)
        {
            // A filter that matches nothing leaves nothing to move to.
            if (shown.Count == 0) { return; }
            int index = focused;
            for (int moved = 0; moved < shown.Count; moved++)
            {
                index = Math.Clamp(index + Math.Sign(step), 0, shown.Count - 1);
                if (!shown[index].Item.Separator) { break; }
            }

            if (!shown[index].Item.Separator) { Focus(index); }
        }

        // Picks an item, or opens the group a row stands for.
        void Choose(QuickPickItem<T> item)
        {
            if (!groups.TryGetValue(item, out string? group))
            {
                Close(item);
                return;
            }

            opened = group;
            Fill(from: null);
        }

        // Back from a group to the first list, with the group selected.
        bool Back()
        {
            if (opened is not { } group || !string.IsNullOrWhiteSpace(filter.Text)) { return false; }
            opened = null;
            Fill(from: group);
            return true;
        }

        // The rows to show: the opened group's, or the items in no group with a row for each group where its first is;
        // while filtering, every item.
        List<QuickPickItem<T>> Rows(bool searching)
        {
            groups.Clear();
            if (searching) { return [.. items]; }
            if (opened is not null) { return [.. items.Where(item => item.Group == opened)]; }
            List<QuickPickItem<T>> rows = [];
            foreach (QuickPickItem<T> item in items)
            {
                if (item.Group is not { } group)
                {
                    rows.Add(item);
                }
                else if (!groups.ContainsValue(group))
                {
                    QuickPickItem<T> row = new()
                    {
                        Label = group,
                        Description = $"{items.Count(other => other.Group == group)}",
                        DescriptionIcon = "chevron-right",
                    };

                    groups.Add(row, group);
                    rows.Add(row);
                }
            }

            return rows;
        }

        void Fill(string? from)
        {
            string query = filter.Text?.Trim() ?? "";
            List<QuickPickItem<T>> items = Rows(searching: query.Length != 0);
            list.Children.Clear();
            shown.Clear();
            bool Matches(QuickPickItem<T> item) => query.Length == 0
                || item.Typed is not null
                || (item.Words is { } words
                    ? LibrarySearch.HasWords(words, query)
                    : item.Label.Contains(query, StringComparison.CurrentCultureIgnoreCase)
                        || (item.Description?.Contains(query, StringComparison.CurrentCultureIgnoreCase) ?? false)
                        || (item.Detail?.Contains(query, StringComparison.CurrentCultureIgnoreCase) ?? false));

            // A separator shows while any item under it matches; while filtering, VS Code leaves them out,
            // and so does a list whose separators do not ask to be kept.
            int more = 0;
            for (int index = 0; index < items.Count; index++)
            {
                QuickPickItem<T> item = items[index];
                if (item.Separator)
                {
                    if (query.Length != 0 && !item.Kept) { continue; }
                    bool any = items.Skip(index + 1).TakeWhile(next => !next.Separator).Any(Matches);
                    if (!any) { continue; }
                }
                else if (!Matches(item))
                {
                    continue;
                }

                if (shown.Count >= MostRows && !item.Last)
                {
                    if (!item.Separator) { more++; }
                    continue;
                }

                if (more != 0)
                {
                    AddMore(more);
                    more = 0;
                }

                Border row = Row(item, item.Typed?.Invoke(query) ?? item.Label, first: shown.Count == 0);
                int at = shown.Count;
                shown.Add((item, row));
                list.Children.Add(row);
                if (item.Separator) { continue; }
                foreach (FlatButton button in row.GetLogicalDescendants().OfType<FlatButton>())
                {
                    button.Click += (_, _) =>
                    {
                        answer?.Action = (string?)button.Tag;
                        Close(item);
                    };
                }

                row.PointerEntered += (_, _) => Paint();
                row.PointerExited += (_, _) => Paint();
                row.PointerPressed += (_, e) =>
                {
                    if (!e.GetCurrentPoint(row).Properties.IsLeftButtonPressed) { return; }
                    e.Handled = true;
                    Choose(item);
                };
            }

            if (more != 0) { AddMore(more); }
            focused = -1;
            int start = -1;
            if (query.Length == 0)
            {
                start = shown.FindIndex(entry => from is null ? entry.Item.Picked : groups.GetValueOrDefault(entry.Item) == from);
            }

            if (start < 0) { start = shown.FindIndex(entry => !entry.Item.Separator); }
            if (start >= 0) { Focus(start); }
        }

        // Says how many rows were left out.
        void AddMore(int count)
        {
            QuickPickItem<T> said = new() { Label = $"{count:N0} more. Type to find one.", Separator = true };
            Border row = Row(said, said.Label, first: false);
            shown.Add((said, row));
            list.Children.Add(row);
        }

        async void Take(Task<IReadOnlyList<QuickPickItem<T>>> all)
        {
            IReadOnlyList<QuickPickItem<T>> found = await all;
            if (done.Task.IsCompleted) { return; }
            if (found.Count == 0)
            {
                Close(items[0]);
                return;
            }

            items = found;
            filter.PlaceholderText = placeholder;
            Fill(from: null);
        }

        filter.TextChanged += (_, _) => Fill(from: null);
        // Before the text box, which takes Left and Backspace itself.
        filter.AddHandler(InputElement.KeyDownEvent, (_, e) =>
        {
            switch (e.Key)
            {
                case Key.Down:
                    Move(1);
                    break;
                case Key.Up:
                    Move(-1);
                    break;
                case Key.PageDown:
                    for (int step = 0; step < 10; step++) { Move(1); }
                    break;
                case Key.PageUp:
                    for (int step = 0; step < 10; step++) { Move(-1); }
                    break;
                case Key.Enter:
                    if (focused < 0 || shown[focused].Item.Separator) { break; }
                    answer?.WithControl = e.AppModifiers == KeyModifiers.Control;
                    Choose(shown[focused].Item);
                    break;
                case Key.Right when focused >= 0 && groups.ContainsKey(shown[focused].Item):
                    Choose(shown[focused].Item);
                    break;
                case Key.Left or Key.Back when Back():
                    break;
                case Key.Escape:
                    if (!Back()) { Close(picked: null); }
                    break;
                default:
                    return;
            }

            e.Handled = true;
        }, RoutingStrategies.Tunnel);

        shade.PointerPressed += (_, e) =>
        {
            e.Handled = true;
            Close(picked: null);
        };

        Fill(from: null);
        Dispatcher.UIThread.Post(() => filter.Focus(), DispatcherPriority.Input);
        if (coming is not null) { Take(coming); }
        return done.Task;
    }

    private static async void Fill(TextBlock text, Task<string> later) => text.Text = await later;

    // A state file's picture can be damaged; the row is then without it.
    private static Bitmap? PictureOf(ReadOnlyMemory<byte> picture)
    {
        if (picture.IsEmpty) { return null; }
        try
        {
            using MemoryStream png = new(picture.ToArray());
            return new Bitmap(png);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidOperationException or NotSupportedException)
        {
            return null;
        }
    }

    // A row: the icon, label and description on one line, with text at its right end, and the detail under them, or a separator's line and label.
    private static Border Row<T>(QuickPickItem<T> item, string label, bool first)
    {
        if (item.Separator)
        {
            return new Border
            {
                BorderThickness = new Thickness(0, first ? 0 : 1, 0, 0),
                Margin = new Thickness(0, first ? 0 : 2, 0, 0),
                Height = 22,
                Padding = new Thickness(11, 0),
                Child = new TextBlock
                {
                    Text = item.Label,
                    FontSize = 11,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center,
                }.Themed(TextBlock.ForegroundProperty, Palette.PickerGroup),
            }.Themed(Border.BorderBrushProperty, Palette.Border);
        }

        StackPanel line = new() { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        if (item.Image is not null || item.Icon is not null)
        {
            Control glyph = item.Image is { } image ? MediumIcon.Create(image) : Codicon.Create(item.Icon ?? "");
            glyph.Margin = Codicon.Gap;
            line.Children.Add(glyph);
        }

        line.Children.Add(new TextBlock
        {
            Text = label,
            FontSize = 13,
            VerticalAlignment = VerticalAlignment.Center
        });

        if (item.DescriptionIcon is { } marker)
        {
            Control mark = Codicon.Create(marker, Palette.Text, 14);
            mark.Margin = new Thickness(6, 0, 0, 0);
            mark.Opacity = 0.7;
            line.Children.Add(mark);
        }

        if (!string.IsNullOrEmpty(item.Description))
        {
            line.Children.Add(new TextBlock
            {
                Text = item.Description,
                FontSize = 12,
                Opacity = 0.7,
                Margin = new Thickness(6, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center,
            });
        }

        Panel top = line;
        if (item.Later is { } later)
        {
            TextBlock coming = new TextBlock
            {
                FontSize = 12,
                Tag = LaterText,
                Margin = new Thickness(12, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            }.Themed(TextBlock.ForegroundProperty, Palette.DifferenceText);

            DockPanel.SetDock(coming, Dock.Right);
            top = new DockPanel { Children = { coming, line } };
            Fill(coming, later);
        }
        else if (!string.IsNullOrEmpty(item.Trailing))
        {
            TextBlock trailing = new()
            {
                Text = item.Trailing,
                FontSize = 12,
                Opacity = 0.7,
                Margin = new Thickness(12, 0, 0, 0),
                VerticalAlignment = VerticalAlignment.Center
            };

            DockPanel.SetDock(trailing, Dock.Right);
            top = new DockPanel { Children = { trailing, line } };
        }

        StackPanel content = new() { VerticalAlignment = VerticalAlignment.Center, Children = { top } };
        if (!string.IsNullOrEmpty(item.Detail))
        {
            content.Children.Add(new TextBlock
            {
                Text = item.Detail,
                FontSize = 12,
                Opacity = 0.7,
                TextTrimming = TextTrimming.CharacterEllipsis,
                TextWrapping = item.Wraps ? TextWrapping.Wrap : TextWrapping.NoWrap,
            });
        }

        Control body = content;
        if (PictureOf(item.Picture) is { } drawn)
        {
            Border picture = new()
            {
                Width = 72,
                Height = 54,
                Margin = new Thickness(0, 0, 10, 0),
                Child = new Image { Source = drawn, Stretch = Stretch.Fill },
            };

            DockPanel.SetDock(picture, Dock.Left);
            body = new DockPanel { Children = { picture, content } };
        }

        double height = body != content ? 62 : item.Wraps ? double.NaN : string.IsNullOrEmpty(item.Detail) ? 22 : 44;
        if (item.Actions.Count != 0)
        {
            StackPanel buttons = new()
            {
                Orientation = Orientation.Horizontal,
                Spacing = 2,
                Margin = new Thickness(8, 0, 0, 0),
            };

            foreach ((string icon, string name) in item.Actions)
            {
                FlatButton button = FlatButton.Icon(icon, name);
                button.Focusable = true;
                button.Tag = name;
                buttons.Children.Add(button);
            }

            DockPanel.SetDock(buttons, Dock.Right);
            body = new DockPanel { Children = { buttons, body } };
        }

        Border row = new()
        {
            Height = height,
            Padding = new Thickness(11, item.Wraps ? 4 : 0),
            Margin = new Thickness(6, 0),
            CornerRadius = new CornerRadius(3),
            Background = Brushes.Transparent,
            Child = body,
        };

        AutomationProperties.SetName(row, label);
        return row;
    }
}