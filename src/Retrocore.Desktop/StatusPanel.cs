// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A panel that opens over a button of the status bar. A click elsewhere, or Esc, closes it.
/// </summary>
internal class StatusPanel : Popup
{
    private readonly ScrollViewer _scroller = new();

    /// <summary>
    ///  Creates the panel, with nothing in it.
    /// </summary>
    /// <param name="owner">What it opens over.</param>
    /// <param name="width">Its width.</param>
    /// <param name="name">Its name, for a screen reader.</param>
    internal StatusPanel(Control owner, double width, string name)
    {
        PlacementTarget = owner;
        Placement = PlacementMode.TopEdgeAlignedRight;
        VerticalOffset = -4;
        IsLightDismissEnabled = true;

        // The app's style that sets this is for popups themselves, not for a class made from one.
        InheritsTransform = true;
        Frame = new Border
        {
            Width = width,
            BorderThickness = PopupFrame.Edge,
            CornerRadius = PopupFrame.Radius,
            Focusable = true,
            Child = _scroller,
        }.Themed(Border.BackgroundProperty, Palette.Menu).Themed(Border.BorderBrushProperty, Palette.MenuBorder);

        AutomationProperties.SetName(Frame, name);
        Frame.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Escape) { return; }
            IsOpen = false;
            e.Handled = true;
        };

        Child = Frame;
        Opened += (_, _) => Frame.Focus();
    }

    /// <summary>
    ///  Gets the panel's edge and background.
    /// </summary>
    protected Border Frame { get; }

    /// <summary>
    ///  Sets what the panel shows.
    /// </summary>
    /// <param name="content">The contents.</param>
    internal void SetContent(Control content) => _scroller.Content = content;

    /// <summary>
    ///  Opens the panel, or closes it.
    /// </summary>
    /// <param name="room">The height it has, before the window's zoom; longer contents scroll.</param>
    internal void Toggle(double room)
    {
        Frame.MaxHeight = Math.Max(120, room);
        IsOpen = !IsOpen;
    }

    /// <summary>
    ///  Makes a panel's heading.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The heading.</returns>
    internal static TextBlock Title(string text) => new TextBlock
    {
        Text = text,
        FontSize = 13,
        FontWeight = FontWeight.SemiBold,
        TextWrapping = TextWrapping.Wrap,
        Margin = new Thickness(0, 0, 0, 6),
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);
}