// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;

namespace Retrocore.Desktop;

/// <summary>
///  VS Code's notifications: a toast at the bottom right of the window with an icon, the message and a close button,
///  as its error, warning and information messages show, and the message's buttons beneath it. An information message
///  with no buttons closes by itself after a while.
/// </summary>
internal static class Notification
{
    /// <summary>
    ///  Shows a notification.
    /// </summary>
    /// <param name="layer">The window's notification layer, a panel at its bottom right.</param>
    /// <param name="message">The message.</param>
    /// <param name="icon"><c>error</c>, <c>warning</c> or <c>info</c>.</param>
    /// <param name="actions">
    ///  The buttons, first the primary one, each closing the notification as it acts; or none.
    /// </param>
    internal static void Show(StackPanel layer, string message, string icon = "error", IReadOnlyList<(string Label, Action Act)>? actions = null)
    {
        Control glyph = Codicon.Create(icon, icon == "error" ? Palette.Error : icon == "warning" ? Palette.Seeking : Palette.Focus);
        glyph.VerticalAlignment = VerticalAlignment.Top;
        glyph.Margin = new Thickness(0, 1, 8, 0);
        FlatButton close = FlatButton.Icon("close", "Clear Notification");
        close.VerticalAlignment = VerticalAlignment.Top;

        TextBlock text = new TextBlock
        {
            Text = message,
            TextWrapping = TextWrapping.Wrap,
            FontSize = 13,
            VerticalAlignment = VerticalAlignment.Center,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        DockPanel row = new();
        DockPanel.SetDock(glyph, Dock.Left);
        DockPanel.SetDock(close, Dock.Right);
        row.Children.Add(glyph);
        row.Children.Add(close);

        // The buttons sit under the message at the right, as VS Code's do.
        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Spacing = 8,
            Margin = new Thickness(0, 10, 6, 0),
        };

        if (actions is { Count: > 0 })
        {
            DockPanel.SetDock(buttons, Dock.Bottom);
            row.Children.Add(buttons);
        }

        row.Children.Add(text);

        Border toast = new Border
        {
            Width = 450,
            Padding = new Thickness(12, 10, 6, 10),
            Margin = new Thickness(0, 6, 0, 0),
            CornerRadius = new CornerRadius(4),
            BorderThickness = new Thickness(1),
            BoxShadow = BoxShadows.Parse("0 0 8 0 #5C000000"),
            Child = row,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        AutomationProperties.SetName(toast, message);
        AutomationProperties.SetLiveSetting(toast, AutomationLiveSetting.Assertive);
        close.Click += (_, _) => layer.Children.Remove(toast);
        for (int index = 0; index < (actions ?? []).Count; index++)
        {
            (string label, Action act) = (actions ?? [])[index];
            FlatButton button = FlatButton.Text(label, primary: index == 0);
            button.Click += (_, _) =>
            {
                layer.Children.Remove(toast);
                act();
            };

            buttons.Children.Add(button);
        }

        layer.Children.Add(toast);

        // At most three at once, the oldest going first, as VS Code stacks its own.
        while (layer.Children.Count > 3) { layer.Children.RemoveAt(0); }
        if (icon == "info" && actions is not { Count: > 0 })
        {
            DispatcherTimer.RunOnce(() => layer.Children.Remove(toast), TimeSpan.FromSeconds(10));
        }
    }
}