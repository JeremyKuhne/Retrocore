// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A list of folders in the settings: each with its name, its place and a button that takes it off the list, and a row
///  under them that adds one. When their order matters they are numbered, and are dragged into another; Alt+Up, Alt+Down
///  and the context menu move them too.
/// </summary>
internal sealed class FolderList : Border
{
    private const double RowHeight = 42;

    // How far the pointer goes before a press is a drag.
    private const double DragStart = 4;

    private readonly StackPanel _rows = new();
    private readonly Border _line = new()
    {
        Height = 2,
        IsVisible = false,
        IsHitTestVisible = false,
        VerticalAlignment = VerticalAlignment.Top,
    };

    // Each row's Make Default or other choice, which shows while the row is under the pointer or selected.
    private readonly Dictionary<int, FlatButton> _quiet = [];

    private readonly TextBlock _addLabel = Line("Add Folder...", 13);
    private readonly FlatButton _add;
    private IReadOnlyList<FolderItem> _folders = [];
    private string? _selected;
    private double? _pressedAt;
    private bool _dragging;

    /// <summary>
    ///  Creates an empty list.
    /// </summary>
    /// <param name="name">Its name, for a screen reader.</param>
    /// <param name="addTip">The tooltip of the row that adds a folder.</param>
    internal FolderList(string name, string addTip)
    {
        Width = 336;
        Margin = new Thickness(20, 4, 12, 4);
        HorizontalAlignment = HorizontalAlignment.Left;
        BorderThickness = new Thickness(1);
        CornerRadius = new CornerRadius(3);
        ClipToBounds = true;
        Focusable = true;
        Background = Brushes.Transparent;
        this.Themed(BorderBrushProperty, Palette.WidgetBorder);
        _line.Themed(BackgroundProperty, Palette.Focus);
        AutomationProperties.SetName(this, name);

        StackPanel label = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Children = { Codicon.Create("add"), _addLabel },
        };

        _add = new(label, "Add Folder...", rest: null, Palette.ListHover)
        {
            Height = 30,
            Padding = new Thickness(7, 0),
        };

        ToolTip.SetTip(_add, addTip);
        _add.Click += (_, _) => Add?.Invoke();
        Panel folders = new() { Children = { _rows, _line } };
        StackPanel all = new();
        all.Children.AddRange([folders, _add]);
        Child = all;

        GotFocus += (_, _) =>
        {
            _selected ??= _folders.Count == 0 ? null : _folders[0].Path;
            Paint();
        };

