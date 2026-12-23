// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The keys of the machine shown, opened over the status bar's keyboard icon: what the person's keyboard does in it,
///  and buttons for the keys a PC's keyboard doesn't have. A click elsewhere, or Esc, closes it.
/// </summary>
internal sealed class KeysPanel : Popup
{
    private readonly TextBlock _title = new TextBlock
    {
        FontSize = 13,
        FontWeight = FontWeight.SemiBold,
        TextWrapping = TextWrapping.Wrap,
        Margin = new Thickness(0, 0, 0, 6),
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly StackPanel _rows = new();
    private readonly WrapPanel _buttons = new() { Orientation = Orientation.Horizontal };
    private readonly StackPanel _press = new();
    private readonly Border _frame;

    /// <summary>
    ///  Creates the panel.
    /// </summary>
    /// <param name="owner">What it opens over.</param>
    internal KeysPanel(Control owner)
    {
        PlacementTarget = owner;
        Placement = PlacementMode.TopEdgeAlignedRight;
        VerticalOffset = -4;
        IsLightDismissEnabled = true;

        // The app's style that sets this is for popups themselves, not for a class made from one.
        InheritsTransform = true;

        StackPanel common = new();
        foreach (KeyShortcut shortcut in KeyShortcuts.Common) { common.Children.Add(Row(shortcut)); }
        _press.Children.AddRange([Heading("Click to press"), _buttons]);
        StackPanel content = new()
        {
            Margin = new Thickness(14, 10, 14, 12),
            Children = { _title, _rows, _press, Heading("With every machine"), common },
        };

        _frame = new Border
        {
            Width = 340,
            BorderThickness = PopupFrame.Edge,
            CornerRadius = PopupFrame.Radius,
            Focusable = true,
            Child = new ScrollViewer { Content = content },
        }.Themed(Border.BackgroundProperty, Palette.Menu).Themed(Border.BorderBrushProperty, Palette.MenuBorder);

        _frame.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Escape) { return; }
            IsOpen = false;
            e.Handled = true;
        };

        Child = _frame;
        Opened += (_, _) => _frame.Focus();
    }

    /// <summary>
    ///  Gets or sets whether the keys to press with a click are shown, as they are while the machine runs.
    /// </summary>
    internal bool CanPress
    {
        get => _press.IsVisible;
        set => _press.IsVisible = value;
    }

    /// <summary>
    ///  Shows a machine's keys.
    /// </summary>
    /// <param name="machine">The machine's name.</param>
    /// <param name="shortcuts">What the person's keyboard does in it.</param>
    /// <param name="keys">The keys to press with a click.</param>
    internal void Show(string machine, IReadOnlyList<KeyShortcut> shortcuts, IReadOnlyList<PanelKey> keys)
    {
        IsOpen = false;
        _title.Text = $"{machine} keys";
        AutomationProperties.SetName(_frame, _title.Text);
        _rows.Children.Clear();
        foreach (KeyShortcut shortcut in shortcuts) { _rows.Children.Add(Row(shortcut)); }
        _buttons.Children.Clear();
        foreach (PanelKey key in keys)
        {
            FlatButton button = FlatButton.Text(key.Label, primary: false, key.Tip);
            button.MinWidth = 0;
            button.Margin = new Thickness(0, 0, 6, 6);
            button.Click += (_, _) =>
            {
                // Closing first gives the keyboard back to the screen, for a key that waits for the next one.
                IsOpen = false;
                key.Press();
            };

            _buttons.Children.Add(button);
        }
    }

    /// <summary>
    ///  Opens the panel, or closes it.
    /// </summary>
    /// <param name="room">The height it has, before the window's zoom; a longer list scrolls.</param>
    internal void Toggle(double room)
    {
        _frame.MaxHeight = Math.Max(120, room);
        IsOpen = !IsOpen;
    }

    private static Border Heading(string text) => new Border
    {
        BorderThickness = new Thickness(0, 1, 0, 0),
        Margin = new Thickness(0, 8, 0, 6),
        Padding = new Thickness(0, 8, 0, 0),
        Child = new TextBlock { Text = text, FontSize = 12 }.Themed(TextBlock.ForegroundProperty, Palette.Dim),
    }.Themed(Border.BorderBrushProperty, Palette.MenuBorder);

    private static Grid Row(KeyShortcut shortcut)
    {
        TextBlock keys = new TextBlock { Text = shortcut.Keys, FontSize = 13, TextWrapping = TextWrapping.Wrap }
            .Themed(TextBlock.ForegroundProperty, Palette.Dim);

        TextBlock does = new TextBlock { Text = shortcut.Does, FontSize = 13, TextWrapping = TextWrapping.Wrap }
            .Themed(TextBlock.ForegroundProperty, Palette.Text);

        Grid.SetColumn(does, 1);
        return new Grid
        {
            ColumnDefinitions = [new(150, GridUnitType.Pixel), new(1, GridUnitType.Star)],
            Margin = new Thickness(0, 3),
            Children = { keys, does },
        };
    }
}