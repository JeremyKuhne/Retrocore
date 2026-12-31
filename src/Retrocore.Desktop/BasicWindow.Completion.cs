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
        int start = WordStart(caret);
        AvaloniaEdit.Document.DocumentLine line = _editor.Document.GetLineByOffset(caret);

        // The word being written isn't one of the program's variables yet.
        string text = _editor.Text.Remove(start, caret - start);
        IReadOnlyList<BasicCompletion> found = BasicCompletion.At(
            BasicSource.Analyze(text, dialect),
            line.LineNumber - 1,
            start - line.Offset);

        // A number is only a line's.
        string word = _editor.Document.GetText(start, caret - start);
        bool isNumber = word.Length != 0 && char.IsAsciiDigit(word[0]);
        if (found.Count == 0 || (isNumber && found[0].Kind == BasicSiteKind.Keyword)) { return; }

        CompletionWindow window = new(_editor.TextArea)
        {
            StartOffset = start,
            Width = SuggestionsWidth * _settings.Scale,
            MaxHeight = SuggestionsHeight * _settings.Scale,
            CloseWhenCaretAtBeginning = !isAsked,
        };

        // Return starts the next line, as programs are typed, until one is chosen with the arrows.
        window.CompletionList.CompletionAcceptKeys = [Key.Tab];
        List<BasicSuggestion> all =
        [
            .. found.OrderBy(item => item.Order ?? item.Text, StringComparer.OrdinalIgnoreCase)
                .Select(item => new BasicSuggestion(item, _settings.Scale))
        ];

        List<BasicSuggestion> shown = isAsked ? all : Starting(all, word);
        if (shown.Count == 0) { return; }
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
        if (text is not { Length: 1 } || !IsWord(text[0]))
        {
            _suggestions?.Hide();
            return;
        }

        bool isFirst = WordStart(_editor.CaretOffset) == _editor.CaretOffset - 1;
        if (_suggestions is not null) { HideWhenDone(); }
        else if (isFirst && _settings.BasicSuggestions) { Suggest(isAsked: false); }
    }

    private static List<BasicSuggestion> Starting(List<BasicSuggestion> all, string word) =>
        [.. all.Where(item => item.Text.StartsWith(word, StringComparison.OrdinalIgnoreCase))];

    // Runs as the caret moves, before the list looks for the word in what it has.
    private void KeepStarting()
    {
        if (_suggestions is not { } shown || _startings is not { } all) { return; }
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

    // The arrows choose one, which Return then takes.
    private void ChooseSuggestion(Key key)
    {
        if (_suggestions is not { } shown) { return; }
        ChooseBest(shown, _editor.Document.GetText(shown.StartOffset, _editor.CaretOffset - shown.StartOffset));
        if (key is Key.Up or Key.Down or Key.PageUp or Key.PageDown)
        {
            shown.CompletionList.CompletionAcceptKeys = [Key.Tab, Key.Enter];
        }
    }

    // There is nothing to suggest once nothing fits, or the word is there.
    private void HideWhenDone()
    {
        if (_suggestions is not { } shown) { return; }
        string word = _editor.Document.GetText(shown.StartOffset, _editor.CaretOffset - shown.StartOffset);
        List<ICompletionData> fits = shown.CompletionList.CurrentList;
        bool isWritten = fits.Count == 1 && fits[0].Text.Equals(word, StringComparison.OrdinalIgnoreCase);
        if (fits.Count == 0 || isWritten)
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

    private int WordStart(int offset)
    {
        while (offset > 0 && IsWord(_editor.Document.GetCharAt(offset - 1))) { offset--; }
        return offset;
    }

    private static bool IsWord(char character) => char.IsAsciiLetterOrDigit(character) || character is '$' or '%';
}
