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
///  The list an Expansions section's + opens: which device to add, then, when there is a choice, where it goes or
///  which kind it is. The arrow keys, Enter, Backspace and Esc work it as the pointer does.
/// </summary>
internal sealed class AddExpansionPanel : Popup
{
    /// <summary>
    ///  What the list says while the machine runs and some of what it lists needs it off.
    /// </summary>
    internal const string Alert = "Some devices can only be added when the machine is off.";

    private const double PanelWidth = 340;

    private readonly TextBlock _title = new TextBlock
    {
        FontSize = 13,
        FontWeight = FontWeight.SemiBold,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly FlatButton _back = FlatButton.Icon("arrow-left", "Back");
    private readonly Border _alert;
    private readonly StackPanel _list = new() { Margin = new Thickness(0, 4, 0, 6) };
    private readonly ScrollViewer _scroller;
    private readonly Border _frame;
    private readonly Action<Expansion, ExpansionPlace> _add;
    private readonly List<(Border Row, Action? Press)> _rows = [];
    private IReadOnlyList<Expansion> _expansions = [];
    private bool _running;
    private int _at = -1;
    private Expansion? _shown;
    private ExpansionPlace? _asked;

    /// <summary>
    ///  Creates the list.
    /// </summary>
    /// <param name="owner">The button it opens under.</param>
    /// <param name="add">What adds the expansion picked, where picked.</param>
    internal AddExpansionPanel(Control owner, Action<Expansion, ExpansionPlace> add)
    {
        _add = add;
        PlacementTarget = owner;
        Placement = PlacementMode.BottomEdgeAlignedLeft;
        VerticalOffset = 2;
        IsLightDismissEnabled = true;
        InheritsTransform = true;

        FlatButton close = FlatButton.Icon("close", "Close");
        close.Click += (_, _) => IsOpen = false;
        _back.Click += (_, _) => GoBack();
        _back.Margin = new Thickness(0, 0, 6, 0);
        DockPanel head = new() { Height = 34, Margin = new Thickness(12, 0, 8, 0) };
        DockPanel.SetDock(_back, Dock.Left);
        DockPanel.SetDock(close, Dock.Right);
        head.Children.AddRange([_back, close, _title]);

        Control glyph = Codicon.Create("warning", Palette.Seeking);
        glyph.Margin = new Thickness(0, 0, 8, 0);
        DockPanel.SetDock(glyph, Dock.Left);
        Border tint = new Border { Opacity = 0.18 }.Themed(Border.BackgroundProperty, Palette.Seeking);
        _alert = new Border
        {
            BorderThickness = new Thickness(0, 1),
            Child = new Panel
            {
                Children =
                {
                    tint,
                    new DockPanel
                    {
                        Margin = new Thickness(12, 7),
                        Children =
                        {
                            glyph,
                            new TextBlock { Text = Alert, FontSize = 13, TextWrapping = TextWrapping.Wrap }
                                .Themed(TextBlock.ForegroundProperty, Palette.Text),
                        },
                    },
                },
            },
        }.Themed(Border.BorderBrushProperty, Palette.Seeking);

        _scroller = new() { Content = _list, HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled };
        DockPanel content = new();
        DockPanel.SetDock(head, Dock.Top);
        DockPanel.SetDock(_alert, Dock.Top);
        content.Children.AddRange([head, _alert, _scroller]);
        _frame = new Border
        {
            Width = PanelWidth,
            BorderThickness = PopupFrame.Edge,
            CornerRadius = PopupFrame.Radius,
            Focusable = true,
            Child = content,
        }.Themed(Border.BackgroundProperty, Palette.Menu).Themed(Border.BorderBrushProperty, Palette.MenuBorder);

        _frame.KeyDown += OnKey;
        Child = _frame;
        Opened += (_, _) => _frame.Focus();
    }

    /// <summary>
    ///  Gets whether the list says that some devices need the machine off, for the tour.
    /// </summary>
    internal bool ShowsAlert => _alert.IsVisible;

    /// <summary>
    ///  Opens the list.
    /// </summary>
    /// <param name="expansions">What can be added.</param>
    /// <param name="running">Whether the machine runs, so what needs it off can't be picked.</param>
    /// <param name="room">The height it has, before the window's zoom; a longer list scrolls.</param>
    internal void Open(IReadOnlyList<Expansion> expansions, bool running, double room)
    {
        _expansions = expansions;
        _running = running;
        _frame.MaxHeight = Math.Max(160, room);
        ShowDevices();
        IsOpen = true;
    }

    /// <summary>
    ///  Picks a device in the first list by its name, for the tour.
    /// </summary>
    /// <param name="label">The name.</param>
    internal void Pick(string label)
    {
        if (_expansions.FirstOrDefault(expansion => expansion.Label == label) is { } expansion) { Pick(expansion); }
    }

    /// <summary>
    ///  Picks a device in the first list, as a click on it does.
    /// </summary>
    /// <param name="expansion">The device.</param>
    internal void Pick(Expansion expansion)
    {
        if (expansion.Unavailable is not null || (_running && expansion.OffOnly)) { return; }
        if (expansion.OnlyPlace is { } only)
        {
            Add(expansion, only);
            return;
        }

        ShowPlaces(expansion);
    }

    /// <summary>
    ///  Picks a place in the list a device opened, as a click on it does: one that has places of its own, as a printer
    ///  that fits a port and a card, asks which.
    /// </summary>
    /// <param name="label">The place's name.</param>
    internal void PickPlace(string label)
    {
        if (_shown is not { } expansion) { return; }
        IReadOnlyList<ExpansionPlace> places = _asked?.Places ?? expansion.Places;
        if (places.FirstOrDefault(place => place.Label == label && !place.Taken) is { } place)
        {
            Pick(expansion, place);
        }
    }

    private void Pick(Expansion expansion, ExpansionPlace place)
    {
        if (place.Places.Count == 0)
        {
            Add(expansion, place);
            return;
        }

        ShowPlaces(expansion, place);
    }

    private void GoBack()
    {
        if (_asked is { } asked && _shown is { } expansion)
        {
            ShowPlaces(expansion, from: asked);
            return;
        }

        ShowDevices();
    }

    private void Add(Expansion expansion, ExpansionPlace place)
    {
        IsOpen = false;
        _add(expansion, place);
    }

    private void Clear(string title, bool back)
    {
        _title.Text = title;
        AutomationProperties.SetName(_frame, title);
        _back.IsVisible = back;
        _list.Children.Clear();
        _rows.Clear();
        _at = -1;
        _scroller.Offset = default;
    }

    private void ShowDevices()
    {
        Expansion? before = _shown;
        _shown = null;
        _asked = null;
        Clear("Add an Expansion", back: false);
        _alert.IsVisible = _running && _expansions.Any(expansion => expansion.OffOnly);
        string? group = null;
        int start = -1;
        foreach (Expansion expansion in _expansions)
        {
            if (expansion.Group != group)
            {
                group = expansion.Group;
                AddHeading(group);
            }

            bool off = expansion.Unavailable is not null || (_running && expansion.OffOnly);
            if (expansion == before && !off) { start = _rows.Count; }
            AddRow(
                expansion.Label,
                expansion.Detail,
                expansion.Unavailable,
                more: expansion.Unavailable is null && expansion.OnlyPlace is null,
                off ? null : () => Pick(expansion));
        }

        Select(start >= 0 ? start : _rows.FindIndex(row => row.Press is not null));
    }

    // Where a device goes or which kind it is, or, when one of those was asked about, where that goes.
    private void ShowPlaces(Expansion expansion, ExpansionPlace? asked = null, ExpansionPlace? from = null)
    {
        _shown = expansion;
        _asked = asked;
        Clear(asked?.Label ?? expansion.Label, back: true);
        _alert.IsVisible = false;
        string? group = null;
        int start = -1;
        foreach (ExpansionPlace place in asked?.Places ?? expansion.Places)
        {
            if (place.Group is not null && place.Group != group) { AddHeading(place.Group); }
            group = place.Group;
            if (from is null ? place.Suggested : place == from) { start = _rows.Count; }
            AddRow(
                place.Label,
                place.Detail,
                place.Suggested ? "suggested" : place.Taken && place.Value is not null ? "added" : null,
                more: place.Places.Count != 0,
                place.Taken ? null : () => Pick(expansion, place));
        }

        Select(start >= 0 ? start : _rows.FindIndex(row => row.Press is not null));
        if (from is not null && _at >= 0) { _rows[_at].Row.BringIntoView(); }
    }

    private void AddHeading(string text) => _list.Children.Add(new TextBlock
    {
        Text = text,
        FontSize = 12,
        Margin = new Thickness(12, _list.Children.Count == 0 ? 4 : 10, 12, 2),
    }.Themed(TextBlock.ForegroundProperty, Palette.PickerGroup));

    private void AddRow(string label, string? detail, string? note, bool more, Action? press)
    {
        StackPanel text = new() { VerticalAlignment = VerticalAlignment.Center };
        text.Children.Add(new TextBlock { Text = label, FontSize = 13, TextTrimming = TextTrimming.CharacterEllipsis });
        if (!string.IsNullOrEmpty(detail))
        {
            text.Children.Add(new TextBlock
            {
                Text = detail,
                FontSize = 12,
                Opacity = 0.7,
                TextWrapping = TextWrapping.Wrap,
            });
        }

        DockPanel content = new();
        Control? end = null;
        if (more)
        {
            end = Codicon.Create("chevron-right");
        }
        else if (note is not null)
        {
            end = new TextBlock
            {
                Text = note,
                FontSize = 12,
                Opacity = 0.7,
                VerticalAlignment = VerticalAlignment.Center,
            };
        }

        if (end is not null)
        {
            end.Margin = new Thickness(10, 0, 0, 0);
            DockPanel.SetDock(end, Dock.Right);
            content.Children.Add(end);
        }

        content.Children.Add(text);
        content.Opacity = press is null ? 0.45 : 1;
        Border row = new()
        {
            Padding = new Thickness(12, 5),
            Background = Brushes.Transparent,
            Child = content,
        };

        string spoken = string.Join(", ", new[] { label, detail, note }.Where(part => !string.IsNullOrEmpty(part)));
        AutomationProperties.SetName(row, press is null ? $"{spoken}, unavailable" : spoken);
        int at = _rows.Count;
        _rows.Add((row, press));
        _list.Children.Add(row);
        if (press is null) { return; }
        row.PointerEntered += (_, _) => Select(at);
        row.PointerPressed += (_, e) =>
        {
            if (!e.GetCurrentPoint(row).Properties.IsLeftButtonPressed) { return; }
            e.Handled = true;
            press();
        };
    }

    private void Select(int at)
    {
        _at = at;
        for (int index = 0; index < _rows.Count; index++)
        {
            Border row = _rows[index].Row;
            bool on = index == at;
            if (on)
            {
                row.Themed(Border.BackgroundProperty, Palette.ListSelection);
            }
            else
            {
                row.Themed(Border.BackgroundProperty, Palette.Clear);
            }

            foreach (TextBlock text in Texts(row.Child))
            {
                text.Themed(TextBlock.ForegroundProperty, on ? Palette.ListSelectionText : Palette.Text);
            }
        }
    }

    // The row's own text and its chevron, which is the icon font's text.
    private static IEnumerable<TextBlock> Texts(Control? control) => control switch
    {
        TextBlock text => [text],
        Panel panel => panel.Children.SelectMany(Texts),
        _ => [],
    };

    private void OnKey(object? sender, KeyEventArgs e)
    {
        switch (e.Key)
        {
            case Key.Down:
            case Key.Up:
                int step = e.Key == Key.Down ? 1 : -1;
                int next = _at + step;
                while (next >= 0 && next < _rows.Count && _rows[next].Press is null) { next += step; }
                if (next < 0 || next >= _rows.Count) { break; }
                Select(next);
                _rows[next].Row.BringIntoView();
                break;
            case Key.Enter:
            case Key.Right when _shown is null || (_asked is null && _shown.Places.Any(place => place.Places.Count != 0)):
                if (_at >= 0) { _rows[_at].Press?.Invoke(); }
                break;
            case Key.Back when _shown is not null:
            case Key.Left when _shown is not null:
                GoBack();
                break;
            case Key.Escape:
                IsOpen = false;
                break;
            default:
                return;
        }

        e.Handled = true;
    }
}