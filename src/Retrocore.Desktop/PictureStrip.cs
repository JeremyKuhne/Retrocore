// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A title's pictures as a row of small ones with what each is of under it, and a place to add another.
/// </summary>
internal sealed class PictureStrip : WrapPanel
{
    private const double ThumbWidth = 52;
    private const double ThumbHeight = 42;
    private const double LabelWidth = 72;

    private readonly List<(TitleExtra Extra, Border Frame)> _thumbs = [];

    /// <summary>
    ///  Creates it, with no pictures.
    /// </summary>
    internal PictureStrip()
    {
        ItemSpacing = 2;
        LineSpacing = 2;
    }

    /// <summary>
    ///  Raised with the picture that is clicked.
    /// </summary>
    internal event EventHandler<TitleExtra>? Chosen;

    /// <summary>
    ///  Raised to add a picture.
    /// </summary>
    internal event EventHandler? AddAsked;

    /// <summary>
    ///  Shows pictures in place of those before.
    /// </summary>
    /// <param name="pictures">The pictures.</param>
    /// <param name="adds">Whether another can be added.</param>
    /// <param name="most">How many show, with a count of the rest.</param>
    internal void Show(IReadOnlyList<TitleExtra> pictures, bool adds, int most = int.MaxValue)
    {
        Children.Clear();
        _thumbs.Clear();

        // The place of the last one says how many more there are.
        int shown = pictures.Count > most ? most - 1 : pictures.Count;
        foreach (TitleExtra extra in pictures.Take(shown)) { Children.Add(Thumb(extra)); }
        if (shown < pictures.Count)
        {
            TextBlock count = Label(13);
            count.Text = $"+{pictures.Count - shown:N0}";
            TitleExtra next = pictures[shown];
            FlatButton more = Tile(Framed(count), "More", $"Show the other {pictures.Count - shown:N0} pictures");
            more.Click += (_, _) => Chosen?.Invoke(this, next);
            Children.Add(more);
        }

        if (!adds) { return; }
        Rectangle dashes = new Rectangle
        {
            RadiusX = 4,
            RadiusY = 4,
            StrokeThickness = 1,
            StrokeDashArray = [3, 3]
        }.Themed(Shape.StrokeProperty, Palette.Dim);

        Control plus = Codicon.Create("add");
        plus.HorizontalAlignment = HorizontalAlignment.Center;
        plus.VerticalAlignment = VerticalAlignment.Center;
        FlatButton add = Tile(
            new Panel { Width = ThumbWidth, Height = ThumbHeight, Children = { dashes, plus } },
            "Add",
            "Add Pictures…");

        add.Click += (_, _) => AddAsked?.Invoke(this, EventArgs.Empty);
        Children.Add(add);
    }

    /// <summary>
    ///  Gets whether a picture is one of those that show.
    /// </summary>
    /// <param name="extra">The picture.</param>
    /// <returns>Whether it shows, and is not only counted.</returns>
    internal bool Has(TitleExtra extra) => _thumbs.Exists(each => each.Extra == extra);

    /// <summary>
    ///  Outlines the picture that shows large.
    /// </summary>
    /// <param name="extra">The picture, or null for none.</param>
    internal void Mark(TitleExtra? extra)
    {
        foreach ((TitleExtra each, Border frame) in _thumbs)
        {
            frame.Themed(Border.BorderBrushProperty, each == extra ? Palette.Button : Palette.Clear);
        }
    }

    /// <summary>
    ///  Gets what a picture's kind is called.
    /// </summary>
    /// <param name="kind">The kind, as the library has it.</param>
    /// <returns>The name, such as <c>Screen</c>.</returns>
    internal static string NameOf(string kind) => kind switch
    {
        "screenshot" => "Screen",
        "" => "Picture",
        _ => char.ToUpperInvariant(kind[0]) + kind[1..]
    };

    /// <summary>
    ///  Gets what a picture is called: the name that the library gives it, or else its kind.
    /// </summary>
    /// <param name="extra">The picture.</param>
    /// <returns>The name.</returns>
    internal static string NameOf(TitleExtra extra) => LibraryTitles.Text(extra.Extra, "name") ?? NameOf(extra.Kind);

    private FlatButton Thumb(TitleExtra extra)
    {
        Image image = new() { Stretch = Stretch.Uniform };
        RenderOptions.SetBitmapInterpolationMode(image, BitmapInterpolationMode.HighQuality);
        Border frame = Framed(image);
        _thumbs.Add((extra, frame));
        FlatButton button = Tile(frame, NameOf(extra), extra.Name);
        button.Click += (_, _) => Chosen?.Invoke(this, extra);
        _ = Fill();
        return button;

        async Task Fill() => image.Source = await PictureCache.Get(extra, () => _thumbs.Exists(each => each.Frame == frame));
    }

    private static Border Framed(Control content) => new Border
    {
        Width = ThumbWidth,
        Height = ThumbHeight,
        BorderThickness = new Thickness(2),
        CornerRadius = new CornerRadius(4),
        ClipToBounds = true,
        Child = content
    }.Themed(Border.BackgroundProperty, Palette.Input).Themed(Border.BorderBrushProperty, Palette.Clear);

    private static FlatButton Tile(Control content, string text, string name)
    {
        TextBlock label = Label(11);
        label.Text = text;
        label.MaxWidth = LabelWidth;
        label.TextTrimming = TextTrimming.CharacterEllipsis;
        StackPanel tile = new() { Spacing = 3, Children = { content, label } };
        FlatButton button = new(tile, name, rest: null, Palette.ToolbarHover)
        {
            Padding = new Thickness(1), CornerRadius = new CornerRadius(5)
        };

        AutomationProperties.SetName(button, name);
        return button;
    }

    private static TextBlock Label(double size) => new TextBlock
    {
        FontSize = size, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, Palette.Dim);
}
