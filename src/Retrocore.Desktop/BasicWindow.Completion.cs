// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Avalonia.Threading;
using AvaloniaEdit.CodeCompletion;
using Retrocore.Basic;

namespace Retrocore.Desktop;

/// <content>
///  What the editor suggests as a program is written: BASIC's words with their help, the program's variables, and its lines
///  after GOTO and the like.
/// </content>
internal sealed partial class BasicWindow
{
    private const double SuggestionsWidth = 260;
    private const double SuggestionsHeight = 260;

    private CompletionWindow? _suggestions;

    // All that fits where the word is, when only what starts as the word does is shown.
    private List<BasicSuggestion>? _startings;

    // Where the word starts that Escape closed the list for.
    private int? _dismissed;

    /// <summary>
    ///  Gets what is suggested now, best first, or nothing.
    /// </summary>
    internal IReadOnlyList<string> Suggestions =>
        _suggestions is { } shown ? [.. shown.CompletionList.CurrentList.Select(item => item.Text)] : [];

    /// <summary>
    ///  Gets the button that turns suggestions on and off.
    /// </summary>
    internal FlatButton SuggestButton => _suggest;

    /// <summary>
    ///  Types text at the end of the program, as from the keyboard.
    /// </summary>
    /// <param name="text">The text.</param>
    internal void TypeAtEnd(string text)
    {
        _editor.CaretOffset = _editor.Document.TextLength;
        foreach (char character in text)
        {
            _editor.TextArea.PerformTextInput(character.ToString());
        }
    }

    /// <summary>
    ///  Presses a key in the program.
    /// </summary>
    /// <param name="key">The key.</param>
    internal void PressInProgram(Key key)
    {
        KeyEventArgs press = new() { RoutedEvent = KeyDownEvent, Key = key, Source = _editor.TextArea };
        _editor.TextArea.RaiseEvent(press);
    }

    /// <summary>
    ///  Suggests what the word at the caret can be.
    /// </summary>
    /// <param name="isAsked">
    ///  Whether somebody asked, which also finds the word inside others; or else only what starts with it is suggested.
    /// </param>
    internal void Suggest(bool isAsked)
    {
        _suggestions?.Hide();
        if (_diff.IsVisible || BasicDialect.FromName(_colours.Dialect) is not { } dialect) { return; }
        int caret = _editor.CaretOffset;
        AvaloniaEdit.Document.DocumentLine line = _editor.Document.GetLineByOffset(caret);
        int start = WordStart(dialect);

        // Nothing is typed yet, or only the line's own number.
        if (!isAsked && start == caret) { return; }

        // The word being written isn't one of the program's variables yet.
        string text = _editor.Text.Remove(start, caret - start);
        IReadOnlyList<BasicCompletion> found = BasicCompletion.At(
            BasicSource.Analyze(text, dialect),
            line.LineNumber - 1,
            start - line.Offset);

        string word = _editor.Document.GetText(start, caret - start);
        List<BasicSuggestion> all =
        [
            .. found.OrderBy(item => item.Order ?? item.Text, StringComparer.OrdinalIgnoreCase)
                .Select(item => new BasicSuggestion(item, _settings.Scale))
        ];

        List<BasicSuggestion> shown = isAsked ? all : Starting(all, word);
        if (shown.Count == 0 || IsWritten(shown, word)) { return; }

        CompletionWindow window = new(_editor.TextArea)
        {
            StartOffset = start,
            Width = SuggestionsWidth * _settings.Scale,
            MaxHeight = SuggestionsHeight * _settings.Scale,
            CloseWhenCaretAtBeginning = !isAsked,
        };

        // Return starts the next line, as programs are typed, until one is chosen with the arrows.
        window.CompletionList.CompletionAcceptKeys = [Key.Tab];
        foreach (BasicSuggestion item in shown) { window.CompletionList.CompletionData.Add(item); }

        window.Closed += (_, _) =>
        {
            if (ReferenceEquals(_suggestions, window)) { _suggestions = null; }
        };

        _suggestions = window;
        _startings = isAsked ? null : all;
        window.Show();
        if (word.Length != 0) { window.CompletionList.SelectItem(word); }
        HideWhenDone();
    }

