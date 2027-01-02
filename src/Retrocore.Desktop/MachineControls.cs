// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;
using System.Globalization;
using System.Runtime.CompilerServices;

namespace Retrocore.Desktop;

/// <summary>
///  The status bar's controls: start, pause, stop and restart, then the speed, the sound and the display, each a button
///  with a panel of its options, and full screen.
/// </summary>
internal sealed class MachineControls : StackPanel
{
    private const double RowMargin = 14;

    private static readonly double[] s_speeds = [1, 2, 4, 8, 0];

    private readonly MainWindow _window;
    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly PowerButtons _power;
    private readonly TextBlock _speedText = new TextBlock
    {
        FontSize = 12,
        VerticalAlignment = VerticalAlignment.Center,
    }.Themed(TextBlock.ForegroundProperty, Palette.StatusText);

    private readonly FlatButton _speed;
    private readonly FlatButton _sound;
    private readonly FlatButton _display;
    private readonly FlatButton _fullScreen;
    private readonly StatusPanel _speedPanel;
    private readonly StatusPanel _soundPanel;
    private readonly StatusPanel _displayPanel;
    private readonly TextBlock _volumeText = new TextBlock
    {
        Width = 40,
        FontSize = 13,
        TextAlignment = TextAlignment.Right,
        VerticalAlignment = VerticalAlignment.Center,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly FlatButton _mute = FlatButton.Icon("unmute", "Mute");

    // The speeds' lists in the status bar's panel and in Settings, each with how it is set now.
    private readonly List<(ComboBox Choice, Func<int> Now)> _panelSpeeds = [];
    private readonly List<(ComboBox Choice, Func<int> Now)> _settingSpeeds = [];

    // What the panels were built for: the machine, with the sound modes and screens it offers.
    private string? _builtFor;
    private bool? _showsMuted;

    // How the machine was heard before it was muted, to go back to.
    private string? _heard;

    // The machine last shown and what it could be heard through.
    private MachineHost? _shownHost;
    private IReadOnlyList<string> _shownModes = [];
    private float _volume = DesktopSettings.DefaultVolume / 100f;

    /// <summary>
    ///  Creates the controls.
    /// </summary>
    /// <param name="window">The window, for its screen and notifications.</param>
    /// <param name="session">The machine.</param>
    /// <param name="settings">The settings the tape and disk speeds are kept in.</param>
    /// <param name="pane">The machine's pane, which starts and stops it.</param>
    internal MachineControls(MainWindow window, MachineSession session, DesktopSettings settings, MachinePane pane)
    {
        _window = window;
        _session = session;
        _settings = settings;
        Orientation = Orientation.Horizontal;
        _power = new(pane, compact: true);
        _speed = Item(
            new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Children = { _speedText, Codicon.Create("chevron-down", Palette.StatusText, 12) }
            },
            "Speed");

        _sound = Item(new Border(), "Sound");
        _display = Item(Codicon.Create("device-desktop", Palette.StatusText), "Display");
        _fullScreen = Item(Codicon.Create("screen-full", Palette.StatusText), "Full screen (Alt+Enter)");
        _fullScreen.Click += (_, _) => window.ToggleFullScreen();
        _speedPanel = new(_speed, width: 330, "Speed");
        _soundPanel = new(_sound, width: 330, "Sound");
        _displayPanel = new(_display, width: 330, "Display");
        foreach ((FlatButton button, StatusPanel panel) in Panels)
        {
            button.Click += (_, _) => panel.Toggle(window.PanelRoom);
            panel.Closed += (_, _) => window.Screen.Focus();
        }

        _mute.Focusable = true;
        _mute.Click += (_, _) => ToggleMute();
        Children.AddRange([_power, Divider(), _speed, _speedPanel, _sound, _soundPanel, _display, _displayPanel, _fullScreen]);
    }

    /// <summary>
    ///  Sets how loud the machine is, and every one after it.
    /// </summary>
    /// <param name="percent">The volume, in percent.</param>
    internal void SetVolume(int percent)
    {
        MachineHost host = _session.Host;
        host.Volume = percent / 100f;
        if (percent >= 10) { _volume = host.Volume; }

        // Turning the volume up is asking to hear it.
        if (percent > 0 && host.SoundMode == "off") { SetSound(Heard(host)); }
        KeepVolume();
        _builtFor = null;
        Refresh();
    }

