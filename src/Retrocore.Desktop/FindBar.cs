// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A box that finds text or bytes in what a pane shows, and goes from one match to the next.
/// </summary>
internal abstract class FindBar : StackPanel
{
    /// <summary>
    ///  The most matches that are found: more than anyone goes through.
    /// </summary>
    protected const int MostMatches = 10_000;

    private readonly TextBox _box = new()
    {
        FontSize = 12,
        Width = 270,
        MinHeight = 24,
        Height = 24,
        Padding = new Thickness(6, 2),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center
    };

    // What is sought, which a click changes: the other button is hidden.
    private readonly FlatButton _text = InBox("symbol-text", "Text. Click for hex bytes.");
    private readonly FlatButton _hex = InBox("hex", "Hex bytes. Click for text.");
    private readonly FlatButton _filesOnly = InBox("files", "Files Only");
    private readonly FlatButton _previous = FlatButton.Icon("arrow-up", "Previous Match (Shift+Enter)");
    private readonly FlatButton _next = FlatButton.Icon("arrow-down", "Next Match (Enter)");
    private readonly TextBlock _said = new()
    {
        FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(6, 0)
    };

    // What the matches are of, or null when nothing was sought since the text last changed.
    private (string Text, bool IsHex, bool FilesOnly)? _sought;
    private int _count;
    private CancellationTokenSource? _searching;

    /// <summary>
    ///  Makes the box, with nothing sought.
    /// </summary>
    /// <param name="name">What it does, for a screen reader.</param>
    /// <param name="hasFiles">Whether there is more to look in than files, which a button leaves out.</param>
    protected FindBar(string name, bool hasFiles)
    {
        Orientation = Orientation.Horizontal;
        Spacing = 2;
        FlatButton search = InBox("search", "Search (Enter)");
        search.Click += (_, _) => _ = Seek(goes: true);
        _text.Click += (_, _) => Switch();
        _hex.Click += (_, _) => Switch();
        _filesOnly.IsVisible = hasFiles;
        _filesOnly.Click += (_, _) =>
        {
            _filesOnly.Down = !_filesOnly.Down;
            if (_sought is not null) { _ = Seek(goes: true); }
        };

        _previous.Click += (_, _) => Step(-1);
        _next.Click += (_, _) => Step(1);
        _box.InnerRightContent = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 1,
            Margin = new Thickness(0, 0, 2, 0),
            Children = { _text, _hex, _filesOnly, search }
        };

        AutomationProperties.SetName(_box, name);
        _box.TextChanged += (_, _) =>
        {
            if (_sought is { } sought && sought.Text != Typed) { Clear(); }
        };

        _box.KeyDown += OnKey;
        _said.Themed(TextBlock.ForegroundProperty, Palette.Dim);

