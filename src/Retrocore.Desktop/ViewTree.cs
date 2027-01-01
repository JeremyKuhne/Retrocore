// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Automation;
using Avalonia;
using Avalonia.Automation.Peers;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.LogicalTree;
using Avalonia.Media;
using System.Text;

namespace Retrocore.Desktop;

/// <summary>
///  A tree drawn as VS Code draws its views' trees: rows 22 pixels tall, a chevron for the rows that open, an icon,
///  the label with its description dimmer after it, the row's actions at its end while it is under the pointer or
///  selected, its tooltip and context menu, and the arrow keys to move about it.
/// </summary>
internal sealed class ViewTree : Border
{
    /// <summary>
    ///  A row's height, as VS Code's trees have it.
    /// </summary>
    internal const double RowHeight = 22;

    /// <summary>
    ///  A two-line row's height.
    /// </summary>
    internal const double TallRowHeight = 42;

    /// <summary>
    ///  Each level's indent, as VS Code's trees have it.
    /// </summary>
    internal const double Indent = 8;

    private readonly StackPanel _rows = new();
    private readonly Dictionary<string, bool> _expanded = [];
    private readonly List<TreeRow> _visible = [];
    private readonly HashSet<string> _revealed = [];
    private IReadOnlyList<TreeNode> _roots = [];
    private string _shown = "";
    private string? _selected;
    private string? _marked;

    /// <summary>
    ///  Creates an empty tree.
    /// </summary>
    internal ViewTree()
    {
        Focusable = true;
        Background = Brushes.Transparent;
        Child = _rows;
        GotFocus += OnGotFocus;
        LostFocus += (_, _) => Paint();
        KeyDown += OnKey;

        // It gives the keyboard to a row, which is what to scroll to, and not all of its rows.
        AddHandler(RequestBringIntoViewEvent, (_, e) => e.Handled |= e.TargetObject == this);
    }

    /// <summary>
    ///  Gets whether the rows leave no room for a chevron, as none opens with one. In a <see cref="Boxed"/> tree those that open have one all the same.
    /// </summary>
    internal bool Flat { get; init; }

    /// <summary>
    ///  Gets whether the whole tree is in a box, whose edge its rows start near.
    /// </summary>
    internal bool InBox { get; init; }

    /// <summary>
    ///  Gets whether each top row has a box around it and what shows under it while it is open.
    /// </summary>
    internal bool Boxed { get; init; }

    // The boxes, by their rows' ids, and whether the keyboard is under a row in one.
    private readonly Dictionary<string, RowBox> _boxes = [];

    private bool IsInBody => _boxes.Values.Any(box => !box.HasRows && box.Body?.IsKeyboardFocusWithin == true);

    /// <summary>
    ///  Gets the rows shown, for the tests and the smoke run: each row's depth, label and description, or its second
    ///  line.
    /// </summary>
    internal IEnumerable<(int Depth, string Label, string? Description)> Shown =>
        _visible.Select(row => (row.Depth, row.Node.Label, row.Node.Detail ?? row.Node.Description));

    /// <summary>
    ///  Shows rows, keeping which are open and which is selected. Drawing the same rows again draws nothing.
    /// </summary>
    /// <param name="roots">The top-level rows.</param>
    internal void Show(IReadOnlyList<TreeNode> roots)
    {
        _roots = roots;
        string shown = Signature(roots);
        if (shown == _shown) { return; }
        _shown = shown;
        Reveal(roots);
        Build();
    }

    // Opens the rows above each one that asks to be revealed and was not shown before.
    private void Reveal(IReadOnlyList<TreeNode> roots)
    {
        bool Appeared(TreeNode node)
        {
            bool appeared = false;
            foreach (TreeNode child in node.Children) { appeared |= Appeared(child); }
            if (appeared) { _expanded[node.Id] = true; }
            return appeared | (node.Reveal && _revealed.Add(node.Id));
        }

        foreach (TreeNode root in roots) { Appeared(root); }
    }

    /// <summary>
    ///  Runs the action of the row with an identity, as a click would, for the smoke run's checks.
    /// </summary>
    /// <param name="id">The row's identity.</param>
    /// <returns>Whether there was such a row.</returns>
    internal bool Click(string id)
    {
        TreeRow? row = _visible.FirstOrDefault(candidate => candidate.Node.Id == id);
        if (row is null) { return false; }
        Activate(row);
        return true;
    }

