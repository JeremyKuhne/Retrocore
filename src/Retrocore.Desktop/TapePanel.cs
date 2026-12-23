// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A tape's files along its length, in the preview's place, each as wide as it takes to play, with their times below.
/// </summary>
internal sealed class TapePanel : DockPanel
{
    private const double StripHeight = 56;

    private readonly Grid _strip = new() { Height = StripHeight, Margin = new Thickness(12, 4) };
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

        SetDock(_strip, Dock.Top);
        Children.AddRange([_strip, _times]);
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
    ///  Gives the times the keyboard.
    /// </summary>
    internal void FocusTimes() => _times.Focus();

    /// <summary>
    ///  Shows a tape.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="selected">The paths of the files to mark.</param>
    internal void Show(ITapeVolume tape, IReadOnlyCollection<string> selected)
    {
        _parts.Clear();
        _strip.Children.Clear();
        _strip.ColumnDefinitions.Clear();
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
