// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Avalonia.Controls.Templates;
using Avalonia.Layout;
using Avalonia.Media;
using Path = Avalonia.Controls.Shapes.Path;

namespace Retrocore.Desktop;

/// <summary>
///  The list of the ways a comparison is laid out, each with an icon of its lines.
/// </summary>
internal sealed class LayoutChoice : ComboBox
{
    private static readonly DiffLayout[] s_layouts = [DiffLayout.Inline, DiffLayout.Both, DiffLayout.Left, DiffLayout.Right];

    private bool _isPainting;

    /// <summary>
    ///  Makes it, with all of them.
    /// </summary>
    internal LayoutChoice()
    {
        Width = 104;
        MinHeight = 24;
        Height = 24;
        Padding = new Thickness(6, 0, 0, 0);
        FontSize = 12;
        CornerRadius = new CornerRadius(2);
        VerticalAlignment = VerticalAlignment.Center;
        VerticalContentAlignment = VerticalAlignment.Center;
        ItemsSource = s_layouts;
        ItemTemplate = new FuncDataTemplate<DiffLayout>((layout, _) => Item(layout));
        AutomationProperties.SetName(this, "Layout");
        ToolTip.SetTip(this, "Layout");
        SelectionChanged += (_, _) =>
        {
            if (!_isPainting && SelectedIndex is >= 0 and int at) { Chosen?.Invoke(this, s_layouts[at]); }
        };
    }

    /// <summary>
    ///  Raised with the one that was chosen.
    /// </summary>
    internal event EventHandler<DiffLayout>? Chosen;

    /// <inheritdoc/>
    protected override Type StyleKeyOverride => typeof(ComboBox);

    /// <summary>
    ///  Shows which it is.
    /// </summary>
    /// <param name="layout">The layout.</param>
    internal void Paint(DiffLayout layout)
    {
        _isPainting = true;
        SelectedIndex = s_layouts.IndexOf(layout);
        _isPainting = false;
    }

    private static StackPanel Item(DiffLayout layout) => new()
    {
        Orientation = Orientation.Horizontal,
        Spacing = 7,
        Children = { Icon(layout), new TextBlock { Text = $"{layout}", VerticalAlignment = VerticalAlignment.Center } }
    };

    // Lines as the layout has them: red for the first side's and green for the second's, and faint for a side that is not
    // shown.
    private static Panel Icon(DiffLayout layout)
    {
        Panel icon = new() { Width = 16, Height = 16, VerticalAlignment = VerticalAlignment.Center };
        if (layout == DiffLayout.Inline)
        {
            Add("M1.5,2.5 H14.5 M1.5,13.5 H14.5", Palette.Icon);
            Add("M1,5.5 H15", Palette.RemovedText, thickness: 3);
            Add("M1,10.5 H15", Palette.AddedText, thickness: 3);
            return icon;
        }

        if (layout == DiffLayout.Right)
        {
            Add("M1.5,3.5 H6.5 M1.5,7.5 H6.5 M1.5,11.5 H6.5", Palette.Icon, isFaint: true);
        }
        else
        {
            Add("M1.5,3.5 H6.5 M1.5,11.5 H6.5", Palette.Icon);
            Add("M1,7.5 H7", Palette.RemovedText, thickness: 3);
        }

        if (layout == DiffLayout.Left)
        {
            Add("M9.5,3.5 H14.5 M9.5,7.5 H14.5 M9.5,11.5 H14.5", Palette.Icon, isFaint: true);
        }
        else
        {
            Add("M9.5,3.5 H14.5 M9.5,11.5 H14.5", Palette.Icon);
            Add("M9,7.5 H15", Palette.AddedText, thickness: 3);
        }

        return icon;

        void Add(string lines, string colour, double thickness = 1, bool isFaint = false) => icon.Children.Add(new Path
        {
            Data = StreamGeometry.Parse(lines),
            StrokeThickness = thickness,
            StrokeLineCap = thickness == 1 ? PenLineCap.Round : PenLineCap.Flat,
            Width = 16,
            Height = 16,
            Stretch = Stretch.None,
            Opacity = isFaint ? 0.4 : 1
        }.Themed(Shape.StrokeProperty, colour));
    }
}
