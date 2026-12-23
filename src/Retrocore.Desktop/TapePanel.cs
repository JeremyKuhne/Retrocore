// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A tape's files along its length, in the preview's place, each as wide as it takes to play, with their times below, and
///  between them the sound of one that is a recording.
/// </summary>
internal sealed class TapePanel : DockPanel
{
    private const double StripHeight = 56;
    private const double SignalHeight = 96;

    private readonly Grid _strip = new() { Height = StripHeight, Margin = new Thickness(12, 4) };
    private readonly SignalView _signal = new() { Height = SignalHeight, Margin = new Thickness(12, 4) };
    private readonly TextBox _times;
    private readonly List<(string Path, Border Part)> _parts = [];

    /// <summary>
    ///  Makes the panel, with no tape yet.
    /// </summary>
    /// <param name="font">The font of the times, whose characters are of one width.</param>
    internal TapePanel(FontFamily font)
    {
        _times = new TextBox
        {
            IsReadOnly = true,
            AcceptsReturn = true,
            FontFamily = font,
            FontSize = 13,
            BorderThickness = new Thickness(0),
            Background = Brushes.Transparent,
            Padding = new Thickness(12, 4),
            TextWrapping = TextWrapping.NoWrap
        };

        AutomationProperties.SetName(_times, "The tape's files and when they play");
        Palette.Alias(
            _times,
            ("TextControlBackground", Palette.Editor),
            ("TextControlBackgroundPointerOver", Palette.Editor),
            ("TextControlBackgroundFocused", Palette.Editor));

        _signal.Themed(SignalView.SoundProperty, Palette.Focus);
        AutomationProperties.SetName(_signal, "The recording's sound");
        SetDock(_strip, Dock.Top);
        SetDock(_signal, Dock.Top);
        Children.AddRange([_strip, _signal, _times]);
    }

    /// <summary>
    ///  Occurs when a file's part is clicked, with its path.
    /// </summary>
    internal event EventHandler<string>? Chosen;

    /// <summary>
    ///  Gets the times, for the tour.
    /// </summary>
    internal string Times => _times.Text ?? "";

    /// <summary>
    ///  Gets the paths of the files whose parts are marked, for the tour.
    /// </summary>
    internal IEnumerable<string> Marked => _parts.Where(part => part.Part.BorderThickness.Left > 1).Select(part => part.Path);

    /// <summary>
    ///  Gets the sound shown, or null for none, for the tour.
    /// </summary>
    internal WaveSignal? Signal => _signal.IsVisible ? _signal.Signal : null;

    /// <summary>
    ///  Gives the times the keyboard.
    /// </summary>
    internal void FocusTimes() => _times.Focus();

    /// <summary>
    ///  Shows a tape.
    /// </summary>
    /// <param name="tape">The tape, or null for a recording that no files read from.</param>
    /// <param name="selected">The paths of the files to mark.</param>
    /// <param name="signal">The recording's sound, or null for no recording, or one that is still being read.</param>
    internal void Show(ITapeVolume? tape, IReadOnlyCollection<string> selected, WaveSignal? signal)
    {
        _signal.Show(signal);
        _signal.IsVisible = signal is not null;
        _strip.IsVisible = tape is not null;
        _parts.Clear();
        _strip.Children.Clear();
        _strip.ColumnDefinitions.Clear();
        if (tape is null)
        {
            _times.Text = signal is null
                ? "Reading the sound."
                : $"{TimeSpan.FromSeconds(signal.Seconds):h\\:mm\\:ss} of sound, from which no files read.";

            return;
        }

        IReadOnlyList<TapePart> parts = tape.Parts;
        IReadOnlyList<string> lines = TapeListing.Lines(tape);
        for (int index = 0; index < parts.Count; index++)
        {
            TapePart part = parts[index];
            double seconds = Math.Max(part.Length.TotalSeconds, 0.1);
            _strip.ColumnDefinitions.Add(new ColumnDefinition(seconds, GridUnitType.Star) { MinWidth = 6 });
            Border file = Part(part, isSelected: selected.Contains(part.Path));
            ToolTip.SetTip(file, Tip.Escape(lines[index + 1].Trim()));
            Grid.SetColumn(file, index);
            _strip.Children.Add(file);
            _parts.Add((part.Path, file));
        }

        _times.Text = string.Join('\n', lines);
    }

    private Border Part(TapePart part, bool isSelected)
    {
        TextBlock name = new()
        {
            Text = part.Path,
            FontSize = 12,
            Margin = new Thickness(4, 0),
            TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center
        };

        name.Themed(TextBlock.ForegroundProperty, Palette.Text);
        Border file = new()
        {
            Child = name,
            Margin = new Thickness(0, 0, 1, 0),
            BorderThickness = new Thickness(isSelected ? 2 : 1)
        };

        file.Themed(Border.BorderBrushProperty, isSelected ? Palette.Focus : Palette.Border);
        file.Themed(Border.BackgroundProperty, Palette.Editor);
        file.PointerPressed += (_, e) =>
        {
            Chosen?.Invoke(this, part.Path);
            e.Handled = true;
        };

        return file;
    }
}
