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
///  The box over a disk's map that finds text or bytes in its sectors, and goes from one match to the next.
/// </summary>
internal sealed class SectorFinder : StackPanel
{
    // More than anyone goes through; a search that finds so many needs more text.
    private const int MostMatches = 10_000;

    private readonly Func<int> _selected;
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
    private readonly TextBlock _count = new()
    {
        FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(6, 0)
    };

    private ImageLocation? _on;
    private ISectorVolume? _volume;
    private SectorMap? _map;

    // What the matches are of, or null when nothing was sought since the text last changed.
    private (string Text, bool IsHex, bool FilesOnly)? _sought;
    private List<SectorMatch> _matches = [];
    private int _at = -1;
    private CancellationTokenSource? _searching;

    /// <summary>
    ///  Makes the box, with nothing sought.
    /// </summary>
    /// <param name="selected">Gives the selected sector's place in the map.</param>
    internal SectorFinder(Func<int> selected)
    {
        _selected = selected;
        Orientation = Orientation.Horizontal;
        Spacing = 2;
        FlatButton search = InBox("search", "Search (Enter)");
        search.Click += (_, _) => _ = Search(goes: true);
        _text.Click += (_, _) => Switch();
        _hex.Click += (_, _) => Switch();
        _filesOnly.Click += (_, _) =>
        {
            _filesOnly.Down = !_filesOnly.Down;
            if (_sought is not null) { _ = Search(goes: true); }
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

        AutomationProperties.SetName(_box, "Find in sectors");
        _box.TextChanged += (_, _) =>
        {
            if (_sought is { } sought && sought.Text != Typed) { Clear(); }
        };

        _box.KeyDown += OnKey;
        _count.Themed(TextBlock.ForegroundProperty, Palette.Dim);

        // The buttons are before what is said, so that they stay in place.
        Children.AddRange([_box, _previous, _next, _count]);
        _hex.IsVisible = false;
        ShowKind();
        Paint();
    }

    /// <summary>
    ///  Occurs when a match is gone to.
    /// </summary>
    internal event EventHandler<SectorMatch>? Went;

    /// <summary>
    ///  Occurs when the sectors that have a match change.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets the sectors that have a match.
    /// </summary>
    internal IReadOnlySet<int> Sectors { get; private set; } = new HashSet<int>();

    /// <summary>
    ///  Gets the match gone to, or null once another sector is selected.
    /// </summary>
    internal SectorMatch? Match => _at < 0 ? null : _matches[_at];

    /// <summary>
    ///  Gets what is said of the matches.
    /// </summary>
    internal string Said => _count.Text ?? "";

    private string Typed => _box.Text?.Trim() ?? "";

    private bool IsHex => _hex.IsVisible;

    /// <summary>
    ///  Looks in another volume from now on, or in the same one after a change. What was sought is sought again, and
    ///  leaves the selection.
    /// </summary>
    /// <param name="on">Where the volume is.</param>
    /// <param name="volume">The volume.</param>
    /// <param name="map">Its map.</param>
    internal void Use(ImageLocation on, ISectorVolume volume, SectorMap map)
    {
        bool isSame = _on is not null && _on.Number == on.Number && ReferenceEquals(_on.Image.Bytes, on.Image.Bytes);
        (_on, _volume, _map) = (on, volume, map);
        if (!isSame && _sought is not null) { _ = Search(goes: false); }
    }

    /// <summary>
    ///  Says which match is shown, as another sector is selected.
    /// </summary>
    internal void Follow()
    {
        if (Match is not { } match || match.Sector == _selected()) { return; }
        _at = -1;
        Paint();
    }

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
        return Search(goes: true);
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
        Take([]);
        _count.Text = said;
    }

    private void Take(List<SectorMatch> matches)
    {
        _matches = matches;
        _at = -1;
        Sectors = matches.Select(match => match.Sector).ToHashSet();
        Paint();
        Changed?.Invoke(this, EventArgs.Empty);
    }

    private async Task Search(bool goes)
    {
        if (_on is not { } on || _volume is not { } volume || _map is not { } map) { return; }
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
        bool hasScreenCodes = volume is RawDisk || FilePreview.IsApple(volume.FileSystem);
        try
        {
            List<SectorMatch> matches = await Task.Run(
                () => search.Find(volume, map, filesOnly, hasScreenCodes, searching.Token).Take(MostMatches).ToList());

            if (searching.IsCancellationRequested) { return; }
            Take(matches);
            if (goes && matches.Count != 0) { Go(0); }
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

    // Goes to the next match or the one before, from the one shown or else from the selected sector, and around the ends.
    private void Step(int by)
    {
        if (_matches.Count == 0) { return; }
        int selected = _selected();
        int to = _at >= 0
            ? _at + by
            : by > 0 ? _matches.FindIndex(match => match.Sector >= selected) : _matches.FindLastIndex(match => match.Sector < selected);

        if (to < 0) { to = by > 0 ? 0 : _matches.Count - 1; }
        Go(to % _matches.Count);
    }

    private void Go(int at)
    {
        _at = at;
        Paint();
        Went?.Invoke(this, _matches[at]);
    }

    private void Paint()
    {
        string many = _matches.Count == MostMatches ? "+" : "";
        _count.Text = _matches.Count == 0
            ? _sought is null ? "" : "No matches"
            : _at >= 0
                ? $"{_at + 1:N0} of {_matches.Count:N0}{many}"
                : $"{_matches.Count:N0}{many} {(_matches.Count == 1 ? "match" : "matches")}";

        _previous.Blocked = _next.Blocked = _matches.Count == 0 ? "There are no matches to go to" : null;
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.Enter, KeyModifiers.None) when _sought != (Typed, IsHex, _filesOnly.Down):
                _ = Search(goes: true);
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
