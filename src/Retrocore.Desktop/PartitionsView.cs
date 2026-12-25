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
using Retrocore.Hosting;
using Retrocore.Media.Partitions;

namespace Retrocore.Desktop;

/// <summary>
///  A hard disk's partitions over the media window: the disk to scale, the list of them, and what can be done with the
///  selected one. It only asks for each change (<see cref="Asked"/>, <see cref="Resized"/>), and shows the disk again
///  once that is made.
/// </summary>
internal sealed class PartitionsView : Grid
{
    private const double BoxWidth = 880;
    private const string Columns = "36,150,150,90,90,*";

    private readonly TextBlock _title = new()
    {
        FontSize = 15, FontWeight = FontWeight.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly TextBlock _scheme = new()
    {
        FontSize = 12, VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(12, 0)
    };

    private readonly TextBlock _said = new()
    {
        FontSize = 12, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 8, 0, 0)
    };

    private readonly StackPanel _rows = new();
    private readonly Border _list;
    private readonly Dictionary<PartitionAction, FlatButton> _buttons = [];
    private IReadOnlyList<(BlockRun Blocks, Partition? Partition)> _parts = [];
    private PartitionedDisk? _disk;
    private string _advice = "";
    private int _selected;

    /// <summary>
    ///  Makes the list, with no disk yet.
    /// </summary>
    /// <param name="layer">The window's overlay layer, which it goes on.</param>
    internal PartitionsView(Panel layer)
    {
        _title.Themed(TextBlock.ForegroundProperty, Palette.Text);
        _scheme.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        _said.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        Bar.Themed(PartitionBar.SelectionProperty, Palette.Focus);
        Bar.Themed(PartitionBar.LineProperty, Palette.Dim);
        Bar.Themed(PartitionBar.TextProperty, Palette.Text);
        Bar.Themed(PartitionBar.DimProperty, Palette.Dim);
        Bar.Chosen += (_, index) =>
        {
            Select(index);
            FocusList();
        };

        Bar.Resized += (_, length) => Resized?.Invoke(this, length);
        Bar.Dragged += (_, length) => _said.Text = length is { } blocks ? $"{PartitionSize.Text(blocks)}. Let go to resize the partition." : _advice;

        // A screen reader reads the list, which says all that the bar shows.
        AutomationProperties.SetAccessibilityView(Bar, AccessibilityView.Raw);
        _list = new Border
        {
            Focusable = true,
            BorderThickness = new Thickness(1),
            Child = new ScrollViewer
            {
                MaxHeight = 260, Content = _rows
            }
        };

        _list.GotFocus += (_, _) => Paint();
        _list.LostFocus += (_, _) => Paint();
        FlatButton close = FlatButton.Icon("close", "Close (Escape)");
        close.Click += (_, _) => Ask(PartitionAction.Close);
        DockPanel head = new() { Margin = new Thickness(0, 0, 0, 12) };
        DockPanel.SetDock(close, Dock.Right);
        DockPanel.SetDock(_scheme, Dock.Right);
        head.Children.AddRange([close, _scheme, _title]);

        StackPanel left = Row(
            (PartitionAction.Add, "Add…", "Make a partition in free space (Insert)"),
            (PartitionAction.Resize, "Resize…", "Move the partition's end, and keep its files"),
            (PartitionAction.Move, "Move…", "Move the partition, as it is, to another place"),
            (PartitionAction.Format, "Format…", "Give the partition an empty volume"),
            (PartitionAction.Delete, "Delete", "Delete the partition, whose space is free then (Delete)"),
            (PartitionAction.More, "More…", "Rename it, start from it, copy it out or in, and what else there is"));

        StackPanel right = Row(
            (PartitionAction.Undo, "Undo", "Take the last change back (Ctrl+Z)"),
            (PartitionAction.Save, "Save", "Save the image (Ctrl+S)"));

        DockPanel buttons = new() { Margin = new Thickness(0, 12, 0, 0) };
        DockPanel.SetDock(right, Dock.Right);
        buttons.Children.AddRange([right, left]);

        StackPanel body = new();
        body.Children.AddRange([head, Bar, Line("No.", "Name", "Type", "First block", "Size", "Contents"), _list, _said, buttons]);
        Border box = new Border
        {
            Width = BoxWidth,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 48, 0, 0),
            Padding = new Thickness(16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = body,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Children.Add(new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) });
        Children.Add(box);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        KeyDown += OnKey;

