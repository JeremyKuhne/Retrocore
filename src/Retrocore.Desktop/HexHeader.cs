// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The headings over a <see cref="HexView"/>'s columns, as the memory window has them.
/// </summary>
internal sealed class HexHeader : Decorator
{
    /// <summary>
    ///  Defines the brush of the line under the headings.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> LineProperty = AvaloniaProperty.Register<HexHeader, IBrush?>(nameof(Line));

    private readonly HexView _view;
    private readonly FlatButton _ascii = FlatButton.Icon("symbol-text", "Show ASCII Instead of the Machine's Characters");

    // Where the characters are, or -1 to place them again.
    private double _characters = -1;

    /// <summary>
    ///  Makes the headings.
    /// </summary>
    /// <param name="view">The bytes they are over.</param>
    internal HexHeader(HexView view)
    {
        _view = view;
        Height = 24;
        _ascii.HorizontalAlignment = HorizontalAlignment.Left;
        _ascii.IsVisible = false;
        Child = _ascii;
    }

    /// <summary>
    ///  Occurs when the button that changes between the machine's characters and ASCII is clicked.
    /// </summary>
    internal event EventHandler? Switched
    {
        add => _ascii.Click += value;
        remove => _ascii.Click -= value;
    }

    /// <summary>
    ///  Shows what the characters are.
    /// </summary>
    /// <param name="hasMachine">Whether there are a machine's characters to change to.</param>
    /// <param name="isAscii">Whether they are ASCII.</param>
    internal void Show(bool hasMachine, bool isAscii)
    {
        _ascii.IsVisible = hasMachine;
        _ascii.Down = isAscii;
        _characters = -1;
        Follow();
    }

    /// <summary>
    ///  Goes with the columns, which move when the addresses take more digits.
    /// </summary>
    internal void Follow()
    {
        double characters = _view.CharacterAt(0);
        if (characters == _characters) { return; }
        _characters = characters;
        _ascii.Margin = new Thickness(characters + _view.Line("Text", brush: null).Width + 6, 0, 0, 1);
        InvalidateVisual();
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
