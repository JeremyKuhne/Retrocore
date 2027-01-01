// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Automation.Peers;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  One row: its indent and chevron, check box, icon, label and description, and its actions.
/// </summary>
internal sealed class TreeRow : Border
{
    private readonly ViewTree _tree;
    private readonly TextBlock _label;
    private readonly TextBlock? _description;
    private readonly TextBlock? _detail;
    private readonly List<FlatButton> _quiet = [];
    private readonly Control? _unsaved;
    private readonly Control? _chevron;
    private readonly TextBlock? _trailing;
    private readonly StackPanel? _twist;
    private readonly StackPanel _actions = new()
    {
        Orientation = Orientation.Horizontal,
        Margin = new Thickness(0, 0, 4, 0)
    };
    private bool _selected;
    private bool _focused;
    private ContextMenu? _moreMenu;

    /// <summary>
    ///  Creates a row.
    /// </summary>
    /// <param name="tree">The tree it is in.</param>
    /// <param name="node">What it shows.</param>
    /// <param name="depth">How deep it is, 0 at the top.</param>
    /// <param name="parent">The row it is under, or null.</param>
    internal TreeRow(ViewTree tree, TreeNode node, int depth, TreeRow? parent)
    {
        _tree = tree;
        Node = node;
        Depth = depth;
        ParentRow = parent;
        Height = node.Detail is not null ? ViewTree.TallRowHeight : node.Editor is not null ? 30 : ViewTree.RowHeight;
        Background = Brushes.Transparent;

        // The selected row has the keyboard while its tree does, so a screen reader follows the selection; Tab goes
        // to the tree, not to each row.
        Focusable = true;
        KeyboardNavigation.SetIsTabStop(this, value: false);
        FocusAdorner = null;
        BorderThickness = new Thickness(1);
        BorderBrush = Brushes.Transparent;

        DockPanel content = new() { LastChildFill = true };

        // The indent, then the chevron or the room for one.
        Panel twistie = new()
        {
            Width = tree.InBox ? 0 : tree.Flat && !tree.Boxed ? 7 : 16,
            Height = 16,
            Margin = new Thickness((tree.InBox || tree.Boxed ? 4 : ViewTree.Indent) + (depth * (tree.Flat ? 30 : ViewTree.Indent)), 0, 4, 0)
        };

        if (node.State != TreeState.None && (!tree.Flat || tree.Boxed))
        {
            _chevron = Codicon.Create(tree.IsOpen(node) ? "chevron-down" : "chevron-right");
            twistie.Children.Add(_chevron);
        }

        DockPanel.SetDock(twistie, Dock.Left);
        content.Children.Add(twistie);

        if (node.Checked is { } ticked)
        {
            Control box = CheckBox(ticked);
            DockPanel.SetDock(box, Dock.Left);
            content.Children.Add(box);
        }

        Control? icon = node.IconControl?.Invoke() ?? (node.Icon is { } name ? Codicon.Create(name, node.IconColour, node.Detail is null ? 16 : 20) : null);
        if (icon is not null)
        {
            // A flat tree's icons share a column, 20 pixels wide, so its labels line up whatever the icon's size.
            icon.Margin = tree.Flat ? new Thickness(2, 0, 12, 0) : Codicon.Gap;
            if (node.Detail is not null) { icon.Margin = new Thickness(0, 0, 10, 0); }

            icon.VerticalAlignment = VerticalAlignment.Center;
            DockPanel.SetDock(icon, Dock.Left);
            content.Children.Add(icon);
        }

        DockPanel.SetDock(_actions, Dock.Right);
        content.Children.Add(_actions);
        if (node.Trailing is { } trailing)
        {
            _twist = new()
            {
                Orientation = Orientation.Horizontal,
                Margin = new Thickness(8, 0, 6, 0),
                Background = Brushes.Transparent
            };

            _twist.Children.Add(_trailing = new TextBlock
            {
                Text = trailing,
                FontSize = 12,
                Opacity = 0.7,
                VerticalAlignment = VerticalAlignment.Center
            });

            if (node.State != TreeState.None && _chevron is null)
            {
                _chevron = Codicon.Create(tree.IsOpen(node) ? "chevron-down" : "chevron-right");
                _chevron.Margin = new Thickness(4, 0, 0, 0);
                _chevron.VerticalAlignment = VerticalAlignment.Center;
                _twist.Children.Add(_chevron);
            }
            else
            {
                _twist.IsHitTestVisible = false;
            }

            DockPanel.SetDock(_twist, Dock.Right);
            content.Children.Add(_twist);
        }

        // Its body has the buttons, and its menu has them too.
        bool hasBody = node.Body is not null;
        foreach (TreeAction action in hasBody ? [] : node.Inline)
        {
            FlatButton button = ActionButton(action);
            if (action.Quiet) { _quiet.Add(button); }
            _actions.Children.Add(button);
        }

        if (node.Editor?.Invoke() is { } editor)
        {
            // A press on it is its own, not the row's.
            editor.VerticalAlignment = VerticalAlignment.Center;
            editor.PointerPressed += (_, e) => e.Handled = true;
            DockPanel.SetDock(editor, Dock.Right);
            content.Children.Add(editor);
        }

        _label = new TextBlock
        {
            Text = node.Label,
            VerticalAlignment = VerticalAlignment.Center,
            FontSize = 13,
        };

        StackPanel text = new() { Orientation = Orientation.Horizontal, ClipToBounds = true };
        text.Children.Add(_label);
        if (node.Unsaved)
        {
            _unsaved = Codicon.Create("circle-filled", Palette.Icon, 10);
            _unsaved.Margin = new Thickness(6, 0, 0, 0);
            _unsaved.VerticalAlignment = VerticalAlignment.Center;
            text.Children.Add(_unsaved);
        }

        if (!string.IsNullOrEmpty(node.Description))
        {
            // As VS Code draws a description: a little smaller, at 70% of the label's colour, after a gap.
            _description = new TextBlock
            {
                Text = node.Description,
                VerticalAlignment = VerticalAlignment.Center,
                FontSize = 12,
                Opacity = 0.7,
                Margin = new Thickness(6, 0, 0, 0),
                TextTrimming = TextTrimming.CharacterEllipsis,
            };

            text.Children.Add(_description);
        }

        if (node.Detail is { } line)
        {
            _detail = new TextBlock
            {
                Text = line,
                FontSize = 12,
                Opacity = 0.7,
                TextTrimming = TextTrimming.CharacterEllipsis,
            };

            DockPanel under = new();
            if (node.Status?.Invoke() is { } status)
            {
                // It is the same one that the row built before had.
                (status.Parent as Panel)?.Children.Remove(status);
                status.Margin = new Thickness(8, 0, 12, 0);
                DockPanel.SetDock(status, Dock.Right);
                under.Children.Add(status);
            }

            under.Children.Add(_detail);
            content.Children.Add(new StackPanel
            {
                VerticalAlignment = VerticalAlignment.Center,
                Children = { text, under },
            });
        }
        else
        {
            content.Children.Add(text);
        }

        Child = content;
        string?[] parts = [node.Label, node.Description, node.Detail, node.Trailing];
        string spoken = string.Join(", ", parts.Where(part => !string.IsNullOrEmpty(part)));
        AutomationProperties.SetName(this, node.Unsaved ? $"{spoken}, unsaved" : spoken);
        Tip.Set(this, node.Tooltip);

        // The context menu has the row's inline actions too, so the keyboard reaches every one through it with
        // Shift+F10 or the menu key, as the pointer reaches them on the row.
        IReadOnlyList<IReadOnlyList<TreeAction>> actions = node.AllActions;
        if (actions.Any(group => group.Count != 0)) { ContextMenu = ViewTree.Menu(actions); }

        // The ellipsis is for what no button of the row's does.
        bool hasMore = actions.Any(group => group.Any(action => !node.Inline.Any(button => button.Title == action.Title)));
        if ((node.ShowsActions || node.HasMenuButton) && !hasBody && hasMore)
        {
            FlatButton more = FlatButton.Icon("ellipsis", "More Actions...");
            more.Click += (_, _) => OpenMore(more);

            // A dim row's stays out of the way.
            if (node.Dim)
            {
                _quiet.Add(more);
                _actions.Children.Insert(0, more);
            }
            else
            {
                _actions.Children.Add(more);
            }
        }

        PointerEntered += (_, _) => PaintHover();
        PointerExited += (_, _) => PaintHover();
        PointerPressed += OnPressed;
    }

