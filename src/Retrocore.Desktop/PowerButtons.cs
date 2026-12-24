// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;

namespace Retrocore.Desktop;

/// <summary>
///  The buttons that start, stop and restart the machine, as the machine's pane and the status bar both have them: a
///  blue one that starts it while it is off, and one that stops it in its place while it runs, with one that pauses it in the status bar.
/// </summary>
internal sealed class PowerButtons : StackPanel
{
    private readonly FlatButton _start;
    private readonly FlatButton _stop;
    private readonly FlatButton _restart;
    private readonly FlatButton _pause;
    private bool _paused;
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

        _pause = Button("debug-pause", "Pause");
        _stop = Button("debug-stop", "Stop");
        _restart = Button("debug-restart", "Restart");
        _start.Click += (_, _) => pane.PowerOn();
        _pause.Click += (_, _) => pane.TogglePause();
        _stop.Click += (_, _) => _ = pane.PowerOff();
        _restart.Click += (_, _) => _ = pane.Restart();
        Children.AddRange([_start, _pause, _stop, _restart]);
    }

    /// <summary>
    ///  Shows the buttons for a machine that runs or is off.
    /// </summary>
    /// <param name="running">Whether it is on.</param>
    /// <param name="paused">Whether it is on and the person paused it.</param>
    internal void Show(bool running, bool paused)
    {
        bool stopped = !running && (_stop.IsFocused || _pause.IsFocused);
        _pause.IsVisible = running && _compact;
        if (_paused != paused)
        {
            _paused = paused;
            string name = paused ? "Resume" : "Pause";
            _pause.Child = Codicon.Create(paused ? "play" : "debug-pause", _compact ? Palette.StatusText : Palette.Icon);
            AutomationProperties.SetName(_pause, name);
            ToolTip.SetTip(_pause, name);
        }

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