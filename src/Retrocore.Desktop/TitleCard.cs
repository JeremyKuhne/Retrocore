// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;

namespace Retrocore.Desktop;

/// <summary>
///  A title in the media library's covers: the picture it is known by, its name and its year.
/// </summary>
internal sealed class TitleCard : StackPanel
{
    private const double Largest = 124;

    private readonly TitleExtra? _cover;
    private readonly Panel _picture = new()
    {
        Height = Largest,
        Width = Largest,
        HorizontalAlignment = HorizontalAlignment.Center
    };

    private bool _isShown;

    /// <summary>
    ///  Makes the card.
    /// </summary>
    /// <param name="item">The title's row.</param>
    internal TitleCard(MediaItem item)
    {
        Spacing = 4;
        Margin = new Thickness(6, 8);

        // The whole card takes the pointer, not only what is drawn.
        Background = Brushes.Transparent;
        TextBlock name = Label(13, Palette.Text);
        name.Text = item.Name;
        name.Margin = new Thickness(0, 4, 0, 0);
        TextBlock year = Label(12, Palette.Dim);
        year.Text = item.Size?.ToString(CultureInfo.InvariantCulture) ?? "";
        Children.AddRange([_picture, name, year]);
        _cover = item.Entry is { } entry ? TitleExtra.PictureOf(TitleExtra.Of(entry.Library, entry.Title)) : null;
        _picture.Children.Add(StandIn());
        ToolTip.SetTip(this, item.Problem is null ? item.Name : $"{item.Name}\n{item.Problem}");
        AutomationProperties.SetName(this, $"{item.Name} {year.Text}".Trim());
    }

    /// <inheritdoc/>
    protected override void OnAttachedToVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnAttachedToVisualTree(e);
        _isShown = true;
        if (_cover is not null) { _ = ShowCover(_cover); }
    }

    /// <inheritdoc/>
    protected override void OnDetachedFromVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnDetachedFromVisualTree(e);
        _isShown = false;
    }

    private async Task ShowCover(TitleExtra cover)
    {
        if (await PictureCache.Get(cover, () => _isShown) is not { } picture) { return; }
        Image image = new()
        {
            Source = picture,
            Stretch = Stretch.Uniform,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center
        };

        RenderOptions.SetBitmapInterpolationMode(image, BitmapInterpolationMode.HighQuality);
        _picture.Children.Clear();
        _picture.Children.Add(new Border
        {
            Child = image,
            CornerRadius = new CornerRadius(4),
            ClipToBounds = true,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center
        });
    }

    // What shows for a title with no picture, and until its picture is read.
    private static Border StandIn()
    {
        Control icon = Codicon.Create("extensions", Palette.Dim, 32);
        icon.HorizontalAlignment = HorizontalAlignment.Center;
        icon.VerticalAlignment = VerticalAlignment.Center;
        return new Border
        {
            Width = 96,
            CornerRadius = new CornerRadius(4),
            BorderThickness = new Thickness(1),
            Child = icon
        }.Themed(Border.BackgroundProperty, Palette.Input).Themed(Border.BorderBrushProperty, Palette.Border);
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        TextAlignment = TextAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis
    }.Themed(TextBlock.ForegroundProperty, colour);
}
