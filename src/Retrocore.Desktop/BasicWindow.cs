// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using AvaloniaEdit;
using AvaloniaEdit.Document;
using AvaloniaEdit.Search;
using Retrocore.Basic;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of the BASIC program in the machine's memory, in a window beside the machine's. It follows what changes in
///  the machine, puts what is written here in the machine when asked to, and asks when both changed.
/// </summary>
internal sealed partial class BasicWindow : Window
{
    private const string SyncAnswer = "Sync";
    private const string DiscardAnswer = "Discard Changes";

    // How many looks at the machine it is stopped for, with the key pressed at every other one.
    private const int StopLooks = 8;

    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly Action _stopTyping;
    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private readonly DispatcherTimer _check = new() { Interval = TimeSpan.FromMilliseconds(400) };
    private readonly BasicSync _sync = new();
    private readonly TextEditor _editor = new();
    private readonly SourceColourizer _colours;
    private readonly SearchPanel _search;
    private readonly DiffView _diff = new(MediaWindow.Fixed) { IsVisible = false };
    private readonly LayoutTransformControl _zoom = new();
    private readonly LayoutTransformControl _overlayZoom = new();
    private readonly Panel _overlay = new();
    private readonly StackPanel _notifications = new()
    {
        HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Bottom
    };

    private readonly FlatButton _put = FlatButton.Icon("sync", "Sync with the Machine (Ctrl+S)");
    private readonly FlatButton _run = FlatButton.Icon("play", "Run (F5)");
    private readonly FlatButton _stop = FlatButton.Icon("debug-stop", "Stop (Shift+F5)");
    private readonly FlatButton _open = FlatButton.Icon("folder-opened", "Open a Program File... (Ctrl+O)");
    private readonly FlatButton _save = FlatButton.Icon("save-as", "Save to a File... (Ctrl+Shift+S)");
    private readonly FlatButton _find = FlatButton.Icon("search", "Find (Ctrl+F)");
    private readonly FlatButton _suggest = FlatButton.Icon("wand", "Suggest Words as You Type (Ctrl+Space Always Suggests)");
    private readonly FlatButton _compare = FlatButton.Text("Compare", primary: true);
    private readonly Border _dot = new()
    {
        Width = 7,
        Height = 7,
        CornerRadius = new CornerRadius(4),
        HorizontalAlignment = HorizontalAlignment.Right,
        VerticalAlignment = VerticalAlignment.Top,
        Margin = new Thickness(0, 3, 2, 0),
        IsHitTestVisible = false,
        IsVisible = false,
    };

