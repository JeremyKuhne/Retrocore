// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;

namespace Retrocore.Desktop;

/// <summary>
///  The buttons that start, stop and restart the machine, as the machine's pane and the status bar both have them: a
///  blue one that starts it while it is off, and one that stops it in its place while it runs.
/// </summary>
internal sealed class PowerButtons : StackPanel
{
    private readonly FlatButton _start;
    private readonly FlatButton _stop;
    private readonly FlatButton _restart;
    private readonly bool _compact;

    /// <summary>
    ///  Creates the buttons.
    /// </summary>
    /// <param name="pane">The machine's pane, which acts on it.</param>
    /// <param name="compact">Whether they are the status bar's: Start with its name, and no Restart while off.</param>
    internal PowerButtons(MachinePane pane, bool compact)
    {
        _compact = compact;
        Orientation = Orientation.Horizontal;
        StackPanel start = new()
        {
            Orientation = Orientation.Horizontal,
            Children = { Codicon.Create("play", Palette.ButtonText) },
        };

        if (compact)
        {
            start.Children.Add(new TextBlock
            {
                Text = "Start",
                FontSize = 12,
                Margin = new Thickness(4, 0, 2, 0),
                VerticalAlignment = VerticalAlignment.Center,
            }.Themed(TextBlock.ForegroundProperty, Palette.ButtonText));
        }

        _start = new(start, "Start", Palette.Button, Palette.ButtonHover)
        {
            Height = 22,
            Padding = new Thickness(compact ? 6 : 2, compact ? 0 : 2),
            CornerRadius = new CornerRadius(compact ? 0 : 5),
            VerticalAlignment = VerticalAlignment.Center,
        };

        _stop = Button("debug-stop", "Stop");
        _restart = Button("debug-restart", "Restart");
        _start.Click += (_, _) => pane.PowerOn();
        _stop.Click += (_, _) => _ = pane.PowerOff();
        _restart.Click += (_, _) => _ = pane.Restart();
        Children.AddRange([_start, _stop, _restart]);
    }

    /// <summary>
    ///  Shows the buttons for a machine that runs or is off.
    /// </summary>
    /// <param name="running">Whether it is on.</param>
    internal void Show(bool running)
    {
        bool stopped = !running && _stop.IsFocused;
        _start.IsVisible = !running;
        _stop.IsVisible = running;
        if (stopped) { _start.Focus(); }
        _restart.IsVisible = running || !_compact;
        _restart.Blocked = running ? null : "Restart: the machine is off";
    }

    private FlatButton Button(string icon, string name)
    {
        FlatButton button = FlatButton.Icon(icon, name);
        button.Focusable = true;
        if (_compact)
        {
            button.CornerRadius = default;
            button.SetColours(rest: null, Palette.StatusHover);
            if (button.Child is { } glyph) { Codicon.Recolour(glyph, Palette.StatusText); }
        }

        return button;
    }
}