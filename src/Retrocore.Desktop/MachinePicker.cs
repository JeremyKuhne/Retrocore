// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;

namespace Retrocore.Desktop;

/// <summary>
///  Picks a machine: a search box over the groups, with the machines used lately first, and the chosen group's machines
///  beside them. A machine's versions are buttons on its row, and the selected one's full description is at the bottom.
/// </summary>
internal sealed class MachinePicker
{
    private const string Lately = "Recent";
    private const double Width = 700;
    private const double GroupWidth = 200;

    // Below this width, in a narrow or zoomed window, the column of groups is narrower and versions go under their
    // machine: the PET 4032's name and its two keyboards no longer fit on one line.
    private const double NarrowWidth = 640;
    private const double NarrowGroupWidth = 128;
    private const double BodyHeight = 396;

    // What the title, the search box and the description take, for a window too low for the whole list.
    private const double AroundBody = 130;

    private readonly TaskCompletionSource<CatalogMachine?> _done = new();
    private readonly Panel _layer;
    private readonly Grid _host;
    private readonly IInputElement? _before;
    private readonly bool _narrow;
    private readonly CatalogMachine? _current;
    private readonly IReadOnlyList<(PickerMachine Machine, int Variant)> _recent;
    private readonly TextBox _filter;
    private readonly StackPanel _groups = new() { Margin = new Thickness(0, 6) };
    private readonly StackPanel _list = new() { Margin = new Thickness(0, 6) };
    private readonly ScrollViewer _scroller;
    private readonly TextBlock _detail;
    private readonly List<(string Name, Border Row)> _groupRows = [];
    private readonly List<MachinePickerRow> _shown = [];
    private string _group;
    private int _focused = -1;

    private MachinePicker(Panel layer, string title, CatalogMachine? current, IReadOnlyList<CatalogMachine> recent)
    {
        _layer = layer;
        _current = current;
        _recent = MachineDirectory.Recent(recent);
        _before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();

        // With fewer than two machines used lately, a group's give more to choose from: the shown machine's group, or
        // the first when the catalog lacks the machine shown.
        _group = MachineDirectory.Groups[0];
        if (_recent.Count > 1)
        {
            _group = Lately;
        }
        else if (current is not null)
        {
            _group = MachineDirectory.Find(current).Machine.Group;
        }

        double width = Math.Clamp(layer.Bounds.Width - 32, 200, Width);
        _narrow = width < NarrowWidth;
        _filter = new()
        {
            PlaceholderText = "Search machines, such as c64, mac plus or z80",
            FontSize = 13,
            MinHeight = 26,
            Height = 26,
            Padding = new Thickness(6, 3),
            CornerRadius = new CornerRadius(2),
            BorderThickness = new Thickness(1),
            Margin = new Thickness(6, 0, 6, 6),
            VerticalContentAlignment = VerticalAlignment.Center,
        };

        AutomationProperties.SetName(_filter, title);
        _scroller = new()
        {
            Content = _list,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        };

        ScrollViewer groups = new()
        {
            Content = _groups,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        };

        Border side = new Border
        {
            BorderThickness = new Thickness(0, 0, 1, 0),
            Child = groups,
        }.Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Grid body = new()
        {
            ColumnDefinitions = [new ColumnDefinition(new GridLength(_narrow ? NarrowGroupWidth : GroupWidth)), new ColumnDefinition(GridLength.Star)],
            Height = Math.Clamp(layer.Bounds.Height - AroundBody, 3 * MachinePickerRow.Height, BodyHeight),
            Children = { side, _scroller },
        };

        Grid.SetColumn(_scroller, 1);
        _detail = new TextBlock
        {
            FontSize = 12,
            Height = 34,
            TextWrapping = TextWrapping.Wrap,
            TextTrimming = TextTrimming.CharacterEllipsis,
            Margin = new Thickness(12, 6, 12, 0),
        }.Themed(TextBlock.ForegroundProperty, Palette.Dim);

        Border frame = new Border
        {
            Width = width,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 8, 0, 0),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(0, 0, 0, 6),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            ClipToBounds = true,
            Child = new StackPanel
            {
                Children =
                {
                    new TextBlock
                    {
                        Text = title,
                        FontSize = 13,
                        HorizontalAlignment = HorizontalAlignment.Center,
                        Margin = new Thickness(0, 6, 0, 6),
                    }.Themed(TextBlock.ForegroundProperty, Palette.Text),
                    _filter,
                    new Border
                    {
                        BorderThickness = new Thickness(0, 1),
                        Child = body,
                    }.Themed(Border.BorderBrushProperty, Palette.WidgetBorder),
                    _detail,
                },
            },
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        // A click outside the box dismisses it, as the quick pick's does.
        Border shade = new() { Background = Brushes.Transparent };
        shade.PointerPressed += (_, e) =>
        {
            e.Handled = true;
            Close(picked: null);
        };

        _host = new() { Children = { shade, frame } };
        if (_recent.Count != 0) { AddGroup(Lately, _recent.Count); }
        foreach (string group in MachineDirectory.Groups)
        {
            AddGroup(group, MachineDirectory.Machines.Count(machine => machine.Group == group));
        }

        // TextChanged comes later, by when a group clicked would have been shown over what the search found.
        _filter.PropertyChanged += (_, e) =>
        {
            if (e.Property == TextBox.TextProperty) { Fill(); }
        };

        _filter.AddHandler(InputElement.KeyDownEvent, OnKey, Avalonia.Interactivity.RoutingStrategies.Tunnel);
    }