    private void KeepVolume()
    {
        _settings.Volume = (int)Math.Round(_session.Host.Volume * 100);
        _settings.Save();
    }

    /// <summary>
    ///  Closes whichever panel is open.
    /// </summary>
    internal void ClosePanels()
    {
        foreach ((_, StatusPanel panel) in Panels) { panel.IsOpen = false; }
    }

    /// <summary>
    ///  Gets the panels with the buttons that open them, for the tour.
    /// </summary>
    internal IReadOnlyList<(FlatButton Button, StatusPanel Panel)> Panels =>
        [(_speed, _speedPanel), (_sound, _soundPanel), (_display, _displayPanel)];

    /// <summary>
    ///  Gets whether the machine is not heard: its sound is off, or its volume is down.
    /// </summary>
    internal bool Muted => _session.Host.SoundMode == "off" || _session.Host.Volume == 0;

    /// <summary>
    ///  Shows the machine as it is now.
    /// </summary>
    internal void Refresh()
    {
        MachineHost host = _session.Host;
        _power.Show(host.Running, host.Paused);

        // A sound card added while the machine is muted is heard once it isn't, as one added while it is heard is.
        IReadOnlyList<string> modes = host.SoundModes;
        if (host == _shownHost && !modes.SequenceEqual(_shownModes)) { _heard = null; }
        _shownHost = host;
        _shownModes = modes;

        // Built again for another machine, or when what this one offers changes, as adding a Mockingboard or a disk
        // drive does, or as the machine's first frame shows whether a beam draws its picture.
        string builtFor = Offers(host, _window.Screen.HasBeam);
        if (_builtFor != builtFor)
        {
            _builtFor = builtFor;
            BuildSpeed(host);
            ShowSpeeds();
            BuildSound(host);
            BuildDisplay(host);
        }

        _speedText.Text = SpeedName(host.Speed);
        ShowSound();
    }

    /// <summary>
    ///  Gets what the panels are built from, which has to change whenever a row would.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="hasBeam">Whether a beam draws its picture.</param>
    /// <returns>The machine and what it offers.</returns>
    internal static string Offers(MachineHost host, bool hasBeam) =>
        $"{RuntimeHelpers.GetHashCode(host)}|{string.Join(',', host.SoundModes)}|{string.Join(',', host.Screens)}|{hasBeam}"
            + $"|{host.HasMedia(tape: true)}|{host.HasMedia(tape: false)}|{host.HasPrintOrSerial}";

    /// <summary>
    ///  Mutes the machine, or lets it be heard as it was.
    /// </summary>
    internal void ToggleMute()
    {
        MachineHost host = _session.Host;
        if (Muted)
        {
            if (host.Volume == 0)
            {
                host.Volume = _volume;
                KeepVolume();
            }

            if (host.SoundMode == "off") { SetSound(Heard(host)); }
        }
        else
        {
            _heard = host.SoundMode;
            SetSound("off");
        }

        // Building the panel again takes the button out of it, and the keyboard's focus with it.
        bool focused = _mute.IsFocused;
        _builtFor = null;
        Refresh();
        if (focused) { _mute.Focus(); }
    }

    private static string SpeedName(double speed) => speed == 0 ? "Max" : string.Create(CultureInfo.CurrentCulture, $"{speed:0.##}×");

    // The mode an unmuted machine plays in: the one it was in, or everything it has.
    private string Heard(MachineHost host)
    {
        string[] modes = [.. host.SoundModes.Where(mode => mode != "off")];
        return _heard is { } heard && modes.Contains(heard) ? heard : modes.Contains("mockingboard") ? "mockingboard" : modes.FirstOrDefault() ?? "speaker";
    }

    private void SetSound(string mode)
    {
        try
        {
            _session.SetSound(mode);
        }
        catch (InvalidOperationException exception)
        {
            _window.Notify($"Retrocore: {exception.Message}");
        }
    }

    private void ShowSound()
    {
        _volumeText.Text = Muted ? "Muted" : $"{Math.Round(_session.Host.Volume * 100).ToString(CultureInfo.CurrentCulture)}%";
        bool muted = Muted;
        if (_showsMuted == muted) { return; }
        _showsMuted = muted;
        string icon = muted ? "mute" : "unmute";
        _sound.Child = Codicon.Create(icon, Palette.StatusText);
        ToolTip.SetTip(_sound, muted ? "Sound (muted)" : "Sound");
        _mute.Child = Codicon.Create(icon);
        string name = muted ? "Unmute" : "Mute";
        AutomationProperties.SetName(_mute, name);
        ToolTip.SetTip(_mute, name);
    }

