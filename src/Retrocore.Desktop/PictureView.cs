// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Shows a title's pictures over the media library, one large, with what each is of, which can be changed there.
/// </summary>
internal sealed class PictureView : Grid
{
    private const double SideWidth = 270;
    private const double LabelWidth = 74;

    // The widest or highest that a picture is read for showing.
    private const int LargestShown = 2400;

    private static readonly string[] s_kinds = ["box", "screenshot", "label", "map", "manual"];

    private readonly MediaLibrary _library;
    private readonly bool _isReadOnly;
    private readonly TextBlock _heading = Label(18, Palette.Text);
    private readonly TextBlock _of = Label(13, Palette.Dim);
    private readonly ContentControl _large = new()
    {
        Margin = new Thickness(24, 8),
        HorizontalContentAlignment = HorizontalAlignment.Center,
        VerticalContentAlignment = VerticalAlignment.Center
    };

    private readonly PictureStrip _strip = new()
    {
        HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(24, 8, 24, 16)
    };

    private readonly ComboBox _kind = Choice("Kind");
    private readonly ComboBox _release = Choice("Release");
    private readonly TextBox _notes = new()
    {
        PlaceholderText = "Such as Front of the box",
        FontSize = 13,
        MinHeight = 26,
        AcceptsReturn = false,
        TextWrapping = TextWrapping.Wrap,
        CornerRadius = new CornerRadius(2),
        Padding = new Thickness(6, 3)
    };

    private readonly FlatButton _first = FlatButton.Text("Show First", primary: false, "Show the title by this picture");
    private readonly FlatButton _remove = FlatButton.Text("Remove", primary: false, "Take it out of the title. Its file stays in the library's folder.");
    private JsonObject _title;
    private IReadOnlyList<TitleExtra> _pictures = [];
    private int _at;

    // The notes that were put in the box, and those typed that the library does not have yet, by their pictures' ids.
    private string _notesWere = "";
    private readonly Dictionary<string, string> _typed = [];
    private Task<bool> _kept = Task.FromResult(result: true);

    // While the controls are set to a picture's.
    private bool _filling;

    /// <summary>
    ///  Makes the view.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="title">The title, as the library has it.</param>
    /// <param name="at">The id of the picture to show, or null for the first.</param>
    internal PictureView(MediaLibrary library, JsonObject title, string? at)
    {
        _library = library;
        _title = title;
        _isReadOnly = LibraryFolders.IsReadOnly(library.Root);
        FlatButton back = FlatButton.Icon("arrow-left", "Back (Escape)");
        back.Click += (_, _) => Close();
        _of.Margin = new Thickness(2, 3, 0, 0);
        StackPanel head = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Margin = new Thickness(12),
            Children = { back, _heading, _of }
        };

        _strip.Chosen += (_, extra) =>
        {
            Go(Math.Max(0, IndexOf(extra)));
            TakeFocus();
        };

        _strip.AddAsked += (_, _) => AddAsked?.Invoke(this, EventArgs.Empty);
        AutomationProperties.SetName(_notes, "Notes");
        _kind.SelectionChanged += (_, _) =>
        {
            if (_filling || _kind.SelectedIndex < 0 || Shown is not { } id) { return; }
            string kind = s_kinds[_kind.SelectedIndex];
            Ask(said: null, file => ExtraEdits.SetKind(file, id, kind));
        };

        _release.SelectionChanged += (_, _) =>
        {
            if (_filling || _release.SelectedIndex < 0 || Shown is not { } id) { return; }
            JsonObject? release = LibraryTitles.Releases(_title).ElementAtOrDefault(_release.SelectedIndex - 1);
            string? into = release is null ? null : LibraryTitles.Text(release, "id");
            Ask(said: null, file => ExtraEdits.Move(file, id, into));
        };

