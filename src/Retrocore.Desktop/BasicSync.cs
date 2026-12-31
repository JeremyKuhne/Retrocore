// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Keeps track of whether the program in the BASIC editor and the one in the machine are the same, and which of them
///  changed.
/// </summary>
internal sealed class BasicSync
{
    // The machine's program as the editor last had it.
    private string? _version;
    private string _text = "";

    // What BASIC lists for it, which can be written differently: capitals, spaces and the ends of lines.
    private string _listing = "";

    // Whether some of the program was written in the editor, so that its text isn't the machine's to clear. It stays so as
    // lines are typed in the machine too, until a program with none of its lines takes its place.
    private bool _isOwn;

    /// <summary>
    ///  Gets whether the editor has changes that the machine doesn't.
    /// </summary>
    internal bool IsEdited { get; private set; }

    /// <summary>
    ///  Gets whether the machine's program changed too since the editor had it.
    /// </summary>
    internal bool IsConflict { get; private set; }

    /// <summary>
    ///  Gets the version whose text is known, so that it needn't be read again.
    /// </summary>
    internal string? Known => IsConflict ? null : _version;

    /// <summary>
    ///  Takes note of what is in the editor after somebody changed it.
    /// </summary>
    /// <param name="text">The text.</param>
    internal void Edited(string text)
    {
        _isOwn = true;
        IsEdited = text != _text;
        if (!IsEdited) { IsConflict = false; }
    }

    /// <summary>
    ///  Compares the machine's program with what is known of it.
    /// </summary>
    /// <param name="now">The machine's program.</param>
    /// <param name="editor">The editor's text.</param>
    /// <returns>Whether the editor is to show the machine's program, which <see cref="Take"/> then notes.</returns>
    internal bool Look(BasicNow now, string editor)
    {
        if (now.Problem is not null) { return false; }
        if (now.Version == _version)
        {
            IsConflict = false;
            return false;
        }

        bool isEmpty = string.IsNullOrWhiteSpace(now.Text);
        if (isEmpty && _isOwn && !string.IsNullOrWhiteSpace(editor))
        {
            // NEW, a reset or a machine that was started again: the editor has the only copy.
            (_version, _text, _listing) = (now.Version, now.Text, now.Text);
            (IsEdited, IsConflict) = (true, false);
            return false;
        }

        if (!IsEdited) { return true; }
        if (now.Text == editor.ReplaceLineEndings("\n"))
        {
            Take(now);
            return false;
        }

        IsConflict = true;
        return false;
    }

    /// <summary>
    ///  Notes that the editor has the machine's program.
    /// </summary>
    /// <param name="now">The program.</param>
    internal void Take(BasicNow now)
    {
        _isOwn = _isOwn && _listing.Split('\n').Intersect(now.Text.Split('\n')).Any(line => line.Length != 0);
        (_version, _text, _listing) = (now.Version, now.Text, now.Text);
        IsEdited = IsConflict = false;
    }

    /// <summary>
    ///  Notes that the machine has the editor's program.
    /// </summary>
    /// <param name="version">Its version in memory.</param>
    /// <param name="text">The editor's text.</param>
    /// <param name="listing">What the machine lists for it.</param>
    internal void Stored(string version, string text, string listing)
    {
        (_version, _text, _listing) = (version, text, listing);
        IsEdited = IsConflict = false;
    }

    /// <summary>
    ///  Forgets the machine's program, as another machine is started.
    /// </summary>
    /// <param name="editor">The editor's text.</param>
    internal void Forget(string editor)
    {
        (_version, _text, _listing) = (null, "", "");
        IsConflict = false;
        IsEdited = _isOwn && !string.IsNullOrWhiteSpace(editor);
    }
}