        StackPanel Row(params ReadOnlySpan<(PartitionAction Action, string Text, string Tip)> actions)
        {
            StackPanel row = new()
            {
                Orientation = Orientation.Horizontal, Spacing = 8
            };

            foreach ((PartitionAction action, string text, string tip) in actions)
            {
                FlatButton button = FlatButton.Text(text, primary: action == PartitionAction.Save);
                AutomationProperties.SetName(button, tip);
                ToolTip.SetTip(button, tip);
                button.Click += (_, _) => Ask(action);
                _buttons[action] = button;
                row.Children.Add(button);
            }

            return row;
        }
    }

    /// <summary>
    ///  Raised for each thing asked for.
    /// </summary>
    internal event EventHandler<PartitionAction>? Asked;

    /// <summary>
    ///  Raised to give the selected partition a length, in blocks, as its end was dragged there.
    /// </summary>
    internal event EventHandler<int>? Resized;

    /// <summary>
    ///  Gets the disk to scale.
    /// </summary>
    internal PartitionBar Bar { get; } = new() { Height = 60 };

    /// <summary>
    ///  Gets the selected run of blocks, and its partition, or null when it is free.
    /// </summary>
    internal (BlockRun Blocks, Partition? Partition) Selected => _selected < _parts.Count ? _parts[_selected] : default;

    /// <summary>
    ///  Gets the fewest and the most blocks that the selected partition can have.
    /// </summary>
    internal (int Least, int Most) Lengths { get; private set; }

    /// <summary>
    ///  Gets the partitions and free space, in the order of their places, for the tour.
    /// </summary>
    internal IReadOnlyList<(BlockRun Blocks, Partition? Partition)> Parts => _parts;

    /// <summary>
    ///  Gets what is said under the list, for the tour.
    /// </summary>
    internal string Said => _said.Text ?? "";

    /// <summary>
    ///  Shows a disk.
    /// </summary>
    /// <param name="name">What it is called.</param>
    /// <param name="disk">The disk.</param>
    /// <param name="block">A block of what to select. The last one is, when there is no such block.</param>
    /// <param name="undo">The change that Undo takes back, or null.</param>
    /// <param name="isChanged">Whether it has changes to save.</param>
    internal void Show(string name, PartitionedDisk disk, int block, string? undo, bool isChanged)
    {
        _disk = disk;
        _title.Text = $"Partitions of {name}";
        _scheme.Text = $"{NameOf(disk.Scheme)}, {PartitionSize.Text(disk.Blocks)}";
        _parts =
        [
            .. disk.Partitions.Select(partition => (partition.Blocks, (Partition?)partition))
                .Concat(disk.Free.Select(run => (run, (Partition?)null)))
                .OrderBy(part => part.Item1.Start)
        ];

        IEnumerable<string> said = disk.Damage.Concat(disk.Faults).Concat(disk.Advice);
        if (disk.EditProblem is { } problem && disk.Damage.Count == 0) { said = said.Append(problem); }
        _advice = string.Join("\n", said);
        _said.Text = _advice;
        _rows.Children.Clear();
        foreach ((BlockRun blocks, Partition? partition) in _parts)
        {
            Border row = new()
            {
                Child = partition is null
                    ? Line("", "Free", "", $"{blocks.Start:N0}", PartitionSize.Text(blocks.Length), "")
                    : Line(
                        $"{partition.Number}",
                        partition.Name.Length == 0 && partition.Drive is { } drive ? $"{drive}:" : partition.Name,
                        partition.Type,
                        $"{blocks.Start:N0}",
                        PartitionSize.Text(blocks.Length),
                        Contents(partition))
            };

            int index = _rows.Children.Count;
            row.PointerPressed += (_, e) =>
            {
                Select(index);
                FocusList();
                e.Handled = true;
                if (e.ClickCount == 2) { Ask(partition is null ? PartitionAction.Add : PartitionAction.Resize); }
            };

            _rows.Children.Add(row);
        }

        _buttons[PartitionAction.Undo].Blocked = undo is null ? "There is no change to take back" : null;
        _buttons[PartitionAction.Save].Blocked = isChanged ? null : "There is no change to save";
        int found = _parts.ToList().FindIndex(part => block >= part.Blocks.Start && block < part.Blocks.End);
        Select(found < 0 ? _parts.Count - 1 : found);
    }

    /// <summary>
    ///  Selects a partition or free space.
    /// </summary>
    /// <param name="index">Its place in the list. One past an end is that end's.</param>
    internal void Select(int index)
    {
        if (_disk is not { } disk || _parts.Count == 0) { return; }
        _selected = Math.Clamp(index, 0, _parts.Count - 1);
        (BlockRun blocks, Partition? partition) = _parts[_selected];
        Lengths = (blocks.Length, blocks.Length);
        string? fixedSize = partition?.Volume is null
            ? "It has no volume that Retrocore reads"
            : "What is in it, and after it, leaves it no other size";

        if (disk.EditProblem is null && partition is { Role: PartitionRole.Volume })
        {
            try
            {
                Lengths = disk.Lengths(partition.Number);
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException)
            {
                fixedSize = exception.Message;
            }
        }

        if (Lengths.Least < Lengths.Most) { fixedSize = null; }
        string? own = partition switch
        {
            null => "Select a partition",
            _ when partition.Role == PartitionRole.Table => "The partition table is not changed by itself",
            _ when partition.Role == PartitionRole.Driver => "The disk's driver is not changed by itself. More… can put one on the disk",
            _ => null
        };

        Block(PartitionAction.Add, disk.Free.Count == 0 ? "The disk has no free space" : null);
        Block(PartitionAction.Resize, own ?? fixedSize);
        Block(PartitionAction.Move, own ?? (disk.Free.Count == 0 ? "The disk has no free space" : null));
        Block(PartitionAction.Format, own);
        Block(PartitionAction.Delete, own);
        Block(PartitionAction.More, why: null);
        Bar.Show(_parts, _selected, Lengths);
        AutomationProperties.SetName(_list, $"Partitions, {AutomationProperties.GetName(((Border)_rows.Children[_selected]).Child ?? _list)}");
        _rows.Children[_selected].BringIntoView();
        Paint();

        void Block(PartitionAction action, string? why) => _buttons[action].Blocked = disk.EditProblem ?? why;
    }

    /// <summary>
    ///  Gives the list the keyboard.
    /// </summary>
    internal void FocusList() => Dispatcher.UIThread.Post(() => _list.Focus(), DispatcherPriority.Input);

    /// <summary>
    ///  Asks for something, as its button does, unless that is dimmed.
    /// </summary>
    /// <param name="action">What.</param>
    internal void Ask(PartitionAction action)
    {
        PartitionAction shown = action == PartitionAction.Rename ? PartitionAction.Delete : action;
        if (_buttons.GetValueOrDefault(shown)?.Blocked is null) { Asked?.Invoke(this, action); }
    }

    private static string NameOf(PartitionScheme scheme) => scheme switch
    {
        PartitionScheme.Apple => "Apple partition map",
        PartitionScheme.AppleOld => "Apple partition map, older form",
        _ => "Atari hard disk"
    };

    private static string Contents(Partition partition)
    {
        string holds = partition switch
        {
            { Volume: { } volume } => MediaImage.Describe(volume),
            { Role: PartitionRole.Table } => "The partition table",
            { Role: PartitionRole.Driver } => "The disk's driver",
            _ => "No files that Retrocore reads"
        };

        return partition.Starts ? $"Starts the machine. {holds}" : holds;
    }

    private static Grid Line(params ReadOnlySpan<string> texts)
    {
        const int FirstBlock = 3;
        const int Size = 4;
        Grid line = new()
        {
            ColumnDefinitions = ColumnDefinitions.Parse(Columns), MinHeight = ViewTree.RowHeight, Margin = new Thickness(8, 0)
        };

        bool isHeading = texts[0] == "No.";
        for (int column = 0; column < texts.Length; column++)
        {
            bool isNumber = column is FirstBlock or Size;
            TextBlock text = new()
            {
                Text = texts[column],
                FontSize = isHeading ? 12 : 13,
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = isNumber ? HorizontalAlignment.Right : HorizontalAlignment.Left,
                TextTrimming = TextTrimming.CharacterEllipsis,
                Margin = new Thickness(0, 0, isNumber ? 16 : 8, 0)
            };

            text.Themed(TextBlock.ForegroundProperty, isHeading ? Palette.Dim : Palette.Text);
            if (!isHeading) { ToolTip.SetTip(text, texts[column]); }
            SetColumn(text, column);
            line.Children.Add(text);
        }

        if (isHeading) { line.Margin = new Thickness(9, 10, 9, 0); }
        AutomationProperties.SetName(line, string.Join(", ", texts.ToArray().Where(text => text.Length != 0)));
        return line;
    }

    private void Paint()
    {
        _list.Themed(Border.BorderBrushProperty, _list.IsFocused ? Palette.Focus : Palette.Border);
        for (int index = 0; index < _rows.Children.Count; index++)
        {
            Border row = (Border)_rows.Children[index];
            bool isSelected = index == _selected;
            if (isSelected)
            {
                row.Themed(Border.BackgroundProperty, _list.IsFocused ? Palette.ListSelection : Palette.ListInactiveSelection);
            }
            else
            {
                row.Background = Brushes.Transparent;
            }

            if (row.Child is not Grid line) { continue; }
            foreach (TextBlock text in line.Children.OfType<TextBlock>())
            {
                text.Themed(TextBlock.ForegroundProperty, isSelected && _list.IsFocused ? Palette.ListSelectionText : Palette.Text);
            }
        }
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        bool list = _list.IsFocused;
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.Up or Key.Left, KeyModifiers.None) when list:
                Select(_selected - 1);
                break;
            case (Key.Down or Key.Right, KeyModifiers.None) when list:
                Select(_selected + 1);
                break;
            case (Key.Home, KeyModifiers.None) when list:
                Select(0);
                break;
            case (Key.End, KeyModifiers.None) when list:
                Select(_parts.Count - 1);
                break;
            case (Key.Enter, KeyModifiers.None) when list:
                Ask(Selected.Partition is null ? PartitionAction.Add : PartitionAction.Resize);
                break;
            case (Key.Insert, KeyModifiers.None):
                Ask(PartitionAction.Add);
                break;
            case (Key.Delete, KeyModifiers.None) when list:
                Ask(PartitionAction.Delete);
                break;
            case (Key.F2, KeyModifiers.None):
                Ask(PartitionAction.Rename);
                break;
            case (Key.Z, KeyModifiers.Control):
                Ask(PartitionAction.Undo);
                break;
            case (Key.Y, KeyModifiers.Control):
            case (Key.Z, KeyModifiers.Control | KeyModifiers.Shift):
                Ask(PartitionAction.Redo);
                break;
            case (Key.S, KeyModifiers.Control):
                Ask(PartitionAction.Save);
                break;
            case (Key.Escape, KeyModifiers.None):
                Ask(PartitionAction.Close);
                break;
            default:
                return;
        }

        e.Handled = true;
    }
}
