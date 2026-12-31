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
///  The headings over the bytes of a <see cref="DiffView"/>, as <see cref="HexHeader"/> has them, over each side.
/// </summary>
internal sealed class DiffHeader : Decorator
{
    private readonly DiffView _view;
    private readonly FlatButton[] _buttons;

    /// <summary>
    ///  Makes the headings.
    /// </summary>
    /// <param name="view">What they are over.</param>
    internal DiffHeader(DiffView view)
    {
        _view = view;
        Height = 24;
        ClipToBounds = true;
        _buttons = [.. Enumerable.Range(0, 2).Select(_ => FlatButton.Icon("symbol-text", "Show ASCII Instead of the Machine's Characters"))];
        Panel panel = new();
        foreach (FlatButton button in _buttons)
        {
            button.HorizontalAlignment = HorizontalAlignment.Left;
            button.IsVisible = false;
            button.Click += (_, _) => Switched?.Invoke(this, EventArgs.Empty);
            panel.Children.Add(button);
        }

        Child = panel;
        view.Moved += (_, _) => Follow();
        view.ActualThemeVariantChanged += (_, _) => InvalidateVisual();
    }

    /// <summary>
    ///  Occurs when a button over the characters is clicked, which changes both sides between the machine's and ASCII.
    /// </summary>
    internal event EventHandler? Switched;

    /// <summary>
    ///  Gets whether the characters are ASCII.
    /// </summary>
    internal bool IsAscii => _buttons[0].Down;

    /// <summary>
    ///  Shows what the characters are.
    /// </summary>
    /// <param name="hasMachine">Whether there are a machine's characters to change to.</param>
    /// <param name="isAscii">Whether they are ASCII.</param>
    internal void Show(bool hasMachine, bool isAscii)
    {
        foreach (FlatButton button in _buttons)
        {
            button.Tag = hasMachine;
            button.Down = isAscii;
        }

        Follow();
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        context.FillRectangle(_view.Colour(Palette.Editor), new Rect(Bounds.Size));
        foreach ((int index, double side) in _view.Sides.Index())
        {
            double width = _view.WidthOf(index);
            using (context.PushClip(new Rect(side, 0, width, Bounds.Height)))
            {
                Draw("Addr", side + DiffView.AddressAt);
                using (context.PushClip(new Rect(side + _view.HexPlace(0) - 1, 0, width, Bounds.Height)))
                {
                    double start = side - _view.Along;
                    Draw("Text", start + _view.CharactersPlace);
                    for (int column = 0; column < DiffDocument.RowLength; column++)
                    {
                        Draw(column.ToString("X2", CultureInfo.InvariantCulture), start + _view.HexPlace(column));
                    }
                }
            }
        }

        IBrush line = _view.Colour(Palette.Border);
        if (_view.Sides.Count == 2)
        {
            context.FillRectangle(line, new Rect(_view.WidthOf(0), 0, _view.Between, Bounds.Height));
        }

        context.FillRectangle(line, new Rect(0, Bounds.Height - 1, Bounds.Width, 1));

        void Draw(string name, double x)
        {
            FormattedText text = _view.Text(name, _view.Colour(Palette.Dim));
            context.DrawText(text, new Point(x, Math.Floor((Bounds.Height - 1 - text.Height) / 2)));
        }
    }

    // Goes with the columns.
    private void Follow()
    {
        IReadOnlyList<double> sides = _view.Sides;
        double after = _view.CharactersPlace - _view.Along + _view.Text("Text", Brushes.Black).Width + 6;
        for (int side = 0; side < _buttons.Length; side++)
        {
            FlatButton button = _buttons[side];

            // One that would be over the other side's does not show.
            button.IsVisible = button.Tag is true && side < sides.Count && after + button.Width <= _view.WidthOf(side);
            if (button.IsVisible) { button.Margin = new Thickness(sides[side] + after, 0, 0, 1); }
        }

        InvalidateVisual();
    }
}
