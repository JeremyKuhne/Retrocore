// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;

namespace Retrocore.Desktop;

/// <summary>
///  Shows, over a window, how far something long is, with a button that stops it.
/// </summary>
internal sealed class WorkingView : Grid
{
    private readonly TextBlock _said = Label(12, Palette.Dim);
    private readonly ProgressBar _progress = new() { Height = 4, MinHeight = 4, IsIndeterminate = true };
    private readonly string _what;

    /// <summary>
    ///  Makes the view.
    /// </summary>
    /// <param name="layer">The window's overlay layer, which it goes on.</param>
    /// <param name="title">What is done, such as "Find Missing Images".</param>
    /// <param name="what">What is said before how many are done, such as "Reading files".</param>
    internal WorkingView(Panel layer, string title, string what)
    {
        _what = what;
        _said.Text = $"{what}…";
        TextBlock heading = Label(15, Palette.Text);
        heading.Text = title;
        heading.FontWeight = FontWeight.SemiBold;
        FlatButton stop = FlatButton.Text("Stop", primary: false, "Stop (Escape)");
        stop.HorizontalAlignment = HorizontalAlignment.Left;
        stop.Click += (_, _) => StopAsked?.Invoke(this, EventArgs.Empty);
        Border box = new Border
        {
            Width = 420,
            MaxWidth = Math.Max(240, layer.Bounds.Width - 32),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 32, 0, 0),
            Padding = new Thickness(16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = new StackPanel
            {
                Spacing = 12, Children =
                {
                    heading, _progress, _said, stop
                }
            }
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Children.AddRange([new Border { Background = new SolidColorBrush(Color.Parse("#4D000000")) }, box]);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        KeyDown += (_, e) =>
        {
            if (e.Key != Key.Escape) { return; }
            StopAsked?.Invoke(this, EventArgs.Empty);
            e.Handled = true;
        };

        Dispatcher.UIThread.Post(() => stop.Focus(), DispatcherPriority.Input);
    }

    /// <summary>
    ///  Raised to stop it.
    /// </summary>
    internal event EventHandler? StopAsked;

    /// <summary>
    ///  Says how far it is.
    /// </summary>
    /// <param name="done">How many are done.</param>
    /// <param name="of">Of how many.</param>
    internal void ShowProgress(int done, int of)
    {
        _progress.IsIndeterminate = false;
        _progress.Maximum = Math.Max(1, of);
        _progress.Value = done;
        _said.Text = $"{_what}: {done:N0} of {of:N0}";
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size
    }.Themed(TextBlock.ForegroundProperty, colour);
}