    /// <summary>
    ///  Gets what the row shows.
    /// </summary>
    internal TreeNode Node { get; }

    /// <summary>
    ///  Gets the tree it is in.
    /// </summary>
    internal ViewTree Tree => _tree;

    /// <summary>
    ///  Gets whether it is selected.
    /// </summary>
    internal bool IsSelected => _selected;

    /// <summary>
    ///  Gets how deep it is, 0 at the top.
    /// </summary>
    internal int Depth { get; }

    /// <summary>
    ///  Gets the row it is under, or null.
    /// </summary>
    internal TreeRow? ParentRow { get; }

    /// <summary>
    ///  Opens its context menu, as Shift+F10 does.
    /// </summary>
    internal void OpenMenu() => ContextMenu?.Open(this);

    /// <summary>
    ///  Colours the row for whether it is selected and whether its tree has the keyboard.
    /// </summary>
    /// <param name="selected">Whether it is selected.</param>
    /// <param name="focused">Whether its tree has the keyboard.</param>
    internal void Paint(bool selected, bool focused)
    {
        _selected = selected;
        _focused = focused;
        string text = selected && focused ? Palette.ListSelectionText : Palette.Text;
        _label.Themed(TextBlock.ForegroundProperty, text);
        _label.Opacity = Node.Dim ? 0.7 : 1;
        _detail?.Themed(TextBlock.ForegroundProperty, text);
        _description?.Themed(TextBlock.ForegroundProperty, text);
        _trailing?.Themed(TextBlock.ForegroundProperty, text);
        if (_chevron is not null)
        {
            Codicon.Recolour(_chevron, selected && focused ? Palette.ListSelectionText : Palette.Icon);
        }

        if (_unsaved is not null)
        {
            Codicon.Recolour(_unsaved, selected && focused ? Palette.ListSelectionText : Palette.Icon);
        }

        if (selected && focused)
        {
            this.Themed(BorderBrushProperty, Palette.Focus);
        }
        else
        {
            this.Themed(BorderBrushProperty, Palette.Clear);
        }

        PaintHover();
    }

