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
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of a file of an image as text, in the preview's place: a BASIC program's listing, or text, with what is
///  wrong with it said under it as it is typed.
/// </summary>
internal sealed class TextFileEditor : FileEditor
{
    private readonly TextEditor _editor = new()
    {
        FontSize = 13, Padding = new Thickness(12, 4, 0, 0)
    };

    private readonly TextBlock _problem = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4), TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly DispatcherTimer _check = new() { Interval = TimeSpan.FromMilliseconds(400) };
    private string _stored;

    // The text that is being stored, which an undo can change meanwhile.
    private string _read = "";
    private bool _isCut;
    private readonly string _warning;
    private BasicDiagnostic? _first;

    /// <summary>
    ///  Opens a file.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file, as its volume lists it.</param>
    /// <param name="text">Its text.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="warning">What storing a change does besides, or null.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal TextFileEditor(ImageLocation on, MediaFile file, FileText text, byte[] contents, string? warning, FontFamily font)
        : base(new FileTarget(on, file), contents)
    {
        _warning = $"{text.Warning} {warning}".Trim();
        Source = text;
        _stored = text.Text;
        _editor.FontFamily = font;
        _editor.Themed(TemplatedControl.ForegroundProperty, Palette.Text);
        _editor.Themed(TemplatedControl.BackgroundProperty, Palette.Editor);

        // A line is as long as it is, and where Tab goes is the file's own business.
        _editor.Options.ConvertTabsToSpaces = false;
        _editor.Options.EnableHyperlinks = false;

        // The lines are as high as the preview's, which this takes the place of.
        _editor.Options.LineHeightFactor = 1;
        _editor.Options.EnableEmailHyperlinks = false;
        _editor.Document = new TextDocument(text.Text);
        AutomationProperties.SetName(_editor.TextArea, $"{file.Name}, being edited");
        _editor.TextChanged += (_, _) =>
        {
            _check.Stop();
            _check.Start();
            RaiseChanged();
        };

        // The text is there to have the keyboard only once the control is shown, and a list just filled again takes it
        // back as it is laid out.
        _editor.Loaded += (_, _) => Dispatcher.UIThread.Post(FocusContents, DispatcherPriority.Input);
        _check.Tick += (_, _) =>
        {
            _check.Stop();
            Read();
        };

        _problem.PointerPressed += (_, _) => GoToProblem();
        _problem.Cursor = new Cursor(StandardCursorType.Hand);
        _problem.IsVisible = false;
        SetDock(_problem, Dock.Bottom);
        Children.AddRange([_problem, _editor]);
    }

    /// <summary>
    ///  Gets the file's text as it was read, which says what form the text is stored in as long as it is edited here.
    /// </summary>
    internal FileText Source { get; }

    /// <inheritdoc/>
    internal override string Kind => Source.Dialect ?? "Text";

    /// <summary>
    ///  Gets or sets the text, for the tour to type.
    /// </summary>
    internal string Text
    {
        get => _editor.Text;
        set => _editor.Text = value;
    }

    /// <inheritdoc/>
    internal override bool IsChanged => _editor.Document.TextLength != _stored.Length || _editor.Text != _stored;

    /// <inheritdoc/>
    internal override bool IsStoring
    {
        get => _editor.IsReadOnly;
        set => _editor.IsReadOnly = value;
    }

    /// <inheritdoc/>
    internal override string? Problem => _problem.IsVisible ? _problem.Text : null;

    /// <inheritdoc/>
    internal override byte[]? Read()
    {
        string text = _editor.Text;
        if (!IsStoring) { _read = text; }
        byte[]? contents = Source.ToContents(text, out IReadOnlyList<BasicDiagnostic> problems);
        _first = problems.Count == 0 ? null : problems.OrderByDescending(each => each.Severity).First();

        // The file no longer has what the stored change left out.
        string? said = _isCut || _warning.Length == 0 ? null : _warning;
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

    /// <inheritdoc/>
    internal override void Stored(byte[] contents)
    {
        _stored = _read;

        // The text it was opened with is stored as the very bytes it was opened from.
        _isCut = TextConversion.Lines(_stored) != Source.Text;
        Read();
        base.Stored(contents);
    }

    /// <inheritdoc/>
    internal override InputElement Keyboard => _editor.TextArea;

    /// <inheritdoc/>
    internal override void Follow(string shown, int start, int end, int top)
    {
        (int from, int to) = (Place(start), Place(end));
        _editor.Select(from, to - from);
        if (from == to) { _editor.CaretOffset = from; }
        _editor.ScrollToVerticalOffset(top * _editor.TextArea.TextView.DefaultLineHeight);

        int Place(int at)
        {
            at = Math.Clamp(at, 0, shown.Length);
            int number = shown.AsSpan(0, at).Count('\n') + 1;
            if (number > _editor.Document.LineCount) { return _editor.Document.TextLength; }
            DocumentLine line = _editor.Document.GetLineByNumber(number);
            int column = at - (shown.AsSpan(0, at).LastIndexOf('\n') + 1);
            return Math.Min(line.Offset + column, line.EndOffset);
        }
    }

    /// <inheritdoc/>
    internal override void GoToProblem()
    {
        if (_first is not { Line: >= 0 } problem)
        {
            FocusContents();
            return;
        }

        DocumentLine line = _editor.Document.GetLineByNumber(Math.Clamp(problem.Line + 1, 1, _editor.Document.LineCount));
        _editor.CaretOffset = Math.Min(line.Offset + problem.Start, line.EndOffset);
        _editor.ScrollToLine(line.LineNumber);
        FocusContents();
    }

    /// <inheritdoc/>
    internal override void Stop() => _check.Stop();
}
