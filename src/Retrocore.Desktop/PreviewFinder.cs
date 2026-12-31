// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The box over a file's preview that finds in the whole file: text as the preview shows it, a BASIC program's listing
///  too, or bytes, which are shown in hex. It can find in all the files of the image as well: text in those that are BASIC
///  programs or text, and bytes in every one.
/// </summary>
/// <param name="preview">The preview.</param>
/// <param name="showBytes">Shows the file in hex, for bytes to be found in.</param>
/// <param name="showFile">Selects the file of a match, and shows it in the match's form.</param>
internal sealed class PreviewFinder(TextBox preview, Func<Task> showBytes, Action<PreviewMatch> showFile)
    : FindBar("Find in the file", hasAllFiles: true)
{
    // A row of FilePreview.Bytes after its address: a space, 16 bytes with a space before each, two spaces, the
    // characters, and the line's end.
    private const int RowBytes = 16;
    private const int RowAfterAddress = 1 + (3 * RowBytes) + 2 + RowBytes + 1;

    private PreviewedFile _file = new(On: null, Number: 0, Path: null, FileSystem: "", Bytes: null);
    private bool _isSwitching;
    private List<PreviewMatch> _matches = [];

    // The places of all the files searched, in the order of the matches.
    private Dictionary<(int Number, string Path), int> _order = [];

    // The match whose file is being shown.
    private PreviewMatch? _coming;

    /// <summary>
    ///  Finds in another preview from now on.
    /// </summary>
    /// <param name="file">What it shows.</param>
    internal void Use(PreviewedFile file)
    {
        bool isSameImage = file.On is { } on && _file.On is { } last && ReferenceEquals(on.Image.Bytes, last.Image.Bytes);
        _file = file;
        BlockAllFiles(file.On is { Image.Volumes.Count: > 0 } ? null : "Open an image to find in all its files");
        if (_isSwitching) { return; }
        if (!AllFiles || !isSameImage)
        {
            _coming = null;
            Again();
            return;
        }

        if (_coming is { } coming)
        {
            // While a folder is read, no file shows.
            if (file.Path is null) { return; }
            _coming = null;
            if (Shows(coming))
            {
                Mark(coming);
                return;
            }
        }

        Leave();
    }

    /// <inheritdoc/>
    protected override async Task<int> Look(string text, SectorSearch search, bool isHex, bool allFiles, CancellationToken cancellation)
    {
        _coming = null;
        if (allFiles && _file.On is { } on)
        {
            Dictionary<(int Number, string Path), int> order = [];
            List<PreviewMatch> all = await Task.Run(() => InAll(on.Image, text, search, isHex, order, cancellation), cancellation);
            cancellation.ThrowIfCancellationRequested();
            (_matches, _order) = (all, order);
            return all.Count;
        }

        if (isHex && _file.Bytes is null)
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

        cancellation.ThrowIfCancellationRequested();
        PreviewedFile file = _file;
        string shown = preview.Text ?? "";
        IEnumerable<(int Start, int End)> places = file.Bytes is { } bytes
            ? InBytes(shown, bytes, file.FileSystem, search)
            : isHex ? [] : InText(shown, text);

        _matches =
        [
            .. places
                .Take(MostMatches)
                .Select(place => new PreviewMatch(file.Number, file.Path, file.Bytes is not null, place.Start, place.End))
        ];

        return _matches.Count;
    }

    /// <inheritdoc/>
    protected override void Forget()
    {
        _matches = [];
        _coming = null;
        preview.SelectionEnd = preview.SelectionStart;
    }

    /// <inheritdoc/>
    protected override void Show(int at)
    {
        PreviewMatch match = _matches[at];
        if (!AllFiles || Shows(match))
        {
            Mark(match);
            return;
        }

        _coming = match;
        showFile(match);
    }

    /// <inheritdoc/>
    protected override int Nearest(bool isNext)
    {
        int here = _file.Path is { } path ? _order.GetValueOrDefault((_file.Number, path), -1) : -1;
        return isNext
            ? _matches.FindIndex(match => Compare(match) >= 0)
            : _matches.FindLastIndex(match => Compare(match) < 0);

        int Compare(PreviewMatch match)
        {
            int file = AllFiles && match.Path is { } on ? _order[(match.Number, on)].CompareTo(here) : 0;
            return file != 0 ? file : match.Start.CompareTo(preview.CaretIndex);
        }
    }

    /// <inheritdoc/>
    protected override string Where()
    {
        if (!AllFiles) { return ""; }
        int files = _matches.Select(match => (match.Number, match.Path)).Distinct().Count();
        return $" in {files:N0} {(files == 1 ? "file" : "files")}";
    }

    private bool Shows(PreviewMatch match) =>
        _file.Number == match.Number && _file.Path == match.Path && _file.Bytes is not null == match.IsBytes;

    private void Mark(PreviewMatch match)
    {
        preview.CaretIndex = match.Start;
        preview.SelectionStart = match.Start;
        preview.SelectionEnd = match.End;
        preview.ScrollToLine(preview.Text.AsSpan(0, match.Start).Count('\n'));
    }

    // Finds in all of an image's files, each directory's before those of the directories in it.
    private static List<PreviewMatch> InAll(
        MediaImage image,
        string text,
        SectorSearch search,
        bool isHex,
        Dictionary<(int Number, string Path), int> order,
        CancellationToken cancellation)
    {
        List<PreviewMatch> found = [];
        for (int number = 1; number <= image.Volumes.Count; number++)
        {
            IMediaVolume volume = image.Volumes[number - 1];
            Stack<string> directories = new([""]);
            while (directories.TryPop(out string? directory))
            {
                IReadOnlyList<MediaFile> files = Attempt(() => volume.List(directory)) ?? [];
                foreach (MediaFile file in files)
                {
                    cancellation.ThrowIfCancellationRequested();
                    if (file.IsDirectory) { continue; }
                    order[(number, file.Path)] = order.Count;
                    if (Attempt(() => volume.Read(file.Path)) is not { } contents) { continue; }
                    if (contents.Length > MediaItem.LongestPreview) { contents = contents[..MediaItem.LongestPreview]; }
                    foreach ((int start, int end) in InFile(volume.FileSystem, file, contents, text, search, isHex))
                    {
                        found.Add(new(number, file.Path, isHex, start, end));
                        if (found.Count == MostMatches) { return found; }
                    }
                }

                foreach (MediaFile inner in files.Where(file => file.IsDirectory).Reverse())
                {
                    directories.Push(inner.Path);
                }
            }
        }

        return found;
    }

    private static IEnumerable<(int Start, int End)> InFile(
        string fileSystem,
        MediaFile file,
        byte[] contents,
        string text,
        SectorSearch search,
        bool isHex)
    {
        if (isHex)
        {
            return search.Find(contents, hasScreenCodes: false).Any()
                ? InBytes(Cut(FilePreview.Bytes(fileSystem, file, contents)), contents, fileSystem, search)
                : [];
        }

        FilePreview preview = FilePreview.Of(fileSystem, file, contents);
        return preview.Kind == FilePreviewKind.Bytes ? [] : InText(Cut(preview), text);
    }

    // As much of a preview as shows.
    private static string Cut(FilePreview preview) =>
        preview.Text.Length <= MediaWindow.LongestPreview ? preview.Text : preview.Text[..MediaWindow.LongestPreview];

    private static IEnumerable<(int Start, int End)> InText(string shown, string text)
    {
        int at = 0;
        while ((at = shown.IndexOf(text, at, StringComparison.OrdinalIgnoreCase)) >= 0)
        {
            yield return (at, at + text.Length);
            at += text.Length;
        }
    }

    private static IEnumerable<(int Start, int End)> InBytes(string shown, byte[] bytes, string fileSystem, SectorSearch search)
    {
        int digits = shown.IndexOf(' ');
        foreach (int at in search.Find(bytes, FilePreview.IsApple(fileSystem)))
        {
            (int start, int end) = (PlaceOf(at), PlaceOf(at + search.Length - 1) + 2);

            // Only the start of a long file shows.
            if (end > shown.Length) { yield break; }
            yield return (start, end);
        }

        int PlaceOf(int at) => (at / RowBytes * (digits + RowAfterAddress)) + digits + 2 + (at % RowBytes * 3);
    }

    private static T? Attempt<T>(Func<T> read) where T : class
    {
        try
        {
            return read();
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return null;
        }
    }
}
