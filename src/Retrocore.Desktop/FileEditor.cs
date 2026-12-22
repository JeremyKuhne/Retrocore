// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Threading;
using AvaloniaEdit;
using AvaloniaEdit.Document;
using AvaloniaEdit.Search;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of a file of an image as text, in the preview's place: a BASIC program's listing, or text, with what is
///  wrong with it said under it as it is typed.
/// </summary>
internal sealed class FileEditor : DockPanel
{
    private readonly TextEditor _editor = new()
    {
        ShowLineNumbers = true, FontSize = 13, Padding = new Thickness(4, 4, 0, 0)
    };

    private readonly TextBlock _problem = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4), TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly SearchPanel _search;
    private readonly DispatcherTimer _check = new() { Interval = TimeSpan.FromMilliseconds(400) };
    private string _stored;
    private bool _isCut;
    private BasicDiagnostic? _first;

    /// <summary>
    ///  Opens a file.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file, as its volume lists it.</param>
    /// <param name="text">Its text.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal FileEditor(ImageLocation on, MediaFile file, FileText text, byte[] contents, FontFamily font)
    {
        On = on;
        File = file;
        Source = text;
        Contents = contents;
        _stored = text.Text;
        _editor.FontFamily = font;
        _editor.Themed(TemplatedControl.ForegroundProperty, Palette.Text);
        _editor.Themed(TemplatedControl.BackgroundProperty, Palette.Editor);
        _editor.Themed(TextEditor.LineNumbersForegroundProperty, Palette.Dim);

        // A line is as long as it is, and where Tab goes is the file's own business.
        _editor.Options.ConvertTabsToSpaces = false;
        _editor.Options.EnableHyperlinks = false;
        _editor.Options.EnableEmailHyperlinks = false;
        _editor.Document = new TextDocument(text.Text);
        AutomationProperties.SetName(_editor.TextArea, $"{file.Name}, being edited");
        _search = SearchPanel.Install(_editor);
        _editor.TextChanged += (_, _) =>
        {
            _check.Stop();
            _check.Start();
            Changed?.Invoke(this, EventArgs.Empty);
        };

        // The text is there to have the keyboard only once the control is shown, and a list just filled again takes it
        // back as it is laid out.
        _editor.Loaded += (_, _) => Dispatcher.UIThread.Post(FocusText, DispatcherPriority.Input);
        _check.Tick += (_, _) =>
        {
            _check.Stop();
            Read(out _);
        };

        _problem.PointerPressed += (_, _) => GoToProblem();
        _problem.Cursor = new Cursor(StandardCursorType.Hand);
        _problem.IsVisible = false;
        SetDock(_problem, Dock.Bottom);
        Children.AddRange([_problem, _editor]);
    }

    /// <summary>
    ///  Raised as the text changes.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets where the file is.
    /// </summary>
    internal ImageLocation On { get; }

    /// <summary>
    ///  Gets the image's path.
    /// </summary>
    internal string ImagePath => On.Image.Path ?? throw new InvalidOperationException("The image is no file.");

    /// <summary>
    ///  Gets the file, as its volume listed it.
    /// </summary>
    internal MediaFile File { get; }

    /// <summary>
    ///  Gets the file's text as it was read, which says what form the text is stored in as long as it is edited here.
    /// </summary>
    internal FileText Source { get; }

    /// <summary>
    ///  Gets the contents the file had when its text was read or last stored.
    /// </summary>
    internal byte[] Contents { get; private set; }

    /// <summary>
    ///  Gets or sets the text, for the tour to type.
    /// </summary>
    internal string Text
    {
        get => _editor.Text;
        set => _editor.Text = value;
    }

    /// <summary>
    ///  Gets whether the text has changes that the image does not.
    /// </summary>
    internal bool IsChanged => _editor.Document.TextLength != _stored.Length || _editor.Text != _stored;

    /// <summary>
    ///  Gets whether the box that finds text is open, which Escape closes first.
    /// </summary>
    internal bool IsSearching => _search.IsOpened;

    /// <summary>
    ///  Gets or sets whether the text is being put in the image, while it cannot be typed in.
    /// </summary>
    internal bool IsStoring
    {
        get => _editor.IsReadOnly;
        set => _editor.IsReadOnly = value;
    }

    /// <summary>
    ///  Gets what is said to be wrong with the text, or null.
    /// </summary>
    internal string? Problem => _problem.IsVisible ? _problem.Text : null;

    /// <summary>
    ///  Gets whether a file is the one being edited.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsOf(ImageLocation on, MediaFile file) =>
        file.Path == File.Path && on.Number == On.Number && on.Image.Path is { } path && ImageEdits.IsSame(path, ImagePath);

    /// <summary>
    ///  Gives the file's contents with the text, and says under it what is wrong with it.
    /// </summary>
    /// <param name="text">The text they are of.</param>
    /// <returns>The contents, or null when the text cannot be stored.</returns>
    internal byte[]? Read(out string text)
    {
        text = _editor.Text;
        byte[]? contents = Source.ToContents(text, out IReadOnlyList<BasicDiagnostic> problems);
        _first = problems.Count == 0 ? null : problems.OrderByDescending(each => each.Severity).First();

        // The file no longer has what the stored change left out.
        string? said = _isCut ? null : Source.Warning;
        if (_first is { } first)
        {
            string line = first.Line < 0 ? "" : $"Line {first.Line + 1}: ";
            string more = problems.Count > 1 ? $"  (and {problems.Count - 1:N0} more)" : "";
            said = $"{line}{first.Message}{more}  {said}".TrimEnd();
        }

        _problem.Text = said;
        _problem.IsVisible = _problem.Text is not null;
        _problem.Themed(TextBlock.ForegroundProperty, contents is null ? Palette.Error : Palette.Seeking);
        return contents;
    }

    /// <summary>
    ///  Takes note that the image has the text.
    /// </summary>
    /// <param name="contents">The file's contents now, as its volume reads them.</param>
    /// <param name="text">The text they are of.</param>
    internal void Stored(byte[] contents, string text)
    {
        Contents = contents;
        _stored = text;

        // The text it was opened with is stored as the very bytes it was opened from.
        _isCut = TextConversion.Lines(text) != Source.Text;
        Read(out _);
        Changed?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>
    ///  Gives the text the keyboard.
    /// </summary>
    internal void FocusText() => _editor.TextArea.Focus();

    /// <summary>
    ///  Puts the caret at what is wrong with the text.
    /// </summary>
    internal void GoToProblem()
    {
        if (_first is not { Line: >= 0 } problem)
        {
            FocusText();
            return;
        }

        DocumentLine line = _editor.Document.GetLineByNumber(Math.Clamp(problem.Line + 1, 1, _editor.Document.LineCount));
        _editor.CaretOffset = Math.Min(line.Offset + problem.Start, line.EndOffset);
        _editor.ScrollToLine(line.LineNumber);
        FocusText();
    }

    /// <summary>
    ///  Stops checking the text, as the editor closes.
    /// </summary>
    internal void Stop() => _check.Stop();
}
