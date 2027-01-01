// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Automation.Peers;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Retrocore.Desktop;

/// <summary>
///  A button drawn in VS Code's colours: a background of the theme's at rest and another under the pointer, and the
///  focus outline while it has the keyboard. Fluent's own button draws its hover in its own colours, which VS Code's
///  icon buttons, status bar items and dialog buttons do not have.
/// </summary>
internal sealed class FlatButton : Border
{
    private string? _rest;
    private string _hover;
    private bool _pressed;

    /// <summary>
    ///  Creates a button.
    /// </summary>
    /// <param name="content">What it shows.</param>
    /// <param name="name">Its name, for its tooltip and a screen reader.</param>
    /// <param name="rest">The theme colour of its background at rest, or null for none.</param>
    /// <param name="hover">The theme colour of its background under the pointer.</param>
    internal FlatButton(Control content, string name, string? rest, string hover)
    {
        _rest = rest;
        _hover = hover;
        name = AppKeys.Say(name);
        Child = content;
        Focusable = true;
        Cursor = new Cursor(StandardCursorType.Arrow);
        BorderThickness = new Thickness(1);
        BorderBrush = Brushes.Transparent;
        AutomationProperties.SetName(this, name);
        ToolTip.SetTip(this, name);
        PointerEntered += (_, _) => Paint();
        PointerExited += (_, _) =>
        {
            _pressed = false;
            Paint();
        };

        GotFocus += (_, _) => Paint();
        LostFocus += (_, _) => Paint();
        Paint();
    }

    /// <summary>
    ///  Raised when the button is clicked or pressed from the keyboard.
    /// </summary>
    internal event EventHandler? Click;

    /// <summary>
    ///  Gets or sets whether it shows as down, as the chosen one of several does.
    /// </summary>
    internal bool Down
    {
        get;
        set
        {
            field = value;
            Paint();
        }
    }

    /// <summary>
    ///  Gets or sets the tooltip while the button works, or null for its name.
    /// </summary>
    internal string? Tip
    {
        get;
        set
        {
            field = value;
            ToolTip.SetTip(this, Blocked ?? (value is null ? null : AppKeys.Say(value)) ?? AutomationProperties.GetName(this));
        }
    }

    /// <summary>
    ///  Gets or sets why the button does nothing now, or null when it works. It is dimmed, and says this in its tooltip.
    /// </summary>
    internal string? Blocked
    {
        get;
        set
        {
            value = value is null ? null : AppKeys.Say(value);
            if (field == value) { return; }
            field = value;
            if (Child is { } content) { content.Opacity = value is null ? 1 : 0.35; }
            ToolTip.SetTip(this, value ?? (Tip is null ? null : AppKeys.Say(Tip)) ?? AutomationProperties.GetName(this));
            AutomationProperties.SetHelpText(this, value);
            Paint();
        }
    }

    /// <summary>
    ///  Makes a 22 pixel icon button, as a tree row's or a section's actions are.
    /// </summary>
    /// <param name="icon">The Codicon.</param>
    /// <param name="name">What it does, with capitals as in a menu. Its tooltip has them as in a sentence.</param>
    /// <returns>The button.</returns>
    internal static FlatButton Icon(string icon, string name) => new(Codicon.Create(icon), name, rest: null, Palette.ToolbarHover)
    {
        Width = 22,
        Height = 22,
        Padding = new Thickness(2),
        CornerRadius = new CornerRadius(5),
        Focusable = false,
        VerticalAlignment = VerticalAlignment.Center,
        Tip = Desktop.Tip.OfTitle(name),
    };

    /// <summary>
    ///  Makes a text button, as VS Code's dialogs and the display panel draw them: the primary in the accent colour,
    ///  the others secondary.
    /// </summary>
    /// <param name="text">The button's text.</param>
    /// <param name="primary">Whether it is the primary button.</param>
    /// <param name="name">Its tooltip, if not its text.</param>
    /// <param name="wrap">Whether the label can wrap in a narrow layout.</param>
    /// <returns>The button.</returns>
    internal static FlatButton Text(string text, bool primary, string? name = null, bool wrap = false)
    {
        TextBlock label = new TextBlock
        {
            Text = text,
            FontSize = 13,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            TextAlignment = wrap ? TextAlignment.Center : TextAlignment.Left,
            TextWrapping = wrap ? TextWrapping.Wrap : TextWrapping.NoWrap,
        }.Themed(TextBlock.ForegroundProperty, primary ? Palette.ButtonText : Palette.SecondaryButtonText);

        FlatButton button = new(label, text, primary ? Palette.Button : Palette.SecondaryButton, primary ? Palette.ButtonHover : Palette.SecondaryButtonHover)
        {
            MinWidth = 70,
            Height = wrap ? double.NaN : 26,
            MinHeight = wrap ? 26 : 0,
            Padding = new Thickness(12, wrap ? 2 : 0),
            CornerRadius = new CornerRadius(2),
        };

        button.Tip = name ?? Desktop.Tip.OfTitle(text);
        return button;
    }

    /// <summary>
    ///  Sets the colours.
    /// </summary>
    /// <param name="rest">At rest, or null for none.</param>
    /// <param name="hover">Under the pointer.</param>
    internal void SetColours(string? rest, string hover)
    {
        _rest = rest;
        _hover = hover;
        Paint();
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        _pressed = true;
        e.Handled = true;
    }

    /// <inheritdoc/>
    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (!_pressed) { return; }
        _pressed = false;
        e.Handled = true;
        if (IsPointerOver) { Press(); }
    }

    /// <inheritdoc/>
    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        if (e.Key is Key.Enter or Key.Space && e.KeyModifiers == KeyModifiers.None)
        {
            e.Handled = true;
            Press();
        }
    }

    /// <inheritdoc/>
    protected override AutomationPeer OnCreateAutomationPeer() => new FlatButtonPeer(this);

    /// <summary>
    ///  Clicks the button, as a screen reader presses it.
    /// </summary>
    internal void Press()
    {
        if (Blocked is null) { Click?.Invoke(this, EventArgs.Empty); }
    }

    private void Paint()
    {
        string? background = Down || (IsPointerOver && Blocked is null) ? _hover : _rest;
        if (background is null)
        {
            this.Themed(BackgroundProperty, Palette.Clear);
        }
        else
        {
            this.Themed(BackgroundProperty, background);
        }

        if (IsFocused && Focusable)
        {
            this.Themed(BorderBrushProperty, Palette.Focus);
        }
        else
        {
            this.Themed(BorderBrushProperty, Palette.Clear);
        }
    }

}