    /// <summary>
    ///  Makes the Speed section of Settings: every speed there is, whatever the open machine has.
    /// </summary>
    /// <returns>The section's rows, kept in step with the status bar's.</returns>
    internal StackPanel SpeedSettings()
    {
        StackPanel section = new() { Margin = new Thickness(0, 2, 0, 8) };
        section.Children.AddRange(
        [
            MachineSpeedRow(_settingSpeeds),
            PasteSpeedRow(_settingSpeeds),
            MediaSpeedRow(_settingSpeeds, tape: true),
            MediaSpeedRow(_settingSpeeds, tape: false),
            PrintSpeedRow(_settingSpeeds),
            Options.Hint("Status bar only shows currently applicable options."),
        ]);

        return section;
    }

    private void BuildSpeed(MachineHost host)
    {
        _panelSpeeds.Clear();
        List<Grid> rows = [MachineSpeedRow(_panelSpeeds), PasteSpeedRow(_panelSpeeds)];
        if (host.HasMedia(tape: true)) { rows.Add(MediaSpeedRow(_panelSpeeds, tape: true)); }
        if (host.HasMedia(tape: false)) { rows.Add(MediaSpeedRow(_panelSpeeds, tape: false)); }
        if (host.HasPrintOrSerial) { rows.Add(PrintSpeedRow(_panelSpeeds)); }

        StackPanel panel = Panel("Speed");
        foreach (Grid row in rows)
        {
            row.Margin = new Thickness(0, 3);
            panel.Children.Add(row);
        }

        if (host.HasMedia(tape: true) || host.HasMedia(tape: false))
        {
            panel.Children.Add(new HyperlinkButton
            {
                Content = "Media speed support",
                NavigateUri = new("https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Devices.md#media-speed"),
                Padding = new Thickness(0, 4),
            });
        }

        _speedPanel.SetContent(panel);
    }

    private Grid MachineSpeedRow(List<(ComboBox Choice, Func<int> Now)> shown) => SpeedRow(
        shown,
        "Machine",
        [.. s_speeds.Select(SpeedName)],
        () => Math.Max(0, Array.IndexOf(s_speeds, _session.Host.Speed)),
        picked => _session.Host.Speed = s_speeds[picked],
        "Emulation speed, until Retrocore closes. Audio plays only at 1×.");

    private Grid PasteSpeedRow(List<(ComboBox Choice, Func<int> Now)> shown) => SpeedRow(
        shown,
        "Paste",
        ["Normal", "Fast"],
        () => _session.Host.FastPaste ? 1 : 0,
        picked =>
        {
            _settings.FastPaste = _session.Host.FastPaste = picked == 1;
            Keep("pasteSpeed", _session.Configuration["pasteSpeed"] is not null, picked == 1 ? "fast" : "normal");
        },
        "Unthrottle the machine while it types pasted text.");

    private Grid MediaSpeedRow(List<(ComboBox Choice, Func<int> Now)> shown, bool tape) => SpeedRow(
        shown,
        tape ? "Tapes" : "Disks",
        ["Normal", "Fast", "Skip"],
        () => (int)_session.Host.GetMediaSpeed(tape),
        picked =>
        {
            MediaSpeed mode = (MediaSpeed)picked;
            if (tape) { _settings.TapeSpeed = mode; }
            else { _settings.DiskSpeed = mode; }
            _session.Host.SetMediaSpeed(tape, mode);
            bool launched = MediaSpeedPolicy.LaunchMode(_session.Configuration, tape) is not null;
            Keep(tape ? "tapeSpeed" : "diskSpeed", launched, MediaSpeedPolicy.Name(mode));
        },
        "Accelerate or skip supported drive operations.");

    private Grid PrintSpeedRow(List<(ComboBox Choice, Func<int> Now)> shown) => SpeedRow(
        shown,
        "Print / Serial",
        ["Normal", "Fast"],
        () => _session.Host.FastPrint ? 1 : 0,
        picked =>
        {
            _settings.FastPrint = _session.Host.FastPrint = picked == 1;
            Keep("printSpeed", _session.Configuration["printSpeed"] is not null, picked == 1 ? "fast" : "normal");
        },
        "Unthrottle the machine while its printer works or a serial send is making progress.");

