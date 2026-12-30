// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Taking images out of a library, deleting their files, and storing them in another format.
internal sealed partial class MediaWindow
{
    // The libraries' files that were deleted here. A step from before can't put back a title that names one.
    private readonly HashSet<string> _deleted = [with(LibraryFile.PathComparer)];

    /// <summary>
    ///  Takes the active pane's selected titles, releases or images out of their library.
    /// </summary>
    /// <param name="delete">Whether to delete their files too, or null to ask.</param>
    /// <returns>When it is done.</returns>
    internal Task RemoveSelected(bool? delete = null) => Movable(_active) is { } entries ? RemoveEntries(entries, delete) : Task.CompletedTask;

    /// <summary>
    ///  Stores the active pane's selected titles', releases' or images' files in a format that is asked for.
    /// </summary>
    /// <returns>When it is done.</returns>
    internal Task ConvertSelected() => Movable(_active) is { } entries ? ConvertEntries(entries) : Task.CompletedTask;

    // Takes titles, releases or images out of their library, asking what is to become of their files.
    private Task RemoveEntries(IReadOnlyList<LibraryEntry> entries, bool? delete = null) => InTurn(async () =>
    {
        if (OneLibrary(entries, "remove") is not { } library) { return; }
        LibraryImages images = ImagesOf(library);
        List<string> ids = IdsOf(entries);
        IReadOnlyList<string> files = [];
        bool read = false;
        await Work(async () =>
        {
            files = await Task.Run(() => images.FilesOf(ids));
            read = true;
        });

        if (!read) { return; }
        string what = Called(entries);
        if (delete is null && files.Count != 0)
        {
            string keep = files.Count == 1 ? "Keep File" : "Keep Files";
            string remove = Discards(files.Count == 1 ? "File" : "Files");
            string says = files.Count == 1
                ? $"What should happen to its file? Keeping it will move it to \"{UntitledLocation.Name}.\""
                : $"What should happen to the files? Keeping them will move them to \"{UntitledLocation.Name}.\"";

            string? answer = await Dialog.Ask(
                _overlay,
                $"Remove {what} from {library.Name}?\n\n{says}\n\n{Listed(files)}",
                [keep, remove]);

            if (answer is null) { return; }
            delete = answer == remove;
        }

        bool deletes = delete == true;
        LibraryImagesChange? done = null;
        TitlesChange? change = await Arrange(library, () => (done = images.Remove(ids, deletes)).Change);
        if (change is null || done is null) { return; }
        if (deletes)
        {
            await FilesChanged(library, done);
            if (done.Deleted.Count == 0) { Did(new([], library, change), message: null); }
            Told(done, done.Images == 0 ? $"Removed {what} from {library.Name}." : $"Removed {what} from {library.Name}, and {Discarded(done.Images)}.");
            return;
        }

        string kept = files.Count switch
        {
            0 => "",
            1 => " Its file is still in the library's folder.",
            _ => " The files are still in the library's folder."
        };

        Did(new([], library, change), $"Removed {what} from {library.Name}.{kept}");
    });

    // Deletes the files of images that are in no title.
    private Task DeleteUntitled(UntitledImage[] untitled) => InTurn(async () =>
    {
        if (_overlay.Children.Count != 0 || untitled.Length == 0 || IsWorking()) { return; }
        MediaLibrary library = untitled[0].Library;
        List<string> files = [.. untitled.Select(image => image.Image.String("path")).OfType<string>()];
        string says = files.Count == 1 ? Gone("It", one: true) : Gone("They", one: false);
        string? answer = await Dialog.Ask(
            _overlay,
            $"Delete {Files(files.Count)} from {library.Name}? {says}\n\n{Listed(files)}",
            [files.Count == 1 ? "Delete File" : "Delete Files"]);

        if (answer is null) { return; }
        LibraryImagesChange? done = null;
        await Arrange(library, () => (done = ImagesOf(library).Delete(files)).Change);
        if (done is null) { return; }
        await FilesChanged(library, done);
        string said = done.Images == 0 ? "deleted no files" : Discarded(done.Images);
        Told(done, $"{char.ToUpperInvariant(said[0])}{said[1..]}.");
    });