    private void PaintHover()
    {
        bool hover = IsPointerOver;
        if (_selected)
        {
            this.Themed(BackgroundProperty, _focused ? Palette.ListSelection : Palette.ListInactiveSelection);
        }
        else if (hover)
        {
            this.Themed(BackgroundProperty, Palette.ListHover);
        }
        else
        {
            this.Themed(BackgroundProperty, Palette.Clear);
        }

        // The row's actions show while it is under the pointer or selected, keeping their room either way so
        // the row does not move under the pointer.
        bool lit = hover || _selected;
        bool show = lit || Node.ShowsActions;
        _actions.Opacity = show ? 1 : 0;
        _actions.IsHitTestVisible = show;
        foreach (FlatButton button in _quiet)
        {
            button.Opacity = lit ? 1 : 0;
            button.IsHitTestVisible = lit;
        }
    }

    /// <inheritdoc/>
    protected override AutomationPeer OnCreateAutomationPeer() => new TreeRowPeer(this);

    private void OnPressed(object? sender, PointerPressedEventArgs e)
    {
        PointerPointProperties point = e.GetCurrentPoint(this).Properties;
        _tree.Focus(NavigationMethod.Pointer);
        if (point.IsRightButtonPressed)
        {
            _tree.Select(this);
            return;
        }

        if (!point.IsLeftButtonPressed) { return; }
        e.Handled = true;

        // The chevron opens and closes the row even when the row does something of its own.
        bool onTwist = _twist is { IsHitTestVisible: true } twist
            ? e.GetPosition(twist).X >= 0
            : _chevron is not null && e.GetPosition(_chevron) is { X: >= -2 and <= 18 };

        if (onTwist)
        {
            _tree.Select(this);
            _tree.Toggle(this);
            return;
        }

        _tree.Activate(this);
    }

    private Border CheckBox(bool ticked)
    {
        Border box = new()
        {
            Width = 16,
            Height = 16,
            CornerRadius = new CornerRadius(3),
            BorderThickness = new Thickness(1),
            Margin = new Thickness(0, 0, 6, 0),
            VerticalAlignment = VerticalAlignment.Center,
            Child = ticked ? Codicon.Create("check", Palette.Text, 14) : null,
        };

        box.Themed(BackgroundProperty, Palette.Checkbox).Themed(BorderBrushProperty, Palette.CheckboxBorder);
        AutomationProperties.SetName(box, Node.Label);
        box.PointerPressed += (_, e) =>
        {
            if (!e.GetCurrentPoint(box).Properties.IsLeftButtonPressed) { return; }
            e.Handled = true;
            _tree.Select(this);
            Node.Check?.Invoke(!ticked);
        };

        return box;
    }

    // The row's own menu opens only on the row, so its button has one like it.
    private void OpenMore(FlatButton button)
    {
        _tree.Select(this);
        _moreMenu ??= ViewTree.Menu(Node.AllActions);
        _moreMenu.Open(button);
    }

    private FlatButton ActionButton(TreeAction action)
    {
        FlatButton button = FlatButton.Icon(action.Icon ?? "ellipsis", action.Title);
        if (action.Hint is { } hint) { button.Tip = hint; }
        button.Blocked = action.Blocked;
        button.Click += (_, _) =>
        {
            _tree.Select(this);
            action.Run();
        };

        return button;
    }
}