        _notes.LostFocus += (_, _) => _ = Keep();
        _notes.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) { return; }
            _ = Keep();
            e.Handled = true;
        };

        _first.Click += (_, _) =>
        {
            if (Shown is { } id) { Ask(said: null, file => ExtraEdits.ShowFirst(file, id)); }
        };

        _remove.Click += (_, _) =>
        {
            if (Shown is { } id)
            {
                Ask("Removed the picture. Its file is still in the library's folder.", file => ExtraEdits.Remove(file, id));
            }
        };

        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Margin = new Thickness(20, 10, 12, 8),
            Children = { _first, _remove }
        };

        ViewSection picture = new("Picture", new StackPanel
        {
            Children = { Row("Kind", _kind), Row("Release", _release), Row("Notes", _notes), buttons }
        });

        Border side = new Border
        {
            Width = SideWidth,
            BorderThickness = new Thickness(1, 0, 0, 0),
            Padding = new Thickness(0, 10),
            Child = picture
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);

        DockPanel main = new();
        DockPanel.SetDock(head, Dock.Top);
        DockPanel.SetDock(_strip, Dock.Bottom);
        main.Children.AddRange([head, _strip, _large]);
        ColumnDefinitions = ColumnDefinitions.Parse("*,Auto");
        SetColumn(side, 1);
        Children.AddRange([main, side]);
        this.Themed(BackgroundProperty, Palette.Editor);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        Focusable = true;
        AutomationProperties.SetName(this, $"Pictures of {TitleName(title)}");
        KeyDown += OnKey;
        Show(title, at);
    }

    /// <summary>
    ///  Gets what changes the library, given what to say of it, or null where the view shows it. It gives whether it was
    ///  changed, and shows the title again either way.
    /// </summary>
    internal required Func<string?, Action<LibraryFile>, Task<bool>> Change { get; init; }

    /// <summary>
    ///  Raised to add a picture to the title.
    /// </summary>
    internal event EventHandler? AddAsked;

    /// <summary>
    ///  Raised to close the view, also when the title has no picture any more. <see cref="Keep"/> then has to be asked for.
    /// </summary>
    internal event EventHandler? CloseAsked;

    /// <summary>
    ///  Gets the title as it was last read.
    /// </summary>
    internal JsonObject Title => _title;

    /// <summary>
    ///  Gets the id of the title shown.
    /// </summary>
    internal string TitleId => LibraryTitles.Text(_title, "id") ?? "";

    /// <summary>
    ///  Gets the id of the picture shown, or null for none.
    /// </summary>
    internal string? Shown => _at < _pictures.Count ? LibraryTitles.Text(_pictures[_at].Extra, "id") : null;

    /// <summary>
    ///  Gets whether it has notes that the library does not have yet.
    /// </summary>
    internal bool IsChanged => _typed.Count != 0 || HasTyped;

    /// <summary>
    ///  Writes the notes typed to the library, those too that could not be written before.
    /// </summary>
    /// <returns>Whether the library has them all now.</returns>
    internal Task<bool> Keep()
    {
        if (HasTyped && Shown is { } shown) { _typed[shown] = Typed; }
        return _kept = Write(_kept);

        async Task<bool> Write(Task<bool> before)
        {
            await ((Task)before).ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing | ConfigureAwaitOptions.ContinueOnCapturedContext);
            foreach ((string id, string notes) in _typed.ToArray())
            {
                // It can be written, or typed again, since.
                if (_typed.GetValueOrDefault(id) != notes) { continue; }
                bool wrote = await Change(arg1: null, file => ExtraEdits.SetNotes(file, id, notes.Length == 0 ? null : notes));
                if (wrote && _typed.GetValueOrDefault(id) == notes) { _typed.Remove(id); }
            }

            return _typed.Count == 0;
        }
    }

    /// <summary>
    ///  Drops the notes typed that the library does not have, which are not written as it closes then.
    /// </summary>
    internal void Forget()
    {
        _typed.Clear();
        if (Shown is not null) { _notes.Text = NotesOf(_pictures[_at]); }
    }

    /// <summary>
    ///  Takes the keyboard from what is under it, so that Escape closes it and the arrows go through the pictures.
    /// </summary>
    internal void TakeFocus() => Dispatcher.UIThread.Post(() => Focus(), DispatcherPriority.Input);

    /// <summary>
    ///  Shows the title as it is now.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="at">The id of the picture to show, or null for the one shown.</param>
    internal void Show(JsonObject title, string? at = null)
    {
        string? shown = at ?? Shown;
        string? before = Shown;
        _title = title;
        _pictures = TitleExtra.PicturesOf(TitleExtra.Of(_library, title));
        foreach (string gone in _typed.Keys.Except(_pictures.Select(each => LibraryTitles.Text(each.Extra, "id") ?? "")).ToArray())
        {
            _typed.Remove(gone);
        }

        if (_pictures.Count == 0)
        {
            CloseAsked?.Invoke(this, EventArgs.Empty);
            return;
        }

        _strip.Show(_pictures, adds: !_isReadOnly);
        int found = _pictures.ToList().FindIndex(each => LibraryTitles.Text(each.Extra, "id") == shown);
        _at = found >= 0 ? found : Math.Min(_at, _pictures.Count - 1);
        Fill(isSame: before is not null && Shown == before);
    }

    private static string TitleName(JsonObject title) => LibraryTitles.Text(title, "name") ?? "";

    private int IndexOf(TitleExtra extra) => _pictures.ToList().IndexOf(extra);

    private void Close() => CloseAsked?.Invoke(this, EventArgs.Empty);

    private void Go(int at)
    {
        _ = Keep();
        _at = (at + _pictures.Count) % _pictures.Count;
        Fill();
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        bool goes = e.Source is PictureView or FlatButton;
        if (e.Key == Key.Escape) { Close(); }
        else if (goes && e.Key == Key.Left) { Go(_at - 1); }
        else if (goes && e.Key == Key.Right) { Go(_at + 1); }
        else { return; }
        e.Handled = true;
    }

    private void Ask(string? said, Action<LibraryFile> change) => _ = Change(said, change);

    private string Typed => _notes.Text?.Trim() ?? "";

    private bool HasTyped => !_isReadOnly && !_filling && Shown is not null && Typed != NotesOf(_pictures[_at]);

    // The notes of a picture, those typed before the library's.
    private string NotesOf(TitleExtra extra) =>
        _typed.GetValueOrDefault(LibraryTitles.Text(extra.Extra, "id") ?? "") ?? LibraryTitles.Text(extra.Extra, "notes")?.Trim() ?? "";

    // Shows the picture chosen and what the library says of it.
    private void Fill(bool isSame = false)
    {
        // What is typed meanwhile stays when the same picture shows again.
        bool isTyping = isSame && Typed != _notesWere;
        TitleExtra extra = _pictures[_at];
        List<JsonObject> releases = [.. LibraryTitles.Releases(_title)];
        JsonObject? owner = ExtraEdits.Find([_title], Shown ?? "")?.Owner;
        _heading.Text = extra.Edition is { } edition ? $"{PictureStrip.NameOf(extra)}, {edition}" : PictureStrip.NameOf(extra);
        _of.Text = _pictures.Count == 1 ? TitleName(_title) : $"{TitleName(_title)}, {_at + 1:N0} of {_pictures.Count:N0}";
        _strip.Mark(extra);
        _filling = true;
        _kind.ItemsSource = s_kinds.Select(PictureStrip.NameOf).ToArray();
        _kind.SelectedIndex = Array.IndexOf(s_kinds, extra.Kind);
        _release.ItemsSource = (string[])["All Releases", .. releases.Select(LibraryTitles.Edition)];
        _release.SelectedIndex = owner is null ? 0 : releases.IndexOf(owner) + 1;
        string notes = NotesOf(extra);
        if (!isTyping) { _notes.Text = notes; }
        if (!isTyping || Typed == notes) { _notesWere = notes; }
        _filling = false;
        string? why = _isReadOnly ? $"{_library.Name} is read-only" : null;
        _kind.IsEnabled = _release.IsEnabled = !_isReadOnly;
        _notes.IsReadOnly = _isReadOnly;
        _first.Blocked = why ?? (_at == 0 ? "The title shows it first already" : null);
        _remove.Blocked = why;
        _ = ShowLarge(extra);
    }

    private async Task ShowLarge(TitleExtra extra)
    {
        Control shown;
        try
        {
            Bitmap? picture = await Task.Run(() => ExtraView.ReadPicture(extra, LargestShown));
            shown = picture is null ? Said($"{extra.Path} is damaged.") : ExtraView.Picture(picture, extra.Name);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            shown = Said(exception.Message);
        }

        // Another was asked for meanwhile.
        if (_at < _pictures.Count && _pictures[_at] == extra) { _large.Content = shown; }
    }

    private static TextBlock Said(string text)
    {
        TextBlock said = Label(13, Palette.Dim);
        said.Text = text;
        said.TextWrapping = TextWrapping.Wrap;
        return said;
    }

    private static ComboBox Choice(string name)
    {
        ComboBox choice = Options.Choice([], -1);
        choice.Width = double.NaN;
        choice.HorizontalAlignment = HorizontalAlignment.Stretch;
        AutomationProperties.SetName(choice, name);
        return choice;
    }

    private static Grid Row(string name, Control control)
    {
        TextBlock label = Label(13, Palette.Dim);
        label.Text = name;
        SetColumn(control, 1);
        return new()
        {
            ColumnDefinitions = [new(new GridLength(LabelWidth)), new(GridLength.Star)],
            Margin = new Thickness(20, 3, 12, 3),
            Children = { label, control }
        };
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
    }.Themed(TextBlock.ForegroundProperty, colour);
}
