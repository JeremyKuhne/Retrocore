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
///  The rows of options in the status bar's panels and in Settings: a label, then a control at the same edge in every row,
///  drawn at VS Code's sizes, 26 pixels tall with 13 pixel text.
/// </summary>
internal static class Options
{
    /// <summary>
    ///  The drop-downs' and sliders' width, the same in every row so the column lines up.
    /// </summary>
    internal const double Width = 200;

    private const double LabelWidth = 90;

    /// <summary>
    ///  Makes a drop-down.
    /// </summary>
    /// <param name="items">Its items.</param>
    /// <param name="selected">The one selected.</param>
    /// <returns>The drop-down.</returns>
    internal static ComboBox Choice(string[] items, int selected) => new()
    {
        ItemsSource = items,
        SelectedIndex = selected,
        Width = Width,
        MinHeight = 26,
        Height = 26,
        Padding = new Thickness(6, 0, 0, 0),
        FontSize = 13,
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center,
    };

    /// <summary>
    ///  Makes a row: the option's name and its control.
    /// </summary>
    /// <param name="name">The option's name.</param>
    /// <param name="control">Its control.</param>
    /// <param name="tooltip">What it does, or null.</param>
    /// <returns>The row.</returns>
    internal static Grid Row(string name, Control control, string? tooltip = null)
    {
        control.HorizontalAlignment = HorizontalAlignment.Left;
        control.VerticalAlignment = VerticalAlignment.Center;
        if (tooltip is not null) { ToolTip.SetTip(control, tooltip); }

        // The label beside it is visual only, so the control carries its name for a screen reader.
        if (AutomationProperties.GetName(control) is null) { AutomationProperties.SetName(control, name); }
        TextBlock label = new TextBlock
        {
            Text = name,
            FontSize = 13,
            VerticalAlignment = VerticalAlignment.Center,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        Grid.SetColumn(control, 1);
        return new Grid
        {
            ColumnDefinitions = [new ColumnDefinition(new GridLength(LabelWidth)), new ColumnDefinition(GridLength.Star)],
            Margin = new Thickness(20, 3, 12, 3),
            MinHeight = 26,
            Children = { label, control },
        };
    }

    /// <summary>
    ///  Makes a line of small text under a row's control, about it.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The line.</returns>
    internal static TextBlock Hint(string text) => Small(text, new Thickness(20 + LabelWidth, 0, 12, 4), Width);

    /// <summary>
    ///  Makes a sentence or two on what a section's settings are for.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The text, wrapped so the pane is no wider for it.</returns>
    internal static TextBlock Note(string text) => Small(text, new Thickness(20, 2, 12, 4), LabelWidth + Width);

    /// <summary>
    ///  Gets a folder's path, cut in the middle where it is long, so the pane is no wider for it: its start, and as much
    ///  of its end as fits.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path, as <c>C:\Users\...\Documents\Retrocore</c>.</returns>
    internal static string Shorten(string path)
    {
        const int Longest = 44;
        if (path.Length <= Longest) { return path; }
        char separator = Path.DirectorySeparatorChar;
        string[] parts = path.Split(separator);
        for (int kept = 2; kept > 0 && parts.Length > kept + 2; kept--)
        {
            string cut = string.Join(separator, [parts[0], parts[1], "...", .. parts[^kept..]]);
            if (cut.Length <= Longest) { return cut; }
        }

        return $"...{path[^(Longest - 3)..]}";
    }

    /// <summary>
    ///  Makes a button that stands under a section's text.
    /// </summary>
    /// <param name="label">Its label.</param>
    /// <param name="tooltip">What it does.</param>
    /// <returns>The button.</returns>
    internal static FlatButton Button(string label, string tooltip)
    {
        FlatButton button = FlatButton.Text(label, primary: false, tooltip);
        button.MinWidth = 0;
        button.Focusable = true;
        button.HorizontalAlignment = HorizontalAlignment.Left;
        button.Margin = new Thickness(20, 4, 12, 4);
        return button;
    }

    private static TextBlock Small(string text, Thickness margin, double width) => new TextBlock
    {
        Text = text,
        TextWrapping = TextWrapping.Wrap,
        FontSize = 12,
        Opacity = 0.7,
        MaxWidth = width,
        HorizontalAlignment = HorizontalAlignment.Left,
        VerticalAlignment = VerticalAlignment.Center,
        Margin = margin,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);
}