    /// <summary>
    ///  Selects the row with an identity, as a click on it would without running it, for the tour.
    /// </summary>
    /// <param name="id">The row's identity.</param>
    internal void SelectRow(string id)
    {
        if (_visible.FirstOrDefault(candidate => candidate.Node.Id == id) is { } row)
        {
            Focus();
            Select(row);
        }
    }

    /// <summary>
    ///  Gets a shown row.
    /// </summary>
    /// <param name="id">Its id.</param>
    /// <returns>The row, or null when none shows with it.</returns>
    internal TreeRow? RowOf(string? id) => _visible.FirstOrDefault(row => row.Node.Id == id);

    /// <summary>
    ///  Marks a row as selected without giving it the keyboard, as what it shows was chosen elsewhere.
    /// </summary>
    /// <param name="id">The row's identity, or null for none.</param>
    internal void Mark(string? id)
    {
        // What is marked again and again leaves the row that the keyboard went to since.
        bool again = _marked == id;
        _marked = id;
        if (_selected == id || (again && IsKeyboardFocusWithin)) { return; }
        _selected = id;
        Paint();
    }

    /// <summary>
    ///  Opens the row with an identity, as a click on its chevron would, for the tour.
    /// </summary>
    /// <param name="id">The row's identity.</param>
    internal void Expand(string id)
    {
        if (_visible.FirstOrDefault(candidate => candidate.Node.Id == id) is { } row) { Toggle(row, open: true); }
    }

    // Everything a row draws, and its children's, so an unchanged tree is left as it is.
    private static string Signature(IReadOnlyList<TreeNode> nodes)
    {
        StringBuilder builder = new();
        void Add(IReadOnlyList<TreeNode> level)
        {
            foreach (TreeNode node in level)
            {
                builder.Append(node.Id).Append('\u001F').Append(node.Label).Append('\u001F').Append(node.Description)
                    .Append('\u001F').Append(node.RefreshKey).Append('\u001F').Append(node.Icon).Append('\u001F').Append(node.IconColour).Append('\u001F')
                    .Append(node.Detail).Append('\u001F').Append(node.Dim).Append('\u001F').Append(node.Editor is null ? "" : "editor").Append('\u001F')
                    .Append(node.Tooltip).Append('\u001F').Append(node.Checked).Append('\u001F').Append(node.State)
                    .Append('\u001F').Append(node.Trailing).Append('\u001F').Append(node.IconControl is null ? "" : "control").Append('\u001F').Append(node.Unsaved)
                    .Append('\u001F').Append(node.Body is null ? "" : "body")
                    .Append('\u001F').Append(string.Join(',', node.Inline.Select(action => action.Title + action.Blocked)))
                    .Append('\u001F').Append(string.Join(',', node.Menu.SelectMany(group => group).Select(action => action.Title + action.Blocked)));

                if (node.Revision is { } revision) { builder.Append('\u001F').Append(revision); }
                builder.Append('\u001E');

                builder.Append('[');
                Add(node.Children);
                builder.Append(']');
            }
        }

        Add(nodes);
        return builder.ToString();
    }

    // The tree's keyboard goes to its selected row, or its first, so a screen reader hears the row.
    private void OnGotFocus(object? sender, FocusChangedEventArgs e)
    {
        if (e.Source == this && (_visible.FirstOrDefault(row => row.Node.Id == _selected) ?? _visible.FirstOrDefault()) is { } row)
        {
            _selected = row.Node.Id;
            row.Focus(e.NavigationMethod);
        }

        Paint();
    }

    /// <inheritdoc/>
    protected override AutomationPeer OnCreateAutomationPeer() => new ViewTreePeer(this);

