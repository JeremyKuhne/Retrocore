// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;

namespace Retrocore.Desktop;

/// <summary>
///  The settings' card about the app: its icon, version and links, a newer version, and how often to look for one.
/// </summary>
internal sealed class AboutCard : Border
{
    private const double CardWidth = 336;

    /// <summary>
    ///  Creates the card.
    /// </summary>
    /// <param name="update">What there is to say of a newer version.</param>
    /// <param name="checks">How often to look for one, or null for a copy that can't update itself.</param>
    internal AboutCard(UpdateView update, Control? checks)
    {
        Width = CardWidth;
        Margin = new Thickness(20, 4, 12, 8);
        HorizontalAlignment = HorizontalAlignment.Left;
        BorderThickness = new Thickness(1);
        CornerRadius = new CornerRadius(3);
        this.Themed(BorderBrushProperty, Palette.WidgetBorder);

        StackPanel rows = new() { Children = { Row(Title(), 58), Line(), Row(update, 56) } };
        if (checks is not null) { rows.Children.AddRange([Line(), Row(Named("Automatically check", checks), 42)]); }
        Child = rows;
    }

    /// <summary>
    ///  Gets where the app's icon is.
    /// </summary>
    internal static Uri AppIcon { get; } = new("avares://retrocore-desktop/Assets/app.ico");

    private static Grid Title()
    {
        using Stream icon = AssetLoader.Open(AppIcon);
        Image image = new()
        {
            Source = new Bitmap(icon),
            Width = 32,
            Height = 32,
            Margin = new Thickness(0, 0, 12, 0),
        };

        RenderOptions.SetBitmapInterpolationMode(image, BitmapInterpolationMode.HighQuality);
        TextBlock name = new TextBlock
        {
            Text = "Retrocore",
            FontSize = 15,
            FontWeight = FontWeight.SemiBold,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        SelectableTextBlock version = new SelectableTextBlock
        {
            Text = $"Version {AppUpdates.Version}",
            FontSize = 12,
            Opacity = 0.7,
        }.Themed(SelectableTextBlock.ForegroundProperty, Palette.Text);

        StackPanel links = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 14,
            VerticalAlignment = VerticalAlignment.Center,
            Children =
            {
                UpdateView.Link("GitHub", AppUpdates.HomePage),
                UpdateView.Link("Licenses", $"{AppUpdates.HomePage}/blob/main/THIRD-PARTY-NOTICES"),
            },
        };

        StackPanel named = new()
        {
            VerticalAlignment = VerticalAlignment.Center,
            Children = { name, version },
        };

        Grid.SetColumn(named, 1);
        Grid.SetColumn(links, 2);
        return new Grid
        {
            ColumnDefinitions = [new ColumnDefinition(GridLength.Auto), new ColumnDefinition(GridLength.Star), new ColumnDefinition(GridLength.Auto)],
            Children = { image, named, links },
        };
    }

    private static Grid Named(string name, Control control)
    {
        TextBlock label = new TextBlock
        {
            Text = name,
            FontSize = 13,
            VerticalAlignment = VerticalAlignment.Center,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        Grid.SetColumn(control, 1);
        return new Grid
        {
            ColumnDefinitions = [new ColumnDefinition(GridLength.Star), new ColumnDefinition(GridLength.Auto)],
            Children = { label, control },
        };
    }

    private static Border Row(Control content, double height)
    {
        content.VerticalAlignment = VerticalAlignment.Center;
        return new Border
        {
            MinHeight = height,
            Padding = new Thickness(12, 8),
            Child = content,
        };
    }

    private static Border Line() => new Border { Height = 1 }.Themed(BackgroundProperty, Palette.WidgetBorder);
}
