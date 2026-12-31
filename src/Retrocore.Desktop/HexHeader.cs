// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The headings over a <see cref="HexView"/>'s columns, as the memory window has them.
/// </summary>
internal sealed class HexHeader : Control
{
    /// <summary>
    ///  Defines the brush of the line under the headings.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> LineProperty = AvaloniaProperty.Register<HexHeader, IBrush?>(nameof(Line));

    private readonly HexView _view;

    /// <summary>
    ///  Makes the headings.
    /// </summary>
    /// <param name="view">The bytes they are over.</param>
    internal HexHeader(HexView view)
    {
        _view = view;
        Height = 24;
    }

    /// <summary>
    ///  Gets the colour of the line under the headings.
    /// </summary>
    internal IBrush? Line => GetValue(LineProperty);

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        context.FillRectangle(_view.Background ?? Brushes.Transparent, new Rect(Bounds.Size));
        Draw("Addr", HexView.AddressAt);
        Draw("Text", _view.CharacterAt(0));
        for (int index = 0; index < HexView.RowLength; index++)
        {
            Draw(index.ToString("X2", CultureInfo.InvariantCulture), _view.HexAt(index));
        }

        context.FillRectangle(Line ?? Brushes.Transparent, new Rect(0, Bounds.Height - 1, Bounds.Width, 1));

        void Draw(string name, double x)
        {
            FormattedText text = _view.Line(name, _view.Dim);
            context.DrawText(text, new Point(x, Math.Floor((Bounds.Height - 1 - text.Height) / 2)));
        }
    }

    /// <inheritdoc/>
    protected override void OnPropertyChanged(AvaloniaPropertyChangedEventArgs change)
    {
        base.OnPropertyChanged(change);
        if (change.Property == LineProperty) { InvalidateVisual(); }
    }
}
