// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using System.Runtime.CompilerServices;

namespace Retrocore.Desktop;

/// <summary>
///  VS Code's notifications: a toast at the bottom right of the window with an icon, the message and a close button,
///  as its error, warning and information messages show, and the message's buttons beneath it. An information message
///  with no buttons closes by itself after a while.
/// </summary>
internal static class Notification
{
    private static readonly ConditionalWeakTable<Control, Action> s_dismissed = [];

    // The information messages without buttons, which close by themselves.
    private static readonly ConditionalWeakTable<Control, object> s_closing = [];

    /// <summary>
    ///  Shows a notification.
    /// </summary>
    /// <param name="layer">The window's notification layer, a panel at its bottom right.</param>
    /// <param name="message">The message.</param>
    /// <param name="icon"><c>error</c>, <c>warning</c> or <c>info</c>.</param>
    /// <param name="actions">
    ///  The buttons, first the primary one, each closing the notification as it acts; or none.
    /// </param>
    /// <param name="dismissed">What to do when the user dismisses the notification, or it is evicted.</param>
    /// <param name="dismissLabel">The close button's accessible name, or the default notification label.</param>
    /// <param name="brief">
    ///  Whether it closes by itself after a while though it has buttons, as a note about what was just done.
    /// </param>
    /// <param name="about">
    ///  The id of the machine it is about, when that is not the one shown, or a name of its own for a note about none.
    /// </param>
    internal static void Show(
        StackPanel layer,
        string message,
        string icon = "error",
        IReadOnlyList<(string Label, Action Act)>? actions = null,
        Action? dismissed = null,
        string? dismissLabel = null,
        bool brief = false,
        string? about = null)
    {
        Control glyph = Codicon.Create(icon, icon == "error" ? Palette.Error : icon == "warning" ? Palette.Seeking : Palette.Focus);
        glyph.VerticalAlignment = VerticalAlignment.Top;
        glyph.Margin = new Thickness(0, 1, 8, 0);
        FlatButton close = FlatButton.Icon("close", dismissLabel ?? "Clear Notification");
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
            Tag = about,
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        AutomationProperties.SetName(toast, message);
        AutomationProperties.SetLiveSetting(toast, AutomationLiveSetting.Assertive);
        close.Click += (_, _) => Dismiss(layer, toast);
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

        // The same thing said again of the same machine takes the place of the last time: machines can share a name, and
        // the buttons are for the one it is about.
        foreach (Control said in layer.Children.Where(said => dismissed is null
            && !s_dismissed.TryGetValue(said, out _)
            && (string?)said.Tag == about
            && AutomationProperties.GetName(said) == message).ToArray())
        {
            layer.Children.Remove(said);
        }

        layer.Children.Add(toast);
        if (dismissed is not null) { RegisterDismissal(toast, dismissed); }

        // At most three at once, the oldest going first, as VS Code stacks its own.
        Trim(layer);
        bool buttonless = actions is not { Count: > 0 };
        if (icon == "info" && (buttonless || brief))
        {
            if (buttonless) { s_closing.Add(toast, toast); }
            CloseAfter(layer, toast, buttonless ? 10 : 20, away: true);
        }
        else if (buttonless && dismissed is null)
        {
            CloseAfter(layer, toast, 30, away: false);
        }
    }

    // Closes a notification once it has shown for so many seconds without the pointer over it. One that says what went
    // wrong counts only those while the window is in front, so the person who was away still sees it.
    private static void CloseAfter(StackPanel layer, Control toast, int seconds, bool away)
    {
        DispatcherTimer timer = new() { Interval = TimeSpan.FromSeconds(1) };
        timer.Tick += (_, _) =>
        {
            if (!layer.Children.Contains(toast))
            {
                timer.Stop();
                return;
            }

            bool front = TopLevel.GetTopLevel(layer) is Window { IsActive: true };
            if (toast.IsPointerOver || (!away && !front) || --seconds > 0) { return; }
            timer.Stop();
            layer.Children.Remove(toast);
        };

        timer.Start();
    }

    /// <summary>
    ///  Removes a message, such as that something is being done, once it no longer holds.
    /// </summary>
    /// <param name="layer">The notification layer.</param>
    /// <param name="message">The message.</param>
    internal static void Remove(StackPanel layer, string message)
    {
        foreach (Control said in layer.Children.Where(said => AutomationProperties.GetName(said) == message).ToArray())
        {
            layer.Children.Remove(said);
        }
    }

    /// <summary>
    ///  Clears pending action notifications before final journal close.
    /// </summary>
    /// <param name="layer">The notification layer.</param>
    internal static void Clear(StackPanel layer) => layer.Children.Clear();

    /// <summary>
    ///  Removes what was said of the machine another has taken the place of. An information message without buttons
    ///  stays, as it soon closes by itself and may say how the switch went, and so does one about a third machine.
    /// </summary>
    /// <param name="layer">The notification layer.</param>
    /// <param name="shown">The id of the machine shown now, or null for one kept nowhere.</param>
    internal static void ClearForSwitch(StackPanel layer, string? shown)
    {
        foreach (Control toast in layer.Children.ToArray())
        {
            if (toast.Tag is string about ? about == shown : !s_closing.TryGetValue(toast, out _))
            {
                layer.Children.Remove(toast);
            }
        }
    }

    /// <summary>
    ///  Removes a notification and runs its dismissal action, if any.
    /// </summary>
    /// <param name="layer">The notification layer.</param>
    /// <param name="toast">The notification.</param>
    internal static void Dismiss(StackPanel layer, Control toast)
    {
        layer.Children.Remove(toast);
        if (!s_dismissed.TryGetValue(toast, out Action? dismissed)) { return; }
        s_dismissed.Remove(toast);
        dismissed();
    }

    /// <summary>
    ///  Registers an action to take when a notification is dismissed or evicted.
    /// </summary>
    /// <param name="toast">The notification.</param>
    /// <param name="dismissed">The action.</param>
    internal static void RegisterDismissal(Control toast, Action dismissed) => s_dismissed.Add(toast, dismissed);

    /// <summary>
    ///  Keeps at most three notifications, dismissing the oldest ones.
    /// </summary>
    /// <param name="layer">The notification layer.</param>
    internal static void Trim(StackPanel layer)
    {
        while (layer.Children.Count > 3) { Dismiss(layer, layer.Children[0]); }
    }
}