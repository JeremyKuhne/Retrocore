// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Media;
using AvaloniaEdit;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A file's text in the preview, a BASIC program's in colour. It looks as <see cref="TextFileEditor"/> does, which takes
///  its place when something is typed.
/// </summary>
internal sealed class SourceView : TextEditor
{
    private readonly SourceColourizer _colours;

    /// <summary>
    ///  Makes it, with no text.
    /// </summary>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal SourceView(FontFamily font)
    {
        FontFamily = font;
        _colours = Prepare(this);

        // What is typed is typed in the editor that takes its place.
        IsReadOnly = true;
        MenuItem cut = Item("Cut", () => MenuTyped?.Invoke(this, Key.X));
        MenuItem copy = Item("Copy", Copy);
        MenuItem paste = Item("Paste", () => MenuTyped?.Invoke(this, Key.V));
        MenuFlyout menu = new() { ItemsSource = new[] { cut, copy, paste } };
        menu.Opening += (_, _) =>
        {
            cut.IsVisible = paste.IsVisible = CanType;
            cut.IsEnabled = copy.IsEnabled = SelectionLength != 0;
        };

        ContextFlyout = menu;

        // Without a selection there is nothing to copy.
        Options.CutCopyWholeLine = false;

        // Shift+Tab from the text goes to what is before it, and not to this, which gives the text the focus.
        KeyboardNavigation.SetIsTabStop(this, value: false);

        // Tab goes on to the next control, as nothing is typed here.
        AddHandler(KeyDownEvent, OnTab, RoutingStrategies.Tunnel);
    }

    /// <summary>
    ///  Raised when Cut or Paste is chosen from its menu, with the key that does the same.
    /// </summary>
    internal event EventHandler<Key>? MenuTyped;

    /// <summary>
    ///  Gets or sets whether what is typed changes the file.
    /// </summary>
    internal bool CanType { get; set; }

    /// <inheritdoc/>
    protected override Type StyleKeyOverride => typeof(TextEditor);

    /// <summary>
    ///  Gives an editor the look that both have.
    /// </summary>
    /// <param name="editor">The editor.</param>
    /// <returns>What colours its text.</returns>
    internal static SourceColourizer Prepare(TextEditor editor)
    {
        editor.FontSize = 13;
        editor.Padding = new Thickness(12, 4, 0, 0);
        editor.Themed(TemplatedControl.ForegroundProperty, Palette.Text);
        editor.Themed(TemplatedControl.BackgroundProperty, Palette.Editor);

        // A line is as long as it is, and where Tab goes is the file's own business.
        editor.Options.ConvertTabsToSpaces = false;
        editor.Options.EnableHyperlinks = false;
        editor.Options.EnableEmailHyperlinks = false;
        editor.Options.LineHeightFactor = 1;
        SourceColourizer colours = new(editor.TextArea.TextView);
        editor.TextArea.TextView.LineTransformers.Add(colours);
        editor.ActualThemeVariantChanged += (_, _) => editor.TextArea.TextView.Redraw();
        return colours;
    }

    /// <summary>
    ///  Shows text from its start.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="dialect">The BASIC it is a program of, or null.</param>
    /// <param name="kinds">Whether each line of instructions is code or data, or null for other text.</param>
    internal void Show(string text, string? dialect = null, IReadOnlyList<CodeKind>? kinds = null)
    {
        _colours.Dialect = dialect;
        _colours.CodeKinds = kinds;
        Text = text;
        Select(0, 0);
        CaretOffset = 0;
        ScrollToHome();
    }

    private void OnTab(object? sender, KeyEventArgs e)
    {
        if (e.Key != Key.Tab || e.KeyModifiers is not (KeyModifiers.None or KeyModifiers.Shift)) { return; }
        NavigationDirection to = e.KeyModifiers == KeyModifiers.Shift ? NavigationDirection.Previous : NavigationDirection.Next;

        // Before the text is what holds it, so going back starts from that.
        FindNextElementOptions from = new() { FocusedElement = to == NavigationDirection.Previous ? this : TextArea };
        e.Handled = TopLevel.GetTopLevel(this)?.FocusManager?.TryMoveFocus(to, from) == true;
    }

    private static MenuItem Item(string name, Action act)
    {
        MenuItem item = new() { Header = name };
        item.Click += (_, _) => act();
        return item;
    }
}
