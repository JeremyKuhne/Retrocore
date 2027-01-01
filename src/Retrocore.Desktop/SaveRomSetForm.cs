// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

/// <summary>
///  What a machine's changed ROMs are saved as: a set's name and description, over what is in it.
/// </summary>
internal static class SaveRomSetForm
{
    /// <summary>
    ///  Shows the form.
    /// </summary>
    /// <param name="layer">Where it shows.</param>
    /// <param name="name">The name to offer.</param>
    /// <param name="description">The description to offer, or null.</param>
    /// <param name="basis">The name of the set it is based on.</param>
    /// <param name="changes">The sockets it changes, and the ROM in each.</param>
    /// <param name="sets">The sets there are.</param>
    /// <returns>Its name and description, or null when it is cancelled.</returns>
    internal static Task<(string Name, string? Description)?> Show(
        Panel layer,
        string name,
        string? description,
        string basis,
        IReadOnlyList<(string Socket, string Rom)> changes,
        IReadOnlyList<RomSet> sets)
    {
        TaskCompletionSource<(string Name, string? Description)?> done = new();
        IInputElement? before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();
        Grid host = new();
        TextBox named = Box(name);
        TextBox described = Box(description ?? "");
        described.PlaceholderText = "optional";
        FlatButton save = FlatButton.Text("Save", primary: true);
        FlatButton cancel = FlatButton.Text("Cancel", primary: false);
        TextBlock said = Line("", Palette.Dim);
        said.Margin = new Thickness(20, 8, 20, 8);

        StackPanel contents = new() { Margin = new Thickness(20, 10, 20, 0), Spacing = 4 };
        contents.Children.Add(Line($"Based on {basis}, with {changes.Count} {(changes.Count == 1 ? "change" : "changes")}:", Palette.Text));
        foreach ((string socket, string rom) in changes)
        {
            TextBlock at = Line(socket, Palette.Text);
            at.Width = 60;
            contents.Children.Add(new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Margin = new Thickness(12, 0, 0, 0),
                Children = { at, Line(rom, Palette.Dim) }
            });
        }

        StackPanel rows = new()
        {
            Children =
            {
                new TextBlock
                {
                    Text = "Save as Set", FontSize = 14, FontWeight = FontWeight.SemiBold, Margin = new Thickness(20, 16, 20, 10)
                }.Themed(TextBlock.ForegroundProperty, Palette.Text),
                Options.Row("Name", named),
                Options.Row("Description", described),
                contents,
                said,
                new StackPanel
                {
                    Orientation = Orientation.Horizontal,
                    HorizontalAlignment = HorizontalAlignment.Right,
                    Spacing = 8,
                    Margin = new Thickness(20, 0, 20, 16),
                    Children = { save, cancel }
                }
            }
        };

        Border frame = new Border
        {
            Width = 500,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            MaxHeight = Math.Max(200, layer.Bounds.Height - 40),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 24, 0, 0),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = new ScrollViewer { Content = rows }
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        AutomationProperties.SetName(frame, "Save as Set");
        host.Children.Add(new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) });
        host.Children.Add(frame);
        KeyboardNavigation.SetTabNavigation(host, KeyboardNavigationMode.Cycle);
        save.Click += (_, _) => Save();
        cancel.Click += (_, _) => Close(answer: null);
        named.TextChanged += (_, _) => Check();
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
                named.Focus();
                named.SelectAll();
            },
            DispatcherPriority.Input);

        return done.Task;

        void Check()
        {
            string text = named.Text?.Trim() ?? "";
            RomSet? same = sets.FirstOrDefault(set => set.Name == text);
            bool isTaken = same?.IsOwn == false;
            save.Blocked = text.Length == 0 ? "Enter a name." : isTaken ? "One of Retrocore's sets has this name." : null;
            said.Text = save.Blocked ?? (same is not null ? "Replaces your set with this name, in every machine that uses it." : "");
        }

        void Save()
        {
            if (save.Blocked is not null) { return; }
            string more = described.Text?.Trim() ?? "";
            Close((named.Text?.Trim() ?? "", more.Length == 0 ? null : more));
        }

        void Close((string Name, string? Description)? answer)
        {
            if (done.Task.IsCompleted) { return; }
            layer.Children.Remove(host);
            before?.Focus();
            done.SetResult(answer);
        }
    }

    private static TextBox Box(string text) => new()
    {
        Text = text,
        Width = 330,
        FontSize = 13,
        MinHeight = 26,
        Height = 26,
        Padding = new Thickness(6, 3),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center
    };

    private static TextBlock Line(string text, string colour) => new TextBlock
    {
        Text = text,
        FontSize = 13,
        TextWrapping = TextWrapping.Wrap
    }.Themed(TextBlock.ForegroundProperty, colour);
}