    private void Build()
    {
        // Rows built again take the keyboard back where the old ones had it.
        bool focused = IsKeyboardFocusWithin;
        string? edited = _visible.FirstOrDefault(row => row.Node.Editor is not null && row.IsKeyboardFocusWithin && !row.IsFocused)?.Node.Id;
        bool inBody = IsInBody;
        List<Control> shown = [];
        _visible.Clear();
        void Add(IReadOnlyList<TreeNode> level, int depth, TreeRow? parent, IList<Control> into)
        {
            foreach (TreeNode node in level)
            {
                TreeRow row = new(this, node, depth, parent);
                _visible.Add(row);
                if (Boxed && depth == 0)
                {
                    if (!_boxes.TryGetValue(node.Id, out RowBox? box)) { _boxes[node.Id] = box = new RowBox(); }
                    into.Add(box);
                    if (IsOpen(node) && node.Body is null && node.Children.Count != 0)
                    {
                        // The rows under it are in its box too.
                        StackPanel under = new() { Margin = new Thickness(0, 4) };
                        Add(node.Children, depth + 1, row, under.Children);
                        box.Show(row, under, hasRows: true);
                        continue;
                    }

                    box.Show(row, IsOpen(node) ? node.Body?.Invoke() : null);
                }
                else
                {
                    into.Add(row);
                }

                if (IsOpen(node)) { Add(node.Children, depth + 1, row, into); }
            }
        }

        Add(_roots, 0, parent: null, shown);
        Replace(shown);
        foreach (string gone in _boxes.Where(box => !shown.Contains(box.Value)).Select(box => box.Key).ToArray())
        {
            // What was under it can show in another box.
            _boxes[gone].Clear();
            _boxes.Remove(gone);
        }

        if (_selected is not null && _visible.All(row => row.Node.Id != _selected)) { _selected = null; }

        // The row that takes the keyboard is scrolled to, which needs its place.
        if (focused) { UpdateLayout(); }
        if (edited is not null
            && _visible.FirstOrDefault(row => row.Node.Id == edited)?.GetLogicalDescendants().OfType<ComboBox>().FirstOrDefault() is { } list)
        {
            list.Focus();
        }
        else if (focused && !(inBody && IsKeyboardFocusWithin))
        {
            (_visible.FirstOrDefault(row => row.Node.Id == _selected) ?? _visible.FirstOrDefault())?.Focus();
        }

        if (focused && !IsKeyboardFocusWithin) { Focus(); }
        Paint();
    }

    // Shows rows in place of those before. A box that still shows is not taken out, so that what is under its row keeps
    // the keyboard and a press on it.
    private void Replace(List<Control> shown)
    {
        Control[] kept = [.. _rows.Children.Where(shown.Contains)];
        if (kept.SequenceEqual(shown.Where(kept.Contains)))
        {
            _rows.Children.RemoveAll(_rows.Children.Except(kept).ToArray());
        }
        else
        {
            _rows.Children.Clear();
        }

        for (int i = 0; i < shown.Count; i++)
        {
            if (i >= _rows.Children.Count || _rows.Children[i] != shown[i]) { _rows.Children.Insert(i, shown[i]); }
        }
    }

    /// <summary>
    ///  Gets whether a row is open, as the user left it or as it starts.
    /// </summary>
    /// <param name="node">The row.</param>
    /// <returns>True when its children show.</returns>
    internal bool IsOpen(TreeNode node) => node.State != TreeState.None
        && (_expanded.TryGetValue(node.Id, out bool open) ? open : node.State == TreeState.Expanded);

    /// <summary>
    ///  Opens or closes a row.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="open">Whether to open it, or null to change it.</param>
    internal void Toggle(TreeRow row, bool? open = null)
    {
        if (row.Node.State == TreeState.None) { return; }
        bool now = open ?? !IsOpen(row.Node);
        if (now == IsOpen(row.Node)) { return; }
        _expanded[row.Node.Id] = now;
        Build();
    }

    /// <summary>
    ///  Selects a row.
    /// </summary>
    /// <param name="row">The row.</param>
    internal void Select(TreeRow row)
    {
        _selected = row.Node.Id;
        if (IsKeyboardFocusWithin) { row.Focus(NavigationMethod.Directional); }
        Paint();
        row.BringIntoView();
    }

    /// <summary>
    ///  Clicks a row: it is selected, and opens or closes, or does what it does.
    /// </summary>
    /// <param name="row">The row.</param>
    internal void Activate(TreeRow row)
    {
        Select(row);
        if (row.Node.State != TreeState.None && row.Node.Command is null)
        {
            Toggle(row);
        }
        else
        {
            row.Node.Command?.Invoke();
        }
    }