    // Has a library store images in the format that is picked.
    private Task ConvertEntries(IReadOnlyList<LibraryEntry> entries, string? called = null) => InTurn(async () =>
    {
        if (OneLibrary(entries, "convert") is not { } library) { return; }
        LibraryImages images = ImagesOf(library);
        List<string> ids = IdsOf(entries);
        string what = called ?? Called(entries);
        IReadOnlyList<LibraryFormat>? formats = null;
        await Work(async () => formats = await Task.Run(() => images.Formats(ids, _closed.Token)));
        if (formats is null || _overlay.Children.Count != 0) { return; }
        if (formats.Count == 0)
        {
            Notify($"No other format holds {what}.", "info");
            return;
        }

        int most = formats.Max(format => format.Changes + format.Already);
        QuickPickItem<LibraryFormat>? picked = await QuickPick.Show(
            _overlay,
            [
                .. formats.Select(format => new QuickPickItem<LibraryFormat>
                {
                    Label = FormatName(format),
                    Description = (format.Extension ?? OnlyOne(format)) is { } extension ? $".{extension}{(format.Compress ? ".gz" : "")}" : null,
                    Detail = Says(format),
                    Value = format
                })
            ],
            OnlyOne(formats[0]) is { } from ? $"Convert {what} from {from.ToUpperInvariant()}" : $"Convert {what}",
            "Select the new image format",
            hint: IsThirteenSector(formats) ? "A 13-sector disk doesn't fit in DSK, DO, PO or 2MG." : null);

        if (picked?.Value is not { } to) { return; }
        const int Most = 8;
        string losses = to.Losses.Count == 0
            ? ""
            : $"\n\nThe new {(to.Changes == 1 ? "file" : "files")} won't have:\n\n{string.Join('\n', to.Losses.Take(Most))}{(to.Losses.Count > Most ? $"\nAnd {to.Losses.Count - Most} more." : "")}";

        string originals = to.Changes == 1 ? "Original" : "Originals";
        string discard = Discards(originals);
        string says = to.Changes == 1
            ? $"What should happen to the original? Keeping it will move it to \"{UntitledLocation.Name}.\""
            : $"What should happen to the originals? Keeping them will move them to \"{UntitledLocation.Name}.\"";

        string? answer = await Dialog.Ask(
            _overlay,
            $"Convert {Files(to.Changes)} in {library.Name} to {FormatSaid(to)}?{losses}\n\n{says}",
            [$"Keep {originals}", discard]);

        if (answer is null) { return; }
        bool deletes = answer == discard;
        LibraryImagesChange? done = null;
        TitlesChange? change = await Arrange(library, () => (done = images.Convert(ids, to, deletes, _closed.Token)).Change);
        if (change is null || done is null) { return; }
        await FilesChanged(library, done);
        string message = done.Images == 0 ? "No files were converted." : $"Converted {Files(done.Images)} to {FormatSaid(to)}, from {done.Before:N0} bytes to {done.After:N0}.";
        if (deletes || done.Images == 0 || done.Left.Count != 0)
        {
            if (done.Deleted.Count == 0 && done.Images != 0) { Did(new([], library, change), message: null); }
            Told(done, message);
            return;
        }

        Did(new([], library, change), message);

        // What there is to know before picking it, or null.
        string? Says(LibraryFormat format)
        {
            int holds = format.Changes + format.Already;
            List<string> says = [];
            if (holds != most) { says.Add($"Only {holds:N0} of {Files(most)}."); }
            if (format.Losses.Count != 0) { says.Add(most == 1 ? Losses(format.Losses) : "Loses some of the data."); }
            string be = format.Already == 1 ? "is" : "are";
            if (format.Already != 0) { says.Add($"{format.Already:N0} already {be}."); }
            return says.Count == 0 ? null : string.Join(' ', says);
        }
    });

    // Converts every image of a library's titles.
    private async Task ConvertLibrary(MediaLibrary library)
    {
        List<LibraryEntry>? titles = null;
        await Work(async () => titles = await Task.Run(() => (List<LibraryEntry>)
        [
            .. new LibraryEditor(library).Read().Titles.Select(title =>
                new LibraryEntry(library, title, LibraryTitles.TitleKeys, LibraryTitles.Text(title, "name") ?? ""))
        ]));

        if (titles is null) { return; }
        if (titles.Count == 0)
        {
            Notify($"{library.Name} has no titles yet.", "info");
            return;
        }

        await ConvertEntries(titles, library.Name);
    }

    // The library that entries are of, when they can be changed now.
    private MediaLibrary? OneLibrary(IReadOnlyList<LibraryEntry> entries, string what)
    {
        if (_overlay.Children.Count != 0 || entries.Count == 0 || IsWorking()) { return null; }
        MediaLibrary library = entries[0].Library;
        if (entries.Any(entry => entry.Library.Root != library.Root))
        {
            Notify($"Select what is in one library to {what} it.", "info");
            return null;
        }

        if (!LibraryFolders.IsReadOnly(library.Root)) { return library; }
        Notify($"{library.Name} is read-only.", "info");
        return null;
    }