    private readonly Border _conflict;
    private readonly DockPanel _sides;
    private readonly TextBlock _about = StatusText();
    private readonly TextBlock _state = StatusText();
    private readonly TextBlock _problem = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4), TextTrimming = TextTrimming.CharacterEllipsis, IsVisible = false
    };

    private MachineHost _host;
    private string? _key;
    private BasicNow? _now;
    private BasicDiagnostic? _first;

    // Whether the text changes because the machine's program is shown, and not as somebody writes.
    private bool _isTaking;
    private bool _mayClose;
    private bool _isAsking;
    private int _stops;
    private Action? _then;

    /// <summary>
    ///  Creates the window.
    /// </summary>
    /// <param name="session">The machine shown.</param>
    /// <param name="settings">The settings, for the zoom.</param>
    /// <param name="stopTyping">Stops what the app still types into the machine to load a program.</param>
    internal BasicWindow(MachineSession session, DesktopSettings settings, Action stopTyping)
    {
        _session = session;
        _settings = settings;
        _stopTyping = stopTyping;
        _host = session.Host;
        _key = session.Id;
        Title = $"BASIC program · {session.Name}";
        Width = 620;
        Height = 640;
        MinWidth = 360;
        MinHeight = 240;
        TitleIcon.Follow(this, "basic-edit");
        this.Themed(BackgroundProperty, Palette.Editor);

        _editor.FontFamily = MediaWindow.Fixed;
        _colours = SourceView.Prepare(_editor);
        AutomationProperties.SetName(_editor.TextArea, "BASIC program");
        _search = SearchPanel.Install(_editor);
        _editor.TextChanged += (_, _) => TextWasChanged();
        _editor.TextArea.TextEntered += (_, e) => TextWasEntered(e.Text);
        _problem.PointerPressed += (_, _) => GoToProblem();
        _problem.Cursor = new Cursor(StandardCursorType.Hand);

        _put.Click += (_, _) => Sync();
        _run.Click += (_, _) => Run();
        _stop.Click += (_, _) => Stop();
        _open.Click += (_, _) => _ = OpenFile();
        _save.Click += (_, _) => _ = SaveFile();
        _find.Click += (_, _) => Find();
        _suggest.Click += (_, _) => ToggleSuggestions();
        _suggest.Down = _settings.BasicSuggestions;
        _editor.TextArea.Caret.PositionChanged += (_, _) => KeepStarting();
        _conflict = ConflictBar();
        _sides = Sides();

        Border tools = Toolbar();
        Border status = StatusBar();
        foreach (Control top in new Control[] { tools, _conflict, _sides }) { DockPanel.SetDock(top, Dock.Top); }
        DockPanel.SetDock(status, Dock.Bottom);
        DockPanel.SetDock(_problem, Dock.Bottom);
        _zoom.Child = new DockPanel
        {
            Children = { tools, _conflict, _sides, status, _problem, new Panel { Children = { _editor, _diff } } }
        };

        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        Content = new Panel { Children = { _zoom, _overlayZoom } };
        ApplyZoom();

        _refresh.Tick += (_, _) =>
        {
            Look();
            StopAgain();
        };

        _check.Tick += (_, _) => Check();
        AddHandler(KeyDownEvent, OnKey, RoutingStrategies.Tunnel);
        AddHandler(
            PointerWheelChangedEvent,
            (_, e) =>
            {
                if ((e.KeyModifiers & KeyModifiers.Control) == 0 || e.Delta.Y == 0) { return; }
                ZoomAsked?.Invoke(this, _settings.NextZoom(larger: e.Delta.Y > 0));
                e.Handled = true;
            },
            RoutingStrategies.Tunnel);

        Opened += (_, _) =>
        {
            _refresh.Start();
            _editor.TextArea.Focus();
        };

        Closed += (_, _) =>
        {
            _refresh.Stop();
            _check.Stop();
            _suggestions?.Hide();
            if (_then is { } then) { Dispatcher.UIThread.Post(then); }
        };

        Look();
    }

    /// <summary>
    ///  Raised to zoom every window, in percent.
    /// </summary>
    internal event EventHandler<int>? ZoomAsked;

    /// <summary>
    ///  Gets whether closing the window loses something written here.
    /// </summary>
    internal bool IsUnsaved => _sync.IsEdited && !string.IsNullOrWhiteSpace(_editor.Text);

    /// <summary>
    ///  Gets or sets the program's text, as somebody writes it.
    /// </summary>
    internal string Text
    {
        get => _editor.Text;
        set => _editor.Text = value;
    }

    /// <summary>
    ///  Gets what the status bar says of the program and the machine's.
    /// </summary>
    internal string State => _state.Text ?? "";

    /// <summary>
    ///  Takes the zoom from the settings.
    /// </summary>
    internal void ApplyZoom()
    {
        ScaleTransform transform = new(_settings.Scale, _settings.Scale);
        _zoom.LayoutTransform = transform;
        _overlayZoom.LayoutTransform = transform;
    }

    /// <summary>
    ///  Places the window at the right of another where the screen has room, or else at the screen's right edge.
    /// </summary>
    /// <param name="other">The machine's window.</param>
    internal void PlaceBeside(Window other)
    {
        if (other.Screens.ScreenFromWindow(other) is not { } screen) { return; }
        PixelRect area = screen.WorkingArea;
        double scale = screen.Scaling;
        int width = (int)(Width * scale);
        int right = other.Position.X + (int)((other.FrameSize ?? other.ClientSize).Width * scale);
        int x = Math.Max(area.X, Math.Min(right, area.Right - width));
        int y = Math.Clamp(other.Position.Y, area.Y, Math.Max(area.Y, area.Bottom - (int)(Height * scale)));
        WindowStartupLocation = WindowStartupLocation.Manual;
        Position = new PixelPoint(x, y);
    }

    /// <summary>
    ///  Goes on with the machine that is shown now, which may be the same one started again.
    /// </summary>
    internal void Follow()
    {
        if (!ReferenceEquals(_host, _session.Host))
        {
            _host = _session.Host;
            _now = null;
            _sync.Forget(_editor.Text);
            ShowDifferences(show: false);
            if (_key != _session.Id && IsUnsaved)
            {
                Notification.Show(
                    _notifications,
                    $"{_session.Name} is shown now. The program here is still the last machine's: save it to a file"
                        + (_host.HasBasic ? $", or sync to put it in {_session.Name}." : "."),
                    "info");
            }

            _key = _session.Id;
        }

        Title = $"BASIC program · {_session.Name}";
        Look();
    }

    /// <summary>
    ///  Closes the window.
    /// </summary>
    /// <param name="asks">Whether it asks about what isn't in the machine.</param>
    internal void Close(bool asks)
    {
        _mayClose |= !asks;
        Close();
    }

    /// <summary>
    ///  Closes the window as the app closes, after asking about what isn't in the machine.
    /// </summary>
    /// <param name="then">What goes on once it closed, which it doesn't when the person cancels.</param>
    internal void CloseThen(Action then)
    {
        _then = then;
        if (WindowState == WindowState.Minimized) { WindowState = WindowState.Normal; }
        Activate();
        Close();
    }

    /// <summary>
    ///  Puts the program in the machine, or asks when the machine's changed too.
    /// </summary>
    /// <returns>Whether both are the same then.</returns>
    internal bool Sync()
    {
        Look();
        if (_put.Blocked is { } reason)
        {
            Notification.Show(_notifications, reason, "warning", brief: true);
            return false;
        }

        if (_sync.IsConflict)
        {
            _compare.Focus();
            return false;
        }

        return !_sync.IsEdited || Store();
    }

    /// <summary>
    ///  Runs the program, after putting it in the machine.
    /// </summary>
    internal void Run()
    {
        // F5 does nothing to a running program, unless there is a change to put in the machine first.
        Look();
        if (_run.Blocked is not null || (_now is { Runs: true } && !_sync.IsEdited) || !Sync()) { return; }
        _stopTyping();
        _stops = 0;
        _host.RunBasic();
    }

    /// <summary>
    ///  Stops the program that runs, if any, as the machine's own key does.
    /// </summary>
    internal void Stop()
    {
        Look();
        if (_now is not { Runs: true } || !_host.Running) { return; }
        _stopTyping();
        _host.StopBasic();
        _stops = StopLooks;
    }

    // A program can miss a key as it does something long: it is pressed again while the program runs on.
    private void StopAgain()
    {
        if (_stops == 0) { return; }
        _stops--;
        if (_now is not { Runs: true }) { _stops = 0; }
        else if (_stops % 2 == 0) { _host.StopBasic(); }
    }

    /// <inheritdoc/>
    protected override void OnClosing(WindowClosingEventArgs e)
    {
        base.OnClosing(e);
        if (_mayClose || !IsUnsaved) { return; }
        e.Cancel = true;
        if (!_isAsking) { _ = AskToClose(); }
    }

    private async Task AskToClose()
    {
        _isAsking = true;
        try
        {
            bool canSync = _put.Blocked is null && !_sync.IsConflict;
            string? answer = await Dialog.Ask(
                _overlay,
                "The program here has changes that are not in the machine.",
                canSync ? [SyncAnswer, DiscardAnswer] : [DiscardAnswer]);

            if (answer is null || (answer == SyncAnswer && !Sync()))
            {
                _then = null;
                return;
            }

            Close(asks: false);
        }
        finally
        {
            _isAsking = false;
        }
    }

    // Looks at the machine's program, and shows it when only it changed.
    private void Look()
    {
        BasicNow? now = _host.BasicProgramNow(_sync.Known);
        _now = now;
        if (now is not null)
        {
            if (_sync.Look(now, _editor.Text)) { Take(now); }
            _colours.Dialect = now.Dialect;
        }

        ShowState();
    }

    private void Take(BasicNow now)
    {
        // As one change, which can be undone, with the caret and the lines shown left where they were.
        int line = _editor.TextArea.Caret.Line;
        int column = _editor.TextArea.Caret.Column;
        double top = _editor.VerticalOffset;
        _isTaking = true;
        try
        {
            _editor.Document.Replace(0, _editor.Document.TextLength, now.Text);
        }
        finally
        {
            _isTaking = false;
        }

        line = Math.Clamp(line, 1, _editor.Document.LineCount);
        DocumentLine at = _editor.Document.GetLineByNumber(line);
        _editor.CaretOffset = at.Offset + Math.Min(column - 1, at.Length);
        _editor.ScrollToVerticalOffset(top);
        _sync.Take(now);
        ShowDifferences(show: false);
        Check();
    }

    private bool Store()
    {
        string text = _editor.Text;
        _stopTyping();
        try
        {
            if (_host.StoreBasic(text, out IReadOnlyList<BasicDiagnostic> problems) is not { } version)
            {
                ShowProblems(problems, refused: true);
                GoToProblem();
                return false;
            }

            _sync.Stored(version, text, _host.BasicProgramNow() is { Text: { Length: > 0 } listing } ? listing : text);
            ShowProblems(problems, refused: false);
            ShowDifferences(show: false);
            Look();
            return true;
        }
        catch (Exception exception) when (exception is InvalidOperationException or InvalidDataException or ArgumentException or NotSupportedException)
        {
            Notification.Show(_notifications, exception.Message);
            return false;
        }
    }

    private void TextWasChanged()
    {
        if (_isTaking) { return; }
        _sync.Edited(_editor.Text);
        _check.Stop();
        _check.Start();
        ShowState();
    }

    // Says what is wrong with the text as it is written.
    private void Check()
    {
        _check.Stop();
        if (BasicDialect.FromName(_colours.Dialect) is not { } dialect) { return; }
        BasicParseResult parsed = BasicProgram.Parse(_editor.Text, dialect);
        ShowProblems(parsed.Diagnostics, refused: parsed.Program is null);
    }

    private void ShowProblems(IReadOnlyList<BasicDiagnostic> problems, bool refused)
    {
        _first = problems.Count == 0 ? null : problems.OrderByDescending(each => each.Severity).First();
        _problem.IsVisible = _first is not null;
        if (_first is not { } first) { return; }
        string line = first.Line < 0 ? "" : $"Line {first.Line + 1}: ";
        string more = problems.Count > 1 ? $"  (and {problems.Count - 1:N0} more)" : "";
        _problem.Text = $"{line}{first.Message}{more}";
        _problem.Themed(TextBlock.ForegroundProperty, refused ? Palette.Error : Palette.Seeking);
    }

    private void GoToProblem()
    {
        if (_first is { Line: >= 0 } problem && !_diff.IsVisible)
        {
            DocumentLine line = _editor.Document.GetLineByNumber(Math.Clamp(problem.Line + 1, 1, _editor.Document.LineCount));
            _editor.CaretOffset = Math.Min(line.Offset + problem.Start, line.EndOffset);
            _editor.ScrollToLine(line.LineNumber);
        }

        _editor.TextArea.Focus();
    }

    private void ShowState()
    {
        string? off = !_host.Running
            ? "Turn the machine on first"
            : _now is null
                ? "BASIC isn't in the machine's memory yet"
                : _now.Problem ?? (_host.Paused ? "Resume the machine first" : null);

        bool runs = _now is { Runs: true };
        _put.Blocked = off;
        _run.Blocked = off;
        _run.IsVisible = !runs;
        _stop.IsVisible = runs;
        _dot.IsVisible = _sync.IsEdited;
        _dot.Themed(Border.BackgroundProperty, _sync.IsConflict ? Palette.Seeking : Palette.Focus);
        _conflict.IsVisible = _sync.IsConflict;
        if (!_sync.IsConflict && _diff.IsVisible) { ShowDifferences(show: false); }

        int lines = _editor.Text.Split('\n').Count(line => !string.IsNullOrWhiteSpace(line));
        string count = lines == 1 ? "1 line" : $"{lines:N0} lines";
        _about.Text = _now is null ? count : $"{_now.DisplayName} · {count}";
        _state.Text = off ?? (_sync.IsConflict
            ? "Changed here and in the machine"
            : _sync.IsEdited ? "Not in the machine yet" : "Same as the machine");
    }

    /// <summary>
    ///  Puts the program here in the machine, whatever it has.
    /// </summary>
    internal void KeepMine() => Store();

    /// <summary>
    ///  Shows the machine's program beside the one here, or the editor again.
    /// </summary>
    /// <param name="show">Whether to show both.</param>
    internal void ShowDifferences(bool show)
    {
        if (show && _now is not null)
        {
            BasicNow? now = _host.BasicProgramNow();
            _diff.Show(DiffDocument.OfText(now?.Text ?? "", _editor.Text.ReplaceLineEndings("\n")));
        }

        _diff.IsVisible = _sides.IsVisible = show;
        _editor.IsVisible = !show;
        _compare.Down = show;
        if (_compare.Child is TextBlock label) { label.Text = show ? "Back to Editing" : "Compare"; }
    }

    private void Find()
    {
        ShowDifferences(show: false);
        _search.Open();
        Dispatcher.UIThread.Post(_search.Reactivate, DispatcherPriority.Input);
    }

    private async Task OpenFile()
    {
        IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Program File",
            AllowMultiple = false,
            FileTypeFilter =
            [
                new("BASIC programs") { Patterns = ["*.bas", "*.txt", "*.cas", "*.ba"] },
                FilePickerFileTypes.All,
            ],
        });

        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) { return; }
        try
        {
            Open(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException)
        {
            Notification.Show(_notifications, exception.Message);
        }
    }

    /// <summary>
    ///  Opens a file's program in the editor, in place of what is there, which can be undone. It goes in the machine when it
    ///  is synced.
    /// </summary>
    /// <param name="path">The file: a listing, a program as BASIC stores it, or a TRS-80 tape.</param>
    /// <exception cref="InvalidDataException">It is no program of the machine's BASIC.</exception>
    internal void Open(string path)
    {
        if (new FileInfo(path).Length > MediaWindow.LongestPreview)
        {
            throw new InvalidDataException($"{Path.GetFileName(path)} is too large to be a BASIC program.");
        }

        byte[] bytes = File.ReadAllBytes(path);
        BasicDialect? dialect = BasicDialect.FromName(_colours.Dialect);
        string text;
        if (path.EndsWith(".cas", StringComparison.OrdinalIgnoreCase))
        {
            BasicProgram tape = BasicTape.Read(bytes, out _);
            text = dialect is null || tape.Dialect.Name == dialect.Name
                ? tape.ToText()
                : throw new InvalidDataException($"The tape holds a {tape.Dialect.DisplayName} program, not {dialect.DisplayName}.");
        }
        else if (dialect is Level1Dialect ? Level1Dialect.IsImage(bytes) : bytes.AsSpan().Contains((byte)0))
        {
            text = dialect is null
                ? throw new InvalidDataException("Turn the machine on first, as this program is stored in its BASIC's own form.")
                : BasicProgram.FromImage(dialect, bytes).ToText();
        }
        else
        {
            text = File.ReadAllText(path);
        }

        ShowDifferences(show: false);
        _editor.Document.Replace(0, _editor.Document.TextLength, text);
        _editor.CaretOffset = 0;
        _editor.ScrollToHome();
    }

    private async Task SaveFile()
    {
        IStorageFile? file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Save to a File",
            SuggestedFileName = "program.bas",
            DefaultExtension = "bas",
            FileTypeChoices = [new("BASIC programs") { Patterns = ["*.bas"] }, FilePickerFileTypes.All],
        });

        if (file?.TryGetLocalPath() is not { } path) { return; }
        try
        {
            await File.WriteAllTextAsync(path, _editor.Text);
            Notification.Show(_notifications, $"Saved to {Path.GetFileName(path)}.", "info", brief: true);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Notification.Show(_notifications, exception.Message);
        }
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (_settings.ZoomFor(e.Key, e.KeyModifiers) is { } zoom)
        {
            ZoomAsked?.Invoke(this, zoom);
            e.Handled = true;
            return;
        }

        ChooseSuggestion(e.Key);

        // A dialog has its own keys.
        if (_overlay.Children.Count != 0) { return; }
        KeyModifiers command = OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control;
        if ((e.Key, e.KeyModifiers) == (Key.S, command)) { Sync(); }
        else if ((e.Key, e.KeyModifiers) == (Key.S, command | KeyModifiers.Shift)) { _ = SaveFile(); }
        else if ((e.Key, e.KeyModifiers) == (Key.O, command)) { _ = OpenFile(); }
        else if ((e.Key, e.KeyModifiers) == (Key.F, command)) { Find(); }
        else if ((e.Key, e.KeyModifiers) == (Key.Space, KeyModifiers.Control)) { Suggest(isAsked: true); }
        else if ((e.Key, e.KeyModifiers) == (Key.F5, KeyModifiers.None)) { Run(); }
        else if ((e.Key, e.KeyModifiers) == (Key.F5, KeyModifiers.Shift)) { Stop(); }
        else { return; }
        e.Handled = true;
    }

    private Border ConflictBar()
    {
        FlatButton mine = FlatButton.Text("Keep Mine", primary: false, "Put the program here in the machine, in place of its own");
        FlatButton machine = FlatButton.Text("Use the Machine's", primary: false, "Show the machine's program, in place of the one here");
        _compare.Click += (_, _) => ShowDifferences(show: !_diff.IsVisible);
        mine.Click += (_, _) => KeepMine();
        machine.Click += (_, _) =>
        {
            if (_host.BasicProgramNow() is { Problem: null } now) { Take(now); }
            ShowState();
        };

        Control glyph = Codicon.Create("warning", Palette.Seeking);
        TextBlock text = new TextBlock
        {
            Text = "The program changed here and in the machine.",
            FontSize = 13,
            TextWrapping = TextWrapping.Wrap,
            VerticalAlignment = VerticalAlignment.Center,
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        DockPanel says = new() { Children = { glyph, text } };
        WrapPanel answers = new() { ItemSpacing = 8, LineSpacing = 8, Children = { _compare, mine, machine } };
        glyph.Margin = new Thickness(0, 0, 8, 0);
        return new Border
        {
            IsVisible = false,
            Padding = new Thickness(12, 10),
            BorderThickness = new Thickness(0, 0, 0, 1),
            Child = new StackPanel
            {
                Spacing = 9,
                Children = { says, answers },
            },
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.Border);
    }

    // The names of the two sides that are compared.
    private static DockPanel Sides()
    {
        static TextBlock Side(string name) => new TextBlock
        {
            Text = name, FontSize = 12, Margin = new Thickness(12, 4)
        }.Themed(TextBlock.ForegroundProperty, Palette.Dim);

        UniformGrid both = new() { Rows = 1, Children = { Side("In the machine"), Side("Here") } };
        return new() { IsVisible = false, Children = { both } };
    }

    private Border Toolbar()
    {
        Border divider = new Border { Width = 1, Height = 16, Margin = new Thickness(4, 0) }
            .Themed(Border.BackgroundProperty, Palette.Border);

        StackPanel looks = new() { Orientation = Orientation.Horizontal, Spacing = 6, Children = { _suggest, _find } };
        DockPanel.SetDock(looks, Dock.Right);
        return new Border
        {
            BorderThickness = new Thickness(0, 0, 0, 1),
            Child = new DockPanel
            {
                Height = 34,
                Margin = new Thickness(10, 0),
                LastChildFill = false,
                Children =
                {
                    looks,
                    new StackPanel
                    {
                        Orientation = Orientation.Horizontal,
                        Spacing = 6,
                        Children = { new Panel { Children = { _put, _dot } }, _run, _stop, divider, _open, _save },
                    },
                },
            },
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);
    }

    private Border StatusBar()
    {
        _state.TextTrimming = TextTrimming.None;
        DockPanel.SetDock(_state, Dock.Right);
        return new Border
        {
            BorderThickness = new Thickness(0, 1, 0, 0),
            Child = new DockPanel { Height = 22, Margin = new Thickness(10, 0), Children = { _state, _about } },
        }.Themed(Border.BackgroundProperty, Palette.StatusBar).Themed(Border.BorderBrushProperty, Palette.Border);
    }

    private static TextBlock StatusText() => new TextBlock
    {
        FontSize = 12,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.StatusText);
}
