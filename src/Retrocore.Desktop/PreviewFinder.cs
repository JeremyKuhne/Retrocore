// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The box over a file's preview that finds in the whole file: text as the preview shows it, a BASIC program's listing
///  too, or bytes, which are shown in hex.
/// </summary>
/// <param name="preview">The preview.</param>
/// <param name="showBytes">Shows the file in hex, for bytes to be found in.</param>
internal sealed class PreviewFinder(TextBox preview, Func<Task> showBytes) : FindBar("Find in the file", hasFiles: false)
{
    // A row of FilePreview.Bytes after its address: a space, 16 bytes with a space before each, two spaces, the
    // characters, and the line's end.
    private const int RowBytes = 16;
    private const int RowAfterAddress = 1 + (3 * RowBytes) + 2 + RowBytes + 1;

    // The bytes that the preview shows in hex, or null when it shows text.
    private byte[]? _bytes;
    private string _fileSystem = "";
    private bool _isSwitching;
    private List<(int Start, int End)> _matches = [];

    /// <summary>
    ///  Looks in another preview from now on.
    /// </summary>
    /// <param name="bytes">The bytes that it shows in hex, or null when it shows text.</param>
    /// <param name="fileSystem">The name of the file's file system, or nothing.</param>
    internal void Use(byte[]? bytes, string fileSystem)
    {
        (_bytes, _fileSystem) = (bytes, fileSystem);
        if (!_isSwitching) { Again(); }
    }

    /// <inheritdoc/>
    protected override async Task<int> Look(string text, SectorSearch search, bool isHex, bool filesOnly, CancellationToken cancellation)
    {
        if (isHex && _bytes is null)
        {
            _isSwitching = true;
            try
            {
                await showBytes();
            }
            finally
            {
                _isSwitching = false;
            }
        }

        string shown = preview.Text ?? "";
        List<(int Start, int End)> matches = [];
        if (_bytes is { } bytes)
        {
            int digits = shown.IndexOf(' ');
            foreach (int at in search.Find(bytes, FilePreview.IsApple(_fileSystem)))
            {
                (int start, int end) = (PlaceOf(at), PlaceOf(at + search.Length - 1) + 2);

                // Only the start of a long file shows.
                if (end > shown.Length || matches.Count == MostMatches) { break; }
                matches.Add((start, end));
            }

            int PlaceOf(int at) => (at / RowBytes * (digits + RowAfterAddress)) + digits + 2 + (at % RowBytes * 3);
        }
        else if (!isHex)
        {
            int at = 0;
            while (matches.Count < MostMatches && (at = shown.IndexOf(text, at, StringComparison.OrdinalIgnoreCase)) >= 0)
            {
                matches.Add((at, at + text.Length));
                at += text.Length;
            }
        }

        cancellation.ThrowIfCancellationRequested();
        _matches = matches;
        return matches.Count;
    }

    /// <inheritdoc/>
    protected override void Forget()
    {
        _matches = [];
        preview.SelectionEnd = preview.SelectionStart;
    }

    /// <inheritdoc/>
    protected override void Show(int at)
    {
        (int start, int end) = _matches[at];
        preview.CaretIndex = start;
        preview.SelectionStart = start;
        preview.SelectionEnd = end;
        preview.ScrollToLine(preview.Text.AsSpan(0, start).Count('\n'));
    }

    /// <inheritdoc/>
    protected override int Nearest(bool isNext) => isNext
        ? _matches.FindIndex(match => match.Start >= preview.CaretIndex)
        : _matches.FindLastIndex(match => match.Start < preview.CaretIndex);
}
