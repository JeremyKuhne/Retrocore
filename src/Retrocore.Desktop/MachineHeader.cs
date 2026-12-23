// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The top of the machine's pane: its name, what it is and whether it runs, and the buttons that start, stop and
///  restart it, star it, and open its menu.
/// </summary>
internal sealed class MachineHeader : Border
{
    private readonly Border _icon = new()
    {
        VerticalAlignment = VerticalAlignment.Center,
        Margin = new Thickness(0, 0, 10, 0),
    };

    private readonly TextBlock _name = new TextBlock
    {
        FontSize = 15,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly Control _unsaved = Codicon.Create("circle-filled", Palette.Icon, 10);
    private readonly TextBlock _detail = new TextBlock
    {
        FontSize = 12,
        Opacity = 0.7,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly StackPanel _text;
    private readonly PowerButtons _power;
    private readonly Border _star = new();
    private string? _tooltip;
    private readonly FlatButton _more = FlatButton.Icon("ellipsis", "More Actions...");
    private ContextMenu? _menu;
    private (string Machine, bool Lit)? _iconFor;
    private bool? _starred;

    /// <summary>
    ///  Creates the header, with no machine.
    /// </summary>
    /// <param name="power">What starts, stops and restarts the machine.</param>
    internal MachineHeader(PowerButtons power)
    {
        _power = power;
        Padding = new Thickness(14, 9, 8, 10);
        Margin = new Thickness(0, 0, 0, 6);

        // The pane's one line, between the machine and what is in it.
        BorderThickness = new Thickness(0, 0, 0, 1);
        this.Themed(BorderBrushProperty, Palette.Border);
        _unsaved.Margin = new Thickness(6, 0, 0, 0);
        _unsaved.VerticalAlignment = VerticalAlignment.Center;
        DockPanel title = new();
        DockPanel.SetDock(_unsaved, Dock.Right);
        title.Children.AddRange([_unsaved, _name]);
        title.HorizontalAlignment = HorizontalAlignment.Left;
        _text = new() { VerticalAlignment = VerticalAlignment.Center, Children = { title, _detail } };
        _more.Focusable = true;
        _more.Click += (_, _) => _menu?.Open(_more);
        Border line = new()
        {
            Width = 1,
            Height = 16,
            Margin = new Thickness(5, 0),
            VerticalAlignment = VerticalAlignment.Center,
        };

        line.Themed(BackgroundProperty, Palette.Border);
        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(12, 0, 0, 0),
            Children = { _power, line, _star, _more },
        };

        DockPanel.SetDock(_icon, Dock.Left);
        DockPanel.SetDock(buttons, Dock.Right);
        Child = new DockPanel { Children = { _icon, buttons, _text } };
    }

    /// <summary>
    ///  Shows a machine.
    /// </summary>
    /// <param name="machine">Its machine option, for its icon.</param>
    /// <param name="name">Its name.</param>
    /// <param name="detail">What it is, and whether it runs.</param>
    /// <param name="tooltip">Its tooltip, in Markdown.</param>
    /// <param name="running">Whether it is on.</param>
    /// <param name="lit">Whether it runs, rather than being off or crashed.</param>
    /// <param name="unsaved">Whether it is a machine not saved yet.</param>
    internal void Show(string machine, string name, string detail, string tooltip, bool running, bool lit, bool unsaved)
    {
        if (_iconFor != (machine, lit))
        {
            _iconFor = (machine, lit);
            _icon.Child = new Viewbox { Width = 30, Height = 30, Child = MachineIcon.Create(machine, lit) };
        }

        _power.Show(running, paused: false);
        _unsaved.IsVisible = unsaved;
        string spoken = $"{name}, {detail}{(unsaved ? ", unsaved" : "")}";
        if (AutomationProperties.GetName(_text) == spoken && _tooltip == tooltip) { return; }
        _tooltip = tooltip;
        _name.Text = name;
        _detail.Text = detail;
        AutomationProperties.SetName(_text, spoken);
        Tip.Set(_text, tooltip);
    }

    /// <summary>
    ///  Shows the machine's star, or none for a machine kept nowhere.
    /// </summary>
    /// <param name="action">The star's action, or null.</param>
    /// <param name="starred">Whether it is starred.</param>
    internal void ShowStar(TreeAction? action, bool starred)
    {
        _star.IsVisible = action is not null;
        if (action is null || _starred == starred) { return; }
        _starred = starred;
        FlatButton button = FlatButton.Icon(action.Icon ?? "star-empty", action.Title);
        button.Focusable = true;
        button.Click += (_, _) => action.Run();
        bool focused = _star.IsKeyboardFocusWithin;
        _star.Child = button;
        if (focused) { button.Focus(); }
    }

    /// <summary>
    ///  Sets the menu the ellipsis opens.
    /// </summary>
    /// <param name="groups">The menu's groups.</param>
    internal void SetMenu(IReadOnlyList<IReadOnlyList<TreeAction>> groups)
    {
        _menu = ViewTree.Menu(groups);

        // The star's action is of the machine it was made for.
        _starred = null;
    }
}