    private static List<string> IdsOf(IReadOnlyList<LibraryEntry> entries) =>
        [.. entries.Select(entry => LibraryTitles.Text(entry.Entry, "id")).OfType<string>()];

    private static string Called(IReadOnlyList<LibraryEntry> entries) => entries is [{ } only]
        ? only.Name
        : $"{entries.Count:N0} {(entries[0].Keys == LibraryTitles.TitleKeys ? "titles" : entries[0].Keys == LibraryTitles.ReleaseKeys ? "releases" : "disks")}";

    private static string FormatName(LibraryFormat format) => (format.Format, format.Compress) switch
    {
        ({ } name, true) => $"{name}, compressed",
        ({ } name, false) => name,
        (null, true) => $"{OnlyOne(format)?.ToUpperInvariant() ?? "Current formats"}, compressed",
        _ => $"{OnlyOne(format)?.ToUpperInvariant() ?? "Current formats"}, not compressed"
    };

    // The same in a sentence.
    private static string FormatSaid(LibraryFormat format) => (format.Format, format.Compress) switch
    {
        ({ } name, true) => $"compressed {name}",
        ({ } name, false) => name,
        (null, true) => OnlyOne(format) is { } only ? $"compressed {only.ToUpperInvariant()}" : "their current formats, compressed",
        _ => OnlyOne(format) is { } only ? $"{only.ToUpperInvariant()}, not compressed" : "their current formats, not compressed"
    };

    // The extension that all of the images have now, or null.
    private static string? OnlyOne(LibraryFormat format) => format.From is [{ } only] ? only : null;

    // Whether the images are of DOS 3.2's kind of disk, which the formats of 16 sectors have no room for.
    private static bool IsThirteenSector(IReadOnlyList<LibraryFormat> formats)
    {
        bool isThirteen = formats[0].From.Contains("d13") || formats.Any(format => format.Format == "D13");
        return isThirteen && !formats.Any(format => format.Format is "DSK" or "DO" or "PO" or "2MG");
    }

    // Files that are deleted go to the system's trash where it has one. Those that machines use stay, and those with
    // changes that are not saved are not converted without them.
    private LibraryImages ImagesOf(MediaLibrary library) =>
        new(library, RetrocorePlaces.Current.LocalData, Trash.IsSupported ? Trash.Put : null, Staying(), Busy);

    // What becomes of what is deleted.
    private static string Gone(string what, bool one) =>
        Trash.IsSupported ? $"{what} {(one ? "goes" : "go")} to {Trash.Name}." : $"{what} can't be brought back.";

    // The button that deletes files.
    private static string Discards(string what) =>
        Trash.IsSupported ? $"Move {what} to {Trash.Name["the ".Length..]}" : $"Delete {what} for Good";

    private static string Discarded(int count) =>
        Trash.IsSupported ? $"moved {Files(count)} to {Trash.Name}" : $"deleted {Files(count)}";

    private static string Files(int count) => $"{count:N0} {(count == 1 ? "file" : "files")}";

    private static string Listed(IReadOnlyList<string> files)
    {
        const int Most = 8;
        return $"{string.Join('\n', files.Take(Most).Select(Path.GetFileName))}{(files.Count > Most ? $"\nAnd {files.Count - Most:N0} more." : "")}";
    }

    // Has the folders of a library that are shown read again, and keeps which of its files are gone.
    private async Task FilesChanged(MediaLibrary library, LibraryImagesChange done)
    {
        _deleted.UnionWith([.. done.Deleted.Select(library.FullPathOf).OfType<string>()]);
        foreach (MediaPane pane in (MediaPane[])[_left, _right]) { await pane.LibraryChanged(library); }
    }

    // Whether a change has titles name files that were deleted since.
    private bool NamesDeleted(MediaLibrary library, TitlesChange change)
    {
        return Files(change.Now).Except(Files(change.Was), LibraryFile.PathComparer)
            .Any(path => library.FullPathOf(path) is { } full && _deleted.Contains(full) && !File.Exists(full));

        static IEnumerable<string> Files(IReadOnlyList<JsonObject> titles) => LibraryTitles.All(titles).Select(each => each.Image)
            .Concat(titles.SelectMany(LibraryTitles.AllExtras))
            .Select(entry => LibraryTitles.Text(entry, "path"))
            .OfType<string>();
    }

    private void Told(LibraryImagesChange done, string message)
    {
        if (done.Left.Count == 0)
        {
            Notify(message, "info");
            return;
        }

        (string file, string why) = done.Left[0];
        string more = done.Left.Count == 1 ? "" : $" {done.Left.Count - 1:N0} more were left too.";
        Notify($"{message} {Path.GetFileName(file)} was left: {why}{more}", "info");
    }
}