    private void TextWasEntered(string? text)
    {
        if (text is not { Length: 1 }
            || BasicDialect.FromName(_colours.Dialect) is not { } dialect
            || !BasicCompletion.IsWord(text[0], dialect))
        {
            _suggestions?.Hide();
            _dismissed = null;
            return;
        }

        if (_suggestions is not null)
        {
            HideWhenDone();
            return;
        }

        int start = WordStart(dialect);
        if (start == _editor.CaretOffset - 1) { _dismissed = null; }
        if (_settings.BasicSuggestions && start != _dismissed) { Suggest(isAsked: false); }
    }

    private static List<BasicSuggestion> Starting(List<BasicSuggestion> all, string word) =>
        [.. all.Where(item => item.Text.StartsWith(word, StringComparison.OrdinalIgnoreCase))];

    // Runs as the caret moves, before the list looks for the word in what it has.
    private void KeepStarting()
    {
        if (_suggestions is not { } shown) { return; }

        // What the arrows chose is chosen no longer.
        shown.CompletionList.CompletionAcceptKeys = [Key.Tab];
        if (_startings is not { } all) { return; }
        int length = _editor.CaretOffset - shown.StartOffset;
        if (length < 0) { return; }
        IList<ICompletionData> data = shown.CompletionList.CompletionData;
        data.Clear();
        string word = _editor.Document.GetText(shown.StartOffset, length);
        foreach (BasicSuggestion item in Starting(all, word)) { data.Add(item); }
    }

    private void ToggleSuggestions()
    {
        _settings.BasicSuggestions = _suggest.Down = !_suggest.Down;
        _settings.Save();
        _suggestions?.Hide();
        _editor.TextArea.Focus();
    }

    // The arrows choose one, which Return then takes. The list takes these keys whatever is held with them, and Home and
    // End too, so it makes way for those.
    private void ChooseSuggestion(KeyEventArgs e)
    {
        if (_suggestions is not { } shown) { return; }
        bool isArrow = e.Key is Key.Up or Key.Down or Key.PageUp or Key.PageDown;
        bool isModified = e.KeyModifiers != KeyModifiers.None && (isArrow || e.Key is Key.Tab or Key.Enter);
        if (isModified || e.Key is Key.Home or Key.End or Key.Escape)
        {
            // Nothing more is suggested for a word after Escape.
            _dismissed = e.Key == Key.Escape ? shown.StartOffset : null;
            shown.Hide();
            return;
        }

        ChooseBest(shown, _editor.Document.GetText(shown.StartOffset, _editor.CaretOffset - shown.StartOffset));
        if (isArrow) { shown.CompletionList.CompletionAcceptKeys = [Key.Tab, Key.Enter]; }
    }

    // There is nothing to suggest once nothing fits, or the word is there.
    private void HideWhenDone()
    {
        if (_suggestions is not { } shown) { return; }
        string word = _editor.Document.GetText(shown.StartOffset, _editor.CaretOffset - shown.StartOffset);
        List<ICompletionData> fits = shown.CompletionList.CurrentList;
        if (fits.Count == 0 || IsWritten(fits, word))
        {
            shown.Hide();
            return;
        }

        // The list loses its choice when it becomes shorter.
        Dispatcher.UIThread.Post(() => ChooseBest(shown, word), DispatcherPriority.Background);
    }

    private static void ChooseBest(CompletionWindow shown, string word)
    {
        CompletionList list = shown.CompletionList;
        if (!shown.IsOpen || list.SelectedItem is not null) { return; }
        list.SelectedItem = list.CurrentList
            .OrderByDescending(item => item.Text.StartsWith(word, StringComparison.OrdinalIgnoreCase))
            .ThenByDescending(item => item.Priority)
            .FirstOrDefault();
    }

    private int WordStart(BasicDialect dialect)
    {
        AvaloniaEdit.Document.DocumentLine line = _editor.Document.GetLineByOffset(_editor.CaretOffset);
        string text = _editor.Document.GetText(line);
        return line.Offset + BasicCompletion.WordStart(text, _editor.CaretOffset - line.Offset, dialect);
    }

    private static bool IsWritten(IReadOnlyList<ICompletionData> fits, string word) =>
        fits.Count == 1 && fits[0].Text.Equals(word, StringComparison.OrdinalIgnoreCase);
}