    // The selection's colours: VS Code's active selection while the tree has the keyboard, its inactive one when not.
    private void Paint()
    {
        bool focused = IsKeyboardFocusWithin;
        foreach (TreeRow row in _visible) { row.Paint(row.Node.Id == _selected, focused); }
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (_visible.Count == 0 || IsInBody) { return; }
        int index = _visible.FindIndex(row => row.Node.Id == _selected);
        TreeRow? current = index >= 0 ? _visible[index] : null;
        switch (e.Key)
        {
            case Key.Down:
                Select(_visible[Math.Min(_visible.Count - 1, index + 1)]);
                break;
            case Key.Up:
                Select(_visible[Math.Max(0, index - 1)]);
                break;
            case Key.Home:
                Select(_visible[0]);
                break;
            case Key.End:
                Select(_visible[^1]);
                break;
            case Key.Right when current is not null:
                if (current.Node.State != TreeState.None && !IsOpen(current.Node))
                {
                    Toggle(current, open: true);
                }
                else if (index + 1 < _visible.Count && _visible[index + 1].ParentRow == current)
                {
                    Select(_visible[index + 1]);
                }

                break;
            case Key.Left when current is not null:
                if (current.Node.State != TreeState.None && IsOpen(current.Node))
                {
                    Toggle(current, open: false);
                }
                else if (current.ParentRow is { } parent)
                {
                    Select(_visible.First(row => row.Node.Id == parent.Node.Id));
                }

                break;
            case Key.Enter when current is not null:
                Activate(current);
                break;
            case Key.Space when current is not null:
                if (current.Node.Checked is { } ticked)
                {
                    current.Node.Check?.Invoke(!ticked);
                }
                else
                {
                    Activate(current);
                }

                break;
            case Key.F10 when current is not null && e.KeyModifiers == KeyModifiers.Shift:
                current.OpenMenu();
                break;
            case Key.Apps when current is not null:
                current.OpenMenu();
                break;
            default:
                return;
        }

        e.Handled = true;
    }

    /// <summary>
    ///  Builds a context menu of groups of actions with lines between, as VS Code's menus group their items.
    /// </summary>
    /// <param name="groups">The groups.</param>
    /// <returns>The menu.</returns>
    internal static ContextMenu Menu(IReadOnlyList<IReadOnlyList<TreeAction>> groups)
    {
        ContextMenu menu = new();
        Fill(menu, groups);
        return menu;
    }

    /// <summary>
    ///  Puts actions in a menu, in place of those it has.
    /// </summary>
    /// <param name="menu">The menu.</param>
    /// <param name="groups">The groups, a separator between them.</param>
    internal static void Fill(ContextMenu menu, IReadOnlyList<IReadOnlyList<TreeAction>> groups)
    {
        List<Control> items = [];
        foreach (IReadOnlyList<TreeAction> group in groups.Where(group => group.Count != 0))
        {
            if (items.Count != 0) { items.Add(new Separator()); }
            foreach (TreeAction action in group)
            {
                MenuItem item = new()
                {
                    Header = action.Title,
                    IsEnabled = action.Blocked is null,
                    InputGesture = AppKeys.Shown(action.Keys, AppKeys.IsMac)
                };

                if (action.Keys is { Key: Key.Enter }) { item.TemplateApplied += (_, e) => NameEnter(e.NameScope); }

                if ((action.Blocked ?? action.Hint) is { } tip)
                {
                    // Beside the menu, where it covers none of the items.
                    ToolTip.SetTip(item, tip);
                    ToolTip.SetPlacement(item, PlacementMode.Right);
                    ToolTip.SetShowOnDisabled(item, value: true);
                    AutomationProperties.SetHelpText(item, tip);
                }

                item.Click += (_, _) => action.Run();
                items.Add(item);
            }
        }

        menu.ItemsSource = items;
    }

    // Avalonia calls Enter by its other name, Return.
    private static void NameEnter(INameScope scope)
    {
        if (scope.Find<TextBlock>("PART_InputGestureText") is not { } keys) { return; }
        keys.Text = keys.Text?.Replace("Return", "Enter", StringComparison.Ordinal);
    }
}