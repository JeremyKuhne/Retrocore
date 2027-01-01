// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Controls.Templates;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Styling;

namespace Retrocore.Desktop;

/// <summary>
///  The ROM library's list of a piece of hardware's sets and ROMs, in three columns.
/// </summary>
internal sealed class RomTable : ListBox
{
    private IReadOnlyList<RomLine> _lines = [];
    private bool _showing;

    /// <summary>
    ///  Creates it, empty.
    /// </summary>
    internal RomTable()
    {
        Background = Brushes.Transparent;
        BorderThickness = default;
        Padding = default;
        ScrollViewer.SetHorizontalScrollBarVisibility(this, ScrollBarVisibility.Disabled);
        AutomationProperties.SetName(this, "ROM sets and ROMs");
        ItemTemplate = new FuncDataTemplate<RomLine>((line, _) => line is null ? new Panel() : Line(line));
        Styles.Add(new Style(x => x.OfType<ListBoxItem>())
        {
            Setters =
            {
                new Setter(PaddingProperty, new Thickness(8, 0)),
                new Setter(MinHeightProperty, 0.0),
                new Setter(HeightProperty, 24.0),
            }
        });

        ContainerPrepared += (_, e) =>
        {
            if (e.Index < 0 || e.Index >= _lines.Count) { return; }
            RomLine line = _lines[e.Index];
            e.Container.IsEnabled = !line.IsHeading;
            e.Container.Margin = new Thickness(0, line.IsHeading && e.Index > 0 ? 14 : 0, 0, 0);
            string spoken = line.IsHeading ? line.Name : $"{line.Name}, {line.Use}, {line.State}";
            AutomationProperties.SetName(e.Container, spoken);
        };

        SelectionChanged += (_, _) =>
        {
            if (!_showing && SelectedItem is RomLine { IsHeading: false } line) { Chosen?.Invoke(line.Id); }
        };
    }

    /// <inheritdoc/>
    protected override Type StyleKeyOverride => typeof(ListBox);

    /// <summary>
    ///  Gets or sets what to do when a line is chosen, given its identity.
    /// </summary>
    internal Action<string>? Chosen { get; set; }

    /// <summary>
    ///  Gets the lines shown.
    /// </summary>
    internal IReadOnlyList<RomLine> Lines => _lines;

    /// <summary>
    ///  Shows lines in place of those before.
    /// </summary>
    /// <param name="lines">The lines.</param>
    /// <param name="selected">The identity of the one selected, or null for none.</param>
    internal void Show(IReadOnlyList<RomLine> lines, string? selected)
    {
        _showing = true;
        if (!lines.SequenceEqual(_lines))
        {
            _lines = lines;
            ItemsSource = lines;
        }

        SelectedItem = lines.FirstOrDefault(line => line.Id == selected && !line.IsHeading);
        if (SelectedItem is { } item) { ScrollIntoView(item); }
        _showing = false;
    }

    private static Grid Line(RomLine line)
    {
        string colour = line.IsHeading ? Palette.Dim : Palette.Text;
        double size = line.IsHeading ? 12 : 13;
        Grid cells = new() { ColumnDefinitions = ColumnDefinitions.Parse("46*,26*,28*") };
        DockPanel name = new();
        if (line.Icon is { } icon)
        {
            Control drawn = Codicon.Create(line.IsMissing ? "error" : icon, line.IsMissing ? Palette.Error : Palette.Icon);
            drawn.Margin = new Thickness(0, 0, 8, 0);

            // Its thin lines get coloured edges when it is drawn as text is.
            TextOptions.SetTextRenderingMode(drawn, TextRenderingMode.Antialias);
            DockPanel.SetDock(drawn, Dock.Left);
            name.Children.Add(drawn);
        }

        name.Children.Add(Cell(line.Name, colour, size));
        TextBlock use = Cell(line.Use, Palette.Dim, 12);
        TextBlock state = Cell(line.State, Palette.Dim, 12);
        Grid.SetColumn(use, 1);
        Grid.SetColumn(state, 2);
        cells.Children.AddRange([name, use, state]);
        return cells;
    }

    private static TextBlock Cell(string text, string colour, double size) => new TextBlock
    {
        Text = text,
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
        Margin = new Thickness(0, 0, 8, 0),
    }.Themed(TextBlock.ForegroundProperty, colour);
}
