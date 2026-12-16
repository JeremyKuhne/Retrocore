// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;

namespace Retrocore.Desktop;

/// <summary>
///  VS Code's input box: the quick pick's box with a title, a text box filled with a value to change, and a prompt that
///  says what to type, or why what is typed will not do; Enter takes the text, and Escape or a click outside it
///  dismisses it.
/// </summary>
internal static class InputBox
{
    // As wide as the quick pick.
    private const double Width = 600;

    /// <summary>
    ///  Shows an input box and waits for the text.
    /// </summary>
    /// <param name="layer">The window's overlay layer.</param>
    /// <param name="title">The title.</param>
    /// <param name="prompt">What to type.</param>
    /// <param name="value">The text it starts with, selected.</param>
    /// <param name="validate">Why a text will not do, or null when it will.</param>
    /// <returns>The text, or null when dismissed.</returns>
    internal static Task<string?> Show(Panel layer, string title, string prompt, string value, Func<string, string?> validate)
    {
        TaskCompletionSource<string?> done = new();
        IInputElement? before = TopLevel.GetTopLevel(layer)?.FocusManager?.GetFocusedElement();
        Border shade = new() { Background = Brushes.Transparent };
        TextBox text = new()
        {
            Text = value,
            FontSize = 13,
            MinHeight = 26,
            Height = 26,
            Padding = new Thickness(6, 3),
            CornerRadius = new CornerRadius(2),
            BorderThickness = new Thickness(1),
            Margin = new Thickness(6, 0, 6, 4),
            VerticalContentAlignment = VerticalAlignment.Center,
        };

        AutomationProperties.SetName(text, title);
        TextBlock message = new()
        {
            Text = prompt,
            FontSize = 12,
            Margin = new Thickness(8, 0, 8, 2),
            TextWrapping = TextWrapping.Wrap,
        };

        message.Themed(TextBlock.ForegroundProperty, Palette.Text);
        StackPanel box = new()
        {
            Children =
            {
                new TextBlock
                {
                    Text = title,
                    FontSize = 13,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    Margin = new Thickness(0, 6, 0, 6),
                }.Themed(TextBlock.ForegroundProperty, Palette.Text),
                text,
                message,
            },
        };

        Border frame = new Border
        {
            Width = Width,
            MaxWidth = Math.Max(200, layer.Bounds.Width - 32),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new Thickness(0, 8, 0, 0),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(0, 0, 0, 6),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = box,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        Grid host = new() { Children = { shade, frame } };
        layer.Children.Add(host);

        void Close(string? answer)
        {
            if (done.Task.IsCompleted) { return; }
            layer.Children.Remove(host);
            before?.Focus();
            done.SetResult(answer);
        }

        // The prompt says why the text will not do, as VS Code's validation message does, in place of what to type.
        string? Check()
        {
            string? why = validate(text.Text ?? "");
            message.Text = why ?? prompt;
            message.Opacity = why is null ? 0.7 : 1;
            return why;
        }

        text.TextChanged += (_, _) => Check();
        text.KeyDown += (_, e) =>
        {
            switch (e.Key)
            {
                case Key.Enter:
                    if (Check() is null) { Close(text.Text ?? ""); }
                    break;
                case Key.Escape:
                    Close(answer: null);
                    break;
                default:
                    return;
            }

            e.Handled = true;
        };

        shade.PointerPressed += (_, e) =>
        {
            e.Handled = true;
            Close(answer: null);
        };

        Check();
        Dispatcher.UIThread.Post(
            () =>
            {
                text.Focus();
                text.SelectAll();
            },
            DispatcherPriority.Input);

        return done.Task;
    }
}