    private string Query => _filter.Text?.Trim() ?? "";

    /// <summary>
    ///  Shows the picker and waits for a choice.
    /// </summary>
    /// <param name="layer">The window's overlay layer.</param>
    /// <param name="title">The title.</param>
    /// <param name="current">The machine shown, which has a check, or null.</param>
    /// <param name="recent">The machines used lately, the latest first.</param>
    /// <returns>The machine picked, or null when dismissed.</returns>
    internal static Task<CatalogMachine?> Show(
        Panel layer,
        string title,
        CatalogMachine? current,
        IReadOnlyList<CatalogMachine> recent)
    {
        MachinePicker picker = new(layer, title, current, recent);
        layer.Children.Add(picker._host);
        picker.Fill();
        Dispatcher.UIThread.Post(() => picker._filter.Focus(), DispatcherPriority.Input);
        return picker._done.Task;
    }

    private void Close(CatalogMachine? picked)
    {
        if (_done.Task.IsCompleted) { return; }
        _layer.Children.Remove(_host);
        _before?.Focus();
        _done.SetResult(picked);
    }

    private void AddGroup(string name, int count)
    {
        TextBlock label = new TextBlock
        {
            Text = name,
            FontSize = 13,
            VerticalAlignment = VerticalAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        TextBlock number = new TextBlock
        {
            Text = $"{count}",
            FontSize = 12,
            VerticalAlignment = VerticalAlignment.Center,
        }.Themed(TextBlock.ForegroundProperty, Palette.Dim);

        DockPanel.SetDock(number, Dock.Right);
        Border row = new()
        {
            Height = 26,
            Padding = new Thickness(8, 0),
            Margin = new Thickness(6, 0),
            CornerRadius = new CornerRadius(3),
            Background = Brushes.Transparent,
            Child = new DockPanel { Children = { number, label } },
        };

        AutomationProperties.SetName(row, name);
        row.PointerEntered += (_, _) => PaintGroups();
        row.PointerExited += (_, _) => PaintGroups();
        row.PointerPressed += (_, e) =>
        {
            if (!e.GetCurrentPoint(row).Properties.IsLeftButtonPressed) { return; }
            e.Handled = true;
            ShowGroup(name, last: false);
            _filter.Focus();
        };

        _groupRows.Add((name, row));
        _groups.Children.Add(row);
    }

    // A group's machines, in place of what a search found, from its first or its last.
    private void ShowGroup(string name, bool last)
    {
        _group = name;
        if (Query.Length != 0)
        {
            // Changing the text fills the list.
            _filter.Text = "";
        }
        else
        {
            Fill();
        }

        Focus(last ? _shown.Count - 1 : 0);
    }

    // The group before or after the one shown, or false at either end.
    private bool StepGroup(int step, bool last)
    {
        int next = _groupRows.FindIndex(row => row.Name == _group) + step;
        if (next < 0 || next >= _groupRows.Count) { return false; }
        ShowGroup(_groupRows[next].Name, last);
        return true;
    }

    private void Fill()
    {
        bool searching = Query.Length != 0;
        IEnumerable<(PickerMachine Machine, int Variant)> rows = searching
            ? MachineDirectory.Search(Query)
            : _group == Lately
                ? _recent
                : MachineDirectory.Machines.Where(machine => machine.Group == _group).Select(machine => (machine, Usual(machine)));

        _list.Children.Clear();
        _shown.Clear();
        _scroller.Offset = default;
        foreach ((PickerMachine machine, int variant) in rows)
        {
            MachinePickerRow row = new(machine, variant, _current, showGroup: searching || _group == Lately, _narrow, Close, Describe);
            _shown.Add(row);
            _list.Children.Add(row.View);
        }

        _focused = -1;
        PaintGroups();
        if (_shown.Count == 0)
        {
            Describe(machine: null);
            return;
        }

        int current = searching ? -1 : _shown.FindIndex(entry => entry.Chosen == _current);
        Focus(Math.Max(current, 0));
    }

    // The version a row starts out with: the machine shown, if it is one of them, or the first.
    private int Usual(PickerMachine machine) =>
        Math.Max(0, machine.Variants.ToList().FindIndex(variant => variant.Machine == _current));

    private void Focus(int index)
    {
        if (index < 0 || index >= _shown.Count) { return; }
        _focused = index;
        for (int at = 0; at < _shown.Count; at++) { _shown[at].Selected = at == index; }
        Describe(_shown[index].Chosen);
        // A row just listed has no place to scroll to before it is laid out.
        _host.UpdateLayout();
        _shown[index].View.BringIntoView();
    }

    // The machine under the pointer, or the selected one, in full at the bottom.
    private void Describe(CatalogMachine? machine) =>
        _detail.Text = (machine ?? (_focused >= 0 ? _shown[_focused].Chosen : null)) is { } described
            ? $"{described.Label}: {described.Detail}"
            : "No machine matches.";

    private void PaintGroups()
    {
        foreach ((string name, Border row) in _groupRows)
        {
            if (Query.Length == 0 && name == _group)
            {
                row.Themed(Border.BackgroundProperty, Palette.ListInactiveSelection);
            }
            else if (row.IsPointerOver)
            {
                row.Themed(Border.BackgroundProperty, Palette.ListHover);
            }
            else
            {
                row.Themed(Border.BackgroundProperty, Palette.Clear);
            }
        }
    }

    // Another version of the selected machine, while the caret is at the end of what was typed.
    private bool StepVersion(int step) => _focused >= 0
        && _filter.SelectionStart == _filter.SelectionEnd
        && _filter.CaretIndex == (_filter.Text?.Length ?? 0)
        && _shown[_focused].Step(step);

    // Up and Down go through the machines, on into the next group's; Tab and the page keys go from group to group,
    // though in what a search found the page keys go by rows and Tab does nothing. Left and Right
    // choose a version while the caret is at the end of what was typed, and move the caret otherwise.
    private void OnKey(object? sender, KeyEventArgs e)
    {
        bool searching = Query.Length != 0;
        switch (e.Key)
        {
            case Key.Down:
                if (_focused < _shown.Count - 1) { Focus(_focused + 1); }
                else if (!searching) { StepGroup(1, last: false); }
                break;
            case Key.Up:
                if (_focused > 0) { Focus(_focused - 1); }
                else if (!searching) { StepGroup(-1, last: true); }
                break;
            case Key.Tab when e.KeyModifiers is KeyModifiers.None or KeyModifiers.Shift:
                // The box keeps the keyboard, rather than give it to the window under it.
                if (!searching) { StepGroup(e.KeyModifiers == KeyModifiers.Shift ? -1 : 1, last: false); }
                break;
            case Key.PageDown when searching:
                Focus(Math.Min(_focused + 8, _shown.Count - 1));
                break;
            case Key.PageUp when searching:
                Focus(Math.Max(_focused - 8, 0));
                break;
            case Key.PageDown:
                StepGroup(1, last: false);
                break;
            case Key.PageUp:
                StepGroup(-1, last: false);
                break;
            case Key.Left or Key.Right when e.KeyModifiers == KeyModifiers.None && StepVersion(e.Key == Key.Left ? -1 : 1):
                Describe(machine: null);
                break;
            case Key.Enter:
                if (_focused >= 0) { Close(_shown[_focused].Chosen); }
                break;
            case Key.Escape:
                Close(picked: null);
                break;
            default:
                return;
        }

        e.Handled = true;
    }
}