        // The buttons are before what is said, so that they stay in place.
        Children.AddRange([_box, _previous, _next, _said]);
        _hex.IsVisible = false;
        ShowKind();
        Paint();
    }

    /// <summary>
    ///  Gets what is said of the matches.
    /// </summary>
    internal string Said => _said.Text ?? "";

    /// <summary>
    ///  Gets the place of the match gone to, or -1 when none is.
    /// </summary>
    protected int At { get; private set; } = -1;

    private string Typed => _box.Text?.Trim() ?? "";

    private bool IsHex => _hex.IsVisible;

    /// <summary>
    ///  Gives the box the keyboard.
    /// </summary>
    internal void FocusText()
    {
        _box.Focus();
        _box.SelectAll();
    }

    /// <summary>
    ///  Looks for something, as typing it and pressing Enter does.
    /// </summary>
    /// <param name="text">What to find.</param>
    /// <param name="isHex">Whether it is bytes in hex.</param>
    /// <returns>When it is found.</returns>
    internal Task Find(string text, bool isHex)
    {
        _box.Text = text;
        _hex.IsVisible = isHex;
        ShowKind();
        return Seek(goes: true);
    }

    /// <summary>
    ///  Looks for something and keeps the matches.
    /// </summary>
    /// <param name="text">What was typed.</param>
    /// <param name="search">The same, to look in bytes with.</param>
    /// <param name="isHex">Whether it is bytes in hex.</param>
    /// <param name="filesOnly">Whether to look only in what files have.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>How many there are.</returns>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    protected abstract Task<int> Look(string text, SectorSearch search, bool isHex, bool filesOnly, CancellationToken cancellation);

    /// <summary>
    ///  Forgets the matches.
    /// </summary>
    protected abstract void Forget();

    /// <summary>
    ///  Goes to a match.
    /// </summary>
    /// <param name="at">Its place among them.</param>
    protected abstract void Show(int at);

    /// <summary>
    ///  Gets the match nearest to what is selected.
    /// </summary>
    /// <param name="isNext">Whether the next one is meant, and not the one before.</param>
    /// <returns>Its place, or -1 when there is none that way.</returns>
    protected abstract int Nearest(bool isNext);

    /// <summary>
    ///  Says how many matches there are and not which one is shown, as something else is selected.
    /// </summary>
    protected void Leave()
    {
        if (At < 0) { return; }
        At = -1;
        Paint();
    }

    /// <summary>
    ///  Looks for the same again in what is shown now, and leaves what is selected.
    /// </summary>
    protected void Again()
    {
        if (_sought is not null) { _ = Seek(goes: false); }
    }

    private static FlatButton InBox(string icon, string name)
    {
        FlatButton button = FlatButton.Icon(icon, name);
        button.Height = 20;
        button.Padding = new Thickness(2, 1);
        button.CornerRadius = new CornerRadius(3);
        return button;
    }

    private void ShowKind()
    {
        _text.IsVisible = !_hex.IsVisible;
        _box.PlaceholderText = IsHex ? "Find bytes, such as A9 00 8D" : "Find text";
    }

    private void Switch()
    {
        _hex.IsVisible = !_hex.IsVisible;
        ShowKind();
        Clear();
        _box.Focus();
    }

    // Leaves nothing found, and says why when there is something to say.
    private void Clear(string said = "")
    {
        _searching?.Cancel();
        _sought = null;
        Take(0);
        Forget();
        _said.Text = said;
    }

    private void Take(int count)
    {
        _count = count;
        At = -1;
        Paint();
    }

    private async Task Seek(bool goes)
    {
        (string text, bool isHex, bool filesOnly) = (Typed, IsHex, _filesOnly.Down);
        if (text.Length == 0)
        {
            Clear();
            return;
        }

        SectorSearch? search = !isHex
            ? SectorSearch.ForText(text)
            : ByteDocument.Parse(text) is { Mask: 0xFF } typed ? SectorSearch.ForBytes(typed.Bytes) : null;

        if (search is null)
        {
            Clear(isHex ? "Type pairs of hex digits, such as A9 00 8D" : "Only plain letters, digits and signs can be found");
            return;
        }

        _searching?.Cancel();
        CancellationTokenSource searching = _searching = new();
        _sought = (text, isHex, filesOnly);
        try
        {
            int count = await Look(text, search, isHex, filesOnly, searching.Token);
            if (searching.IsCancellationRequested) { return; }
            Take(count);
            if (goes && count != 0) { Go(0); }
        }
        catch (OperationCanceledException)
        {
            // Another search, or none, took its place.
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (!searching.IsCancellationRequested) { Clear(exception.Message); }
        }
    }

    // Goes to the next match or the one before, from the one shown or else from what is selected, and around the ends.
    private void Step(int by)
    {
        if (_count == 0) { return; }
        int to = At >= 0 ? At + by : Nearest(isNext: by > 0);
        if (to < 0) { to = by > 0 ? 0 : _count - 1; }
        Go(to % _count);
    }

    private void Go(int at)
    {
        At = at;
        Paint();
        Show(at);
    }

    private void Paint()
    {
        string many = _count == MostMatches ? "+" : "";
        _said.Text = _count == 0
            ? _sought is null ? "" : "No matches"
            : At >= 0
                ? $"{At + 1:N0} of {_count:N0}{many}"
                : $"{_count:N0}{many} {(_count == 1 ? "match" : "matches")}";

        _previous.Blocked = _next.Blocked = _count == 0 ? "There are no matches to go to" : null;
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.Enter, KeyModifiers.None) when _sought != (Typed, IsHex, _filesOnly.Down):
                _ = Seek(goes: true);
                break;
            case (Key.Enter, KeyModifiers.None):
                Step(1);
                break;
            case (Key.Enter, KeyModifiers.Shift):
                Step(-1);
                break;
            default:
                return;
        }

        e.Handled = true;
    }
}