        LostFocus += (_, _) => Paint();
        PointerPressed += OnPressed;
        PointerMoved += OnMoved;
        PointerReleased += OnReleased;
        PointerCaptureLost += (_, _) => EndDrag();
        KeyDown += OnKey;
    }

    /// <summary>
    ///  Gets or sets what the row under the folders does.
    /// </summary>
    internal Action? Add { get; set; }

    /// <summary>
    ///  Gets or sets whether the row that adds one shows, as it doesn't where a section's button does the same.
    /// </summary>
    internal bool HasAddRow
    {
        get => _add.IsVisible;
        set => _add.IsVisible = value;
    }

    /// <summary>
    ///  Gets or sets what the row under the folders says.
    /// </summary>
    internal string AddLabel
    {
        get => _addLabel.Text ?? "";
        set
        {
            _addLabel.Text = value;
            AutomationProperties.SetName(_add, value);
        }
    }

    /// <summary>
    ///  Gets or sets what else can be done with a folder, whose button shows while the row is under the pointer or
    ///  selected; or null when there is nothing.
    /// </summary>
    internal Func<FolderItem, TreeAction?>? Choice { get; set; }

    /// <summary>
    ///  Gets or sets what shows a folder in the system's file manager.
    /// </summary>
    internal Action<FolderItem>? Open { get; set; }

    /// <summary>
    ///  Gets or sets what takes a folder off the list.
    /// </summary>
    internal Action<FolderItem>? Remove { get; set; }

    /// <summary>
    ///  Gets or sets what moves a folder by a number of places, up when negative, or null when their order doesn't matter.
    /// </summary>
    internal Action<FolderItem, int>? Move { get; set; }

    /// <summary>
    ///  Gets or sets what makes a folder the default one, or null when none is.
    /// </summary>
    internal Action<FolderItem>? MakeDefault { get; set; }

    /// <summary>
    ///  Shows folders, keeping the one selected.
    /// </summary>
    /// <param name="folders">The folders.</param>
    internal void Show(IReadOnlyList<FolderItem> folders)
    {
        EndDrag();
        if (_folders.SequenceEqual(folders) && Choice is null) { return; }
        int at = Selected;
        _folders = folders;

        // With the one selected gone, the one in its place is.
        if (Selected < 0)
        {
            _selected = at < 0 || folders.Count == 0 ? null : folders[Math.Min(at, folders.Count - 1)].Path;
        }

        _rows.Children.Clear();
        _quiet.Clear();
        for (int index = 0; index < folders.Count; index++) { _rows.Children.Add(Row(folders[index], index)); }
        Paint();
    }

    /// <summary>
    ///  Gets how many places a folder dragged from one row to a height in the list moves.
    /// </summary>
    /// <param name="from">The row it is dragged from.</param>
    /// <param name="y">The pointer's height in the list.</param>
    /// <param name="count">The number of rows.</param>
    /// <returns>The places, up when negative.</returns>
    internal static int Places(int from, double y, int count)
    {
        int gap = Gap(y, count);
        return (gap > from ? gap - 1 : gap) - from;
    }

    // The gap between rows nearest a height, 0 above the first.
    private static int Gap(double y, int count) => Math.Clamp((int)Math.Round(y / RowHeight), 0, count);

    private int Selected => _folders.ToList().FindIndex(folder => folder.Path == _selected);

    private bool Ordered => Move is not null && _folders.Count > 1;

    private static TextBlock Line(string text, double size) => new TextBlock
    {
        Text = text,
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private Border Row(FolderItem folder, int index)
    {
        DockPanel content = new() { LastChildFill = true };
        if (Ordered)
        {
            Control grip = Codicon.Create("gripper", Palette.Dim);
            grip.Margin = new Thickness(0, 0, 4, 0);
            Place(grip, Dock.Left);
            TextBlock number = Line($"{index + 1}", 13);
            number.Width = 18;
            number.Opacity = 0.7;
            Place(number, Dock.Left);
        }
        else
        {
            Control icon = Codicon.Create(folder.Missing ? "warning" : "folder");
            icon.Margin = new Thickness(0, 0, 8, 0);
            Place(icon, Dock.Left);
        }

        if (Remove is { } remove && !folder.IsDefault)
        {
            FlatButton close = FlatButton.Icon("close", "Remove from List");
            close.Click += (_, _) => remove(folder);
            Place(close, Dock.Right);
        }

        if (Choice?.Invoke(folder) is { } choice)
        {
            Quiet(choice.Title, Tip.OfTitle(choice.Title), choice.Run);
        }
        else if (MakeDefault is { } makeDefault && !folder.IsDefault)
        {
            Quiet("Make Default", "New machines go in the default folder", () => makeDefault(folder));
        }

        void Quiet(string label, string tip, Action act)
        {
            FlatButton button = new(Line(label, 12), tip, rest: null, Palette.ToolbarHover)
            {
                Height = 22,
                Padding = new Thickness(6, 0),
                CornerRadius = new CornerRadius(5),
                Focusable = false,
            };

            AutomationProperties.SetName(button, label);
            button.Click += (_, _) => act();
            button.IsVisible = false;
            _quiet[index] = button;
            Place(button, Dock.Right);
        }

        StackPanel title = new() { Orientation = Orientation.Horizontal, Spacing = 6 };
        title.Children.Add(Line(folder.Name, 13));
        if (folder.Note is { } note)
        {
            TextBlock said = Line(note, 12);
            said.Opacity = 0.7;
            title.Children.Add(said);
        }

        TextBlock place = Line(folder.Detail ?? Options.Shorten(folder.Path), 12);
        place.Opacity = 0.7;
        StackPanel text = new() { VerticalAlignment = VerticalAlignment.Center };
        text.Children.AddRange([title, place]);
        content.Children.Add(text);

        Border row = new()
        {
            Height = RowHeight,
            Padding = new Thickness(8, 0, 4, 0),
            Child = content,
            ContextMenu = ViewTree.Menu(Actions(folder, index)),
        };

        string?[] parts = [Ordered ? $"{index + 1}" : null, folder.Name, folder.Note, folder.Detail ?? folder.Path];
        AutomationProperties.SetName(row, string.Join(", ", parts.OfType<string>()));
        Tip.Set(row, Tip.Escape(folder.Detail ?? folder.Path));
        row.PointerEntered += (_, _) => Paint();
        row.PointerExited += (_, _) => Paint();
        return row;

        void Place(Control control, Dock side)
        {
            control.VerticalAlignment = VerticalAlignment.Center;
            DockPanel.SetDock(control, side);
            content.Children.Add(control);
        }
    }

    // What can be done with a folder, for its menu.
    private IReadOnlyList<IReadOnlyList<TreeAction>> Actions(FolderItem folder, int index)
    {
        List<TreeAction> change = [];
        if (Ordered && Move is { } move)
        {
            if (index > 0)
            {
                change.Add(new(Icon: null, "Move Up", () => move(folder, -1), new KeyGesture(Key.Up, KeyModifiers.Alt)));
            }

            if (index < _folders.Count - 1)
            {
                change.Add(new(Icon: null, "Move Down", () => move(folder, 1), new KeyGesture(Key.Down, KeyModifiers.Alt)));
            }
        }

        if (Choice?.Invoke(folder) is { } choice) { change.Add(choice); }
        if (!folder.IsDefault)
        {
            if (MakeDefault is { } makeDefault)
            {
                change.Add(new(Icon: null, "Make Default", () => makeDefault(folder)));
            }

            if (Remove is { } remove)
            {
                change.Add(new(Icon: null, "Remove from List", () => remove(folder), new KeyGesture(Key.Delete)));
            }
        }

        return Path.IsPathFullyQualified(folder.Path)
            ? [[new(Icon: null, "Open Folder", () => Open?.Invoke(folder))], change]
            : [change];
    }

    private void Paint()
    {
        int selected = Selected;
        for (int index = 0; index < _rows.Children.Count; index++)
        {
            Border row = (Border)_rows.Children[index];
            bool chosen = index == selected && IsFocused;
            bool lit = chosen || row.IsPointerOver;
            if (lit)
            {
                row.Themed(BackgroundProperty, chosen ? Palette.ListInactiveSelection : Palette.ListHover);
            }
            else
            {
                row.Themed(Border.BackgroundProperty, Palette.Clear);
            }

            row.Opacity = _dragging && index == selected ? 0.5 : 1;

            if (_quiet.TryGetValue(index, out FlatButton? button)) { button.IsVisible = lit; }
        }
    }

    private void OnPressed(object? sender, PointerPressedEventArgs e)
    {
        double y = e.GetPosition(_rows).Y;
        int index = (int)(y / RowHeight);
        if (y < 0 || index >= _folders.Count) { return; }
        _selected = _folders[index].Path;
        Focus(NavigationMethod.Pointer);
        Paint();
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        e.Handled = true;
        if (!Ordered) { return; }
        _pressedAt = y;
        e.Pointer.Capture(this);
    }

    private void OnMoved(object? sender, PointerEventArgs e)
    {
        if (_pressedAt is not { } start) { return; }
        double y = e.GetPosition(_rows).Y;
        if (!_dragging && Math.Abs(y - start) < DragStart) { return; }
        if (!_dragging)
        {
            _dragging = true;
            Paint();
        }

        // No line where dropping it moves nothing.
        int count = _folders.Count;
        _line.IsVisible = Places(Selected, y, count) != 0;
        double top = Math.Clamp((Gap(y, count) * RowHeight) - 1, 0, (count * RowHeight) - 2);
        _line.Margin = new Thickness(0, top, 0, 0);
    }

    private void OnReleased(object? sender, PointerReleasedEventArgs e)
    {
        if (_pressedAt is null) { return; }
        int by = _dragging ? Places(Selected, e.GetPosition(_rows).Y, _folders.Count) : 0;
        EndDrag();
        e.Pointer.Capture(control: null);
        MoveSelected(by);
    }

    private void EndDrag()
    {
        _pressedAt = null;
        _line.IsVisible = false;
        if (!_dragging) { return; }
        _dragging = false;
        Paint();
    }

    private void MoveSelected(int by)
    {
        int at = Selected;
        if (by != 0 && at >= 0 && at + by >= 0 && at + by < _folders.Count) { Move?.Invoke(_folders[at], by); }
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (!IsFocused) { return; }

        // The folder being dragged stays the one selected, so while the button is down only Esc does anything.
        if (_pressedAt is not null)
        {
            if (e.Key == Key.Escape) { EndDrag(); }
            e.Handled = true;
            return;
        }

        int at = Selected;
        int by = e.Key switch
        {
            Key.Up => -1,
            Key.Down => 1,
            _ => 0,
        };

        if (by != 0 && e.KeyModifiers == KeyModifiers.Alt)
        {
            MoveSelected(by);
        }
        else if (by != 0 && e.KeyModifiers == KeyModifiers.None && _folders.Count != 0)
        {
            _selected = _folders[Math.Clamp(at + by, 0, _folders.Count - 1)].Path;
            Paint();
        }
        else if (e.Key == Key.Delete && at >= 0 && !_folders[at].IsDefault)
        {
            Remove?.Invoke(_folders[at]);
        }
        else if (at >= 0 && (e.Key == Key.Apps || e is { Key: Key.F10, KeyModifiers: KeyModifiers.Shift }))
        {
            _rows.Children[at].ContextMenu?.Open(_rows.Children[at]);
        }
        else
        {
            return;
        }

        e.Handled = true;
    }
}