    // A speed's row, listed so that it follows when the same speed is changed in the other place it is shown.
    private Grid SpeedRow(
        List<(ComboBox Choice, Func<int> Now)> shown,
        string name,
        string[] items,
        Func<int> now,
        Action<int> set,
        string tooltip)
    {
        ComboBox choice = Options.Choice(items, now());
        choice.SelectionChanged += (_, _) =>
        {
            int picked = choice.SelectedIndex;
            if (picked < 0 || picked == now()) { return; }
            set(picked);
            ShowSpeeds();
        };

        shown.Add((choice, now));
        return Options.Row(name, choice, tooltip);
    }

    // Saves a speed for every machine, and in this one's own configuration if that names the speed.
    private void Keep(string option, bool isLaunched, string value)
    {
        if (isLaunched)
        {
            try
            {
                _session.KeepOption(option, value);
            }
            catch (InvalidOperationException exception)
            {
                _window.Notify($"Retrocore: {exception.Message}");
            }
        }

        _settings.Save();
    }

    private void ShowSpeeds()
    {
        _speedText.Text = SpeedName(_session.Host.Speed);
        foreach ((ComboBox choice, Func<int> now) in _panelSpeeds.Concat(_settingSpeeds))
        {
            choice.SelectedIndex = now();
        }
    }

    private void BuildSound(MachineHost host)
    {
        StackPanel panel = Panel("Sound");
        Slider volume = new()
        {
            Minimum = 0,
            Maximum = 100,
            Value = host.Volume * 100,
            MinHeight = 0,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(8, 0),
        };

        AutomationProperties.SetName(volume, "Volume");

        // Unmuting after a drag down to nothing goes back to where the drag began, and after the arrow keys, to the last
        // level worth hearing.
        bool dragging = false;
        void Drag(bool on)
        {
            dragging = on;
            if (_session.Host.Volume > 0) { _volume = _session.Host.Volume; }
        }

        volume.AddHandler(PointerPressedEvent, (_, _) => Drag(on: true), RoutingStrategies.Tunnel);
        volume.AddHandler(PointerReleasedEvent, (_, _) => Drag(on: false), RoutingStrategies.Tunnel);
        volume.PointerCaptureLost += (_, _) => dragging = false;

        volume.ValueChanged += (_, _) =>
        {
            MachineHost now = _session.Host;
            now.Volume = (float)(volume.Value / 100);
            if (!dragging && volume.Value >= 10) { _volume = now.Volume; }

            // Turning the volume up is asking to hear it.
            if (volume.Value > 0 && now.SoundMode == "off") { SetSound(Heard(now)); }

            KeepVolume();
            ShowSound();
        };

        if (_mute.Parent is Panel old) { old.Children.Remove(_mute); }
        if (_volumeText.Parent is Panel before) { before.Children.Remove(_volumeText); }
        DockPanel line = new() { Height = 44 };
        DockPanel.SetDock(_mute, Dock.Left);
        DockPanel.SetDock(_volumeText, Dock.Right);
        line.Children.AddRange([_mute, _volumeText, volume]);
        panel.Children.Add(line);

        // Off is the mute button's; a machine with only one way to be heard has nothing to pick.
        string[] modes = [.. host.SoundModes.Where(mode => mode != "off")];
        if (modes.Length > 1)
        {
            ComboBox sound = Options.Choice(
                [.. modes.Select(mode => mode == "mockingboard" ? "Speaker + Mockingboard" : "Speaker")],
                Math.Max(0, Array.IndexOf(modes, host.SoundMode == "off" ? Heard(host) : host.SoundMode)));

            sound.SelectionChanged += (_, _) =>
            {
                _heard = modes[Math.Max(0, sound.SelectedIndex)];
                SetSound(_heard);
                ShowSound();
            };

            panel.Children.Add(Row("Plays through", sound, "What the machine's sound comes from"));
        }

        _soundPanel.SetContent(panel);
    }

    private void BuildDisplay(MachineHost host)
    {
        StackPanel panel = Panel("Display");
        ComboBox scale = Options.Choice(["Sharp", "Fit", "Authentic"], (int)_window.Screen.Scaling);
        Grid? width = _window.Screen.HasBeam ? PictureWidth(host.KeyMapName) : null;
        scale.SelectionChanged += (_, _) =>
        {
            _settings.Scaling = _window.Screen.Scaling = (PictureScaling)Math.Max(0, scale.SelectedIndex);
            width?.IsEnabled = _settings.Scaling == PictureScaling.Authentic;
            _settings.Save();
            _window.Screen.InvalidateVisual();
        };

        panel.Children.Add(Row("Scale", scale, "Sharp uses integer pixel scaling. Fit scales to the window. Authentic is the picture's original shape on a period screen, as large as fits with even scan lines, or Sharp's size where lines would blur and it fits."));
        if (width is not null)
        {
            width.IsEnabled = _settings.Scaling == PictureScaling.Authentic;
            panel.Children.Add(width);
        }

        if (_window.Screen.HasBeam)
        {
            string machine = host.KeyMapName;
            ComboBox effect = Options.Choice(["None", "Scanlines"], _settings.ScanLines.Contains(machine) ? 1 : 0);
            effect.SelectionChanged += (_, _) =>
            {
                if (effect.SelectedIndex == 1) { _settings.ScanLines.Add(machine); }
                else { _settings.ScanLines.Remove(machine); }

                _settings.Save();
                _window.Screen.InvalidateVisual();
            };

            panel.Children.Add(Row("Effect", effect, "Scanlines darkens the gaps between lines, as a period screen shows them. Kept for each kind of machine."));
            if (host.Screens.Any(MachineHost.IsColor))
            {
                ComboBox mask = Options.Choice(["None", "Aperture grille", "Shadow mask"], (int)_settings.Masks.GetValueOrDefault(machine));
                mask.SelectionChanged += (_, _) =>
                {
                    if (mask.SelectedIndex > 0) { _settings.Masks[machine] = (PictureMask)mask.SelectedIndex; }
                    else { _settings.Masks.Remove(machine); }

                    _settings.Save();
                    _window.Screen.InvalidateVisual();
                };

                panel.Children.Add(Row("Mask", mask, "The red, green and blue phosphors of a color screen: stripes for an aperture grille, or dots for a shadow mask. Shown on a color screen, once there is enough space for the picture. Kept for each kind of machine."));
            }

            ComboBox persistence = Options.Choice(["None", "Steady", "Short", "Long"], (int)_settings.Persistence.GetValueOrDefault(machine));
            persistence.SelectionChanged += (_, _) =>
            {
                PicturePersistence kind = (PicturePersistence)Math.Max(0, persistence.SelectedIndex);
                if (kind == PicturePersistence.None) { _settings.Persistence.Remove(machine); }
                else { _settings.Persistence[machine] = kind; }

                _settings.Save();
            };

            panel.Children.Add(Row("Persistence", persistence, "Steady blends what flickers every other frame, such as sprites that take turns. Short and Long also let what goes dark fade, as an early green screen and a slow, flicker-free one do. Kept for each kind of machine."));
        }

        if (_window.Screen.Panel is not null)
        {
            string machine = host.KeyMapName;
            ComboBox effect = Options.Choice(["None", "LCD"], _settings.Crystals.Contains(machine) ? 1 : 0);
            Slider contrast = new()
            {
                Minimum = 0,
                Maximum = 100,
                Value = _settings.CrystalContrast,
                TickFrequency = 1,
                IsSnapToTickEnabled = true,
                Width = Options.Width,
                MinHeight = 0,
                IsEnabled = effect.SelectedIndex == 1,
            };

            AutomationProperties.SetName(contrast, "Contrast");
            contrast.ValueChanged += (_, _) =>
            {
                int percent = (int)Math.Round(contrast.Value);
                if (percent == _settings.CrystalContrast) { return; }
                _settings.CrystalContrast = _window.Screen.CrystalContrast = percent;
                _settings.Save();
            };

            effect.SelectionChanged += (_, _) =>
            {
                if (effect.SelectedIndex == 1) { _settings.Crystals.Add(machine); }
                else { _settings.Crystals.Remove(machine); }

                contrast.IsEnabled = effect.SelectedIndex == 1;
                _settings.Save();
            };

            panel.Children.Add(Row("Effect", effect, "LCD shows the gaps between the panel's dots, and how slowly its dots change."));
            panel.Children.Add(Row("Contrast", contrast, "How dark the LCD's dots are, as the machine's display dial sets it."));
        }

        IReadOnlyList<string> screens = host.Screens;
        if (screens.Count > 1)
        {
            ComboBox screen = Options.Choice([.. screens.Select(name => DebugScreens.DisplayName(host.KeyMapName, name))], Math.Max(0, screens.ToList().IndexOf(host.Screen)));
            string[] tips = [.. screens.Select(name => DebugScreens.Describe(host.KeyMapName, name, screens))];
            screen.ContainerPrepared += (_, e) => ToolTip.SetTip(e.Container, tips[e.Index]);
            screen.SelectionChanged += (_, _) =>
            {
                int chosen = Math.Max(0, screen.SelectedIndex);
                _session.Host.Screen = screens[chosen];
                ToolTip.SetTip(screen, ScreenTip(tips[chosen]));
            };

            panel.Children.Add(Row("Screen", screen, ScreenTip(tips[Math.Max(0, screen.SelectedIndex)])));
        }

        if (host.HiresColors is { } colors)
        {
            ComboBox hires = Options.Choice(["Apple IIgs", "Apple IIe"], colors == IHiresColorsTarget.IIe ? 1 : 0);
            hires.SelectionChanged += (_, _) =>
                _session.Host.HiresColors = hires.SelectedIndex == 1 ? IHiresColorsTarget.IIe : IHiresColorsTarget.IIgs;

            panel.Children.Add(Row("Hi-res colors", hires, "The IIgs's own hi-res colors, or a IIe's brighter ones, whose blue and orange are lighter."));
        }

        _displayPanel.SetContent(panel);
    }

    // How wide Authentic shows the machine's picture: a slider, and its value, which sets it back.
    private Grid PictureWidth(string machine)
    {
        const double ValueWidth = 48;
        TextBlock percent = new TextBlock
        {
            FontSize = 13,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        Slider slider = new()
        {
            Minimum = DesktopSettings.MinimumWidth,
            Maximum = DesktopSettings.MaximumWidth,
            Value = _settings.Widths.GetValueOrDefault(machine, 100),
            TickFrequency = 5,
            SmallChange = 5,
            LargeChange = 5,
            IsSnapToTickEnabled = true,
            Width = Options.Width - ValueWidth,
            MinHeight = 0,
        };

        FlatButton reset = new(percent, "Set the width back to the machine's own", rest: null, Palette.StatusHover)
        {
            Width = ValueWidth,
            Height = 22,
        };

        AutomationProperties.SetName(slider, "Picture width");
        AutomationProperties.SetName(reset, "Reset picture width");
        percent.Text = $"{(int)Math.Round(slider.Value)}%";
        reset.Click += (_, _) => slider.Value = 100;
        reset.PropertyChanged += (_, e) =>
        {
            if (e.Property == IsEffectivelyEnabledProperty) { percent.Opacity = reset.IsEffectivelyEnabled ? 1 : 0.4; }
        };

        slider.ValueChanged += (_, _) =>
        {
            int chosen = (int)Math.Round(slider.Value);
            percent.Text = $"{chosen}%";
            if (chosen == _settings.Widths.GetValueOrDefault(machine, 100)) { return; }
            if (chosen == 100) { _settings.Widths.Remove(machine); }
            else { _settings.Widths[machine] = chosen; }

            _settings.Save();
            _window.Screen.InvalidateVisual();
        };

        return Row(
            "Picture width",
            new StackPanel { Orientation = Orientation.Horizontal, Children = { slider, reset } },
            "How wide Authentic makes the picture, as a monitor's own width control does, as far as the window has room. 100% is the shape worked out for the machine. Kept for each kind of machine.");
    }

    private static string ScreenTip(string chosen) => $"The monitor that shows the picture.\n\n{chosen}";

    private static StackPanel Panel(string title) => new()
    {
        Margin = new Thickness(RowMargin, 10, RowMargin, 12),
        Children = { StatusPanel.Title(title) },
    };

    private static Grid Row(string name, Control control, string tooltip)
    {
        Grid row = Options.Row(name, control, tooltip);
        row.Margin = new Thickness(0, 3);
        return row;
    }

    private static FlatButton Item(Control content, string tip) => new(content, tip, rest: null, Palette.StatusHover)
    {
        Height = 22,
        Padding = new Thickness(5, 0),
    };

    private static Border Divider() => new Border
    {
        Width = 1,
        Height = 12,
        Margin = new Thickness(6, 0),
        VerticalAlignment = VerticalAlignment.Center,
    }.Themed(Border.BackgroundProperty, Palette.Border);
}