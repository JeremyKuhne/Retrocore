// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

internal sealed partial class MediaWindow
{
    // Changes made to libraries here, each a step to take back, and those taken back.
    private readonly Stack<LibraryStep> _detailsDone = new();
    private readonly Stack<LibraryStep> _detailsUndone = new();

    // The last change of details asked for, which the next waits for.
    private Task _detailsTurn = Task.CompletedTask;

    // Why Edit takes no text for what a start does.
    private const string NotTyped = "This can't be typed here. More Settings, in the list of machines in the title's details, changes what a start does.";

    // The rows last accepted or cleared, which a second press before the list is read again asks for too.
    private IReadOnlyList<ReviewItem> _reviewed = [];

    // How many details wait to be reviewed, as the places were last read.
    private int _toReview;

    /// <summary>
    ///  Shows the details that wait to be reviewed in the active pane.
    /// </summary>
    internal void ShowReview() => _ = OpenAsync(() => new ReviewLocation(), path: null);

    /// <summary>
    ///  Accepts, corrects or clears details that wait to be reviewed.
    /// </summary>
    /// <param name="action">Which.</param>
    /// <param name="asked">The details.</param>
    /// <returns>When it is done.</returns>
    internal Task Review(ReviewAction action, IReadOnlyList<ReviewItem> asked) => InTurn(async () =>
    {
        List<ReviewItem> items = [.. asked.Except(_reviewed, ReferenceEqualityComparer.Instance).OfType<ReviewItem>()];
        if (items.Count == 0 || _overlay.Children.Count != 0) { return; }

        // An accept that was turned away is over once something else is asked for.
        if (action != ReviewAction.Accept) { _details?.ForgetAccept(); }
        switch (action)
        {
            case ReviewAction.Accept:
                if (await ChangeDetails(items.Select(item => new DetailChange(item.Library, item.Detail, item.Detail.Accepted())), accepted: true))
                {
                    _reviewed = items;
                }

                break;
            case ReviewAction.Clear:
                int names = items.RemoveAll(item => item.MustStay);
                if (names != 0)
                {
                    Notify("A title must have a name, so names were not cleared. Edit or accept them.", "info");
                }

                if (await ChangeDetails(items.Select(item => new DetailChange(item.Library, item.Detail, As(item.Detail, "")))))
                {
                    _reviewed = items;
                }

                break;
            default:
                if (items.Count == 1) { await Correct(items[0]); }
                break;
        }

        // The button pressed goes as the rows are read again, and the keyboard with it, unless it was moved elsewhere since.
        bool isLost = FocusManager?.GetFocusedElement() is null or MediaWindow;
        if (isLost && _overlay.Children.Count == 0) { _active.FocusList(); }
    });

    /// <summary>
    ///  Edits the details of a title, a release or an image.
    /// </summary>
    /// <param name="of">The entry, or null for the row selected in the active pane.</param>
    /// <returns>When it is done.</returns>
    internal Task EditDetails(LibraryEntry? of = null) => InTurn(async () =>
    {
        if (_overlay.Children.Count != 0 || (of ?? Described(_active)) is not { } entry || IsWorking()) { return; }
        if (LibraryFolders.IsReadOnly(entry.Library.Root))
        {
            Notify($"{entry.Library.Name} is read-only, so its details can't be changed.", "info");
            return;
        }

        await Edit(entry.Library, entry.Name, () => Now(entry), entry.MustHaveName);
    });

    // Edits what an image's info shows of its library.
    private Task EditFacts(ImageFacts facts) => InTurn(async () =>
    {
        if (_overlay.Children.Count != 0 || facts.Library is not { } library || IsWorking()) { return; }
        await ChangeDetails((await facts.Edit(_overlay)).Select(change => new DetailChange(library, change.Was, change.Now)));
    });

    // Asks for the details of something in a library, or of the library, and changes them.
    private async Task Edit(MediaLibrary library, string name, Func<LibraryDetail[]> read, bool mustHaveName)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        LibraryDetail[] details;
        try
        {
            // As they are now, as another program can have changed them since they were listed.
            details = await Task.Run(read);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
            return;
        }

        if (_overlay.Children.Count != 0) { return; }
        if (await DetailsBox.Show(_overlay, name, details, mustHaveName) is not
        {
            Count: > 0
        } changed)
        {
            return;
        }

        await ChangeDetails(ChangesOf(details, changed).Select(change => new DetailChange(library, change.Was, change.Now)));
    }

    /// <summary>
    ///  Gets the changes that what was typed makes to an entry's details.
    /// </summary>
    /// <param name="details">The details as they were shown.</param>
    /// <param name="typed">What was typed, by the detail's key, for those that changed.</param>
    /// <returns>The changes.</returns>
    internal static (LibraryDetail Was, LibraryDetail Now)[] ChangesOf(
        IReadOnlyList<LibraryDetail> details,
        IReadOnlyDictionary<string, string> typed)
    {
        return [.. details.Where(detail => typed.ContainsKey(detail.Key)).Select(detail => (detail, As(detail, typed[detail.Key])))];
    }

    // Asks what a detail to review is to be. One left as it is was right.
    private async Task Correct(ReviewItem item)
    {
        if (IsWorking()) { return; }
        if (!item.CanEdit)
        {
            Notify(NotTyped, "info");
            return;
        }

        LibraryDetail detail = item.Detail;
        string title = $"{item.Heading} of {item.Name}";
        string? text;
        if (detail.Key == "notes")
        {
            // They can have lines.
            IReadOnlyDictionary<string, string>? changed = await DetailsBox.Show(_overlay, title, [detail], mustHaveName: false);
            text = changed?.GetValueOrDefault(detail.Key, detail.Text);
        }
        else
        {
            text = await InputBox.Show(
                _overlay,
                title,
                $"Found in: {detail.From ?? "a program"}. What you type needs no review.",
                detail.Text,
                typed => DetailsBox.Problem(detail.Key, typed.Trim(), detail.Text, item.MustStay));
        }

        if (text is null) { return; }
        await ChangeDetails([new(item.Library, detail, text.Trim() == detail.Text.Trim() ? detail.Accepted() : As(detail, text.Trim()))]);
    }

    /// <summary>
    ///  Gets the details of an entry as its library's file has them.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <returns>The details.</returns>
    /// <exception cref="IOException">The entry is gone, or the file can't be read.</exception>
    internal static LibraryDetail[] Now(LibraryEntry entry)
    {
        string? id = LibraryTitles.Text(entry.Entry, "id");
        JsonObject now = new LibraryEditor(entry.Library).Read().Titles
            .SelectMany(LibraryEditor.Within)
            .FirstOrDefault(each => LibraryTitles.Text(each, "id") == id)
            ?? throw new IOException($"{entry.Name} is not in {entry.Library.Name} any more.");

        return [.. (entry with { Entry = now }).Details];
    }

    // The entry whose details a pane's selected row has.
    private static LibraryEntry? Described(MediaPane pane) => pane.Selected.Count == 1 ? pane.Selected[0].Described : null;

    /// <summary>
    ///  Gets a detail as someone typed it, which has no source to review.
    /// </summary>
    /// <param name="detail">The detail.</param>
    /// <param name="text">The text. An empty one takes the detail out.</param>
    /// <returns>The detail as it is to be.</returns>
    internal static LibraryDetail As(LibraryDetail detail, string text) => detail with
    {
        Value = text.Length == 0 ? null : JsonValue.Create(text),
        Source = null
    };

    private async Task<bool> ChangeDetails(IEnumerable<DetailChange> changes, bool accepted = false)
    {
        (List<DetailChange> done, _) = await Replace([.. changes], restore: false, next: accepted);
        if (done.Count == 0) { return false; }

        // The list shows what was accepted, and a message would cover the details to look at next.
        Did(new(done), accepted ? null : $"Changed {NamesOf(done)}.");
        return true;
    }

    // Takes back the last change of details or of what is in which title, or makes it again. What can't be written now stays a step to take back.
    private Task UndoDetails(bool redo) => InTurn(async () =>
    {
        Stack<LibraryStep> from = redo ? _detailsUndone : _detailsDone;
        Stack<LibraryStep> to = redo ? _detailsDone : _detailsUndone;
        if (IsCovered || from.Count == 0 || IsWorking()) { return; }
        LibraryStep made = from.Pop();
        if (made.Copy is { } copied)
        {
            (LibraryStep? undone, bool again) = await UndoCopy(made, copied, redo);
            if (undone is not null) { to.Push(undone); }
            else if (again) { from.Push(made); }
            return;
        }

        if (made is { Library: { } library, Titles: { } titles })
        {
            await UndoTitles(made, library, titles);
            return;
        }

        IReadOnlyList<DetailChange> step = made.Details;
        (List<DetailChange> done, List<DetailChange> failed) = await Replace(redo ? step : [.. step.Select(change => change.Back)], restore: true);

        // One whose library can't be written any more would keep those before it from being taken back.
        failed.RemoveAll(change => !Directory.Exists(change.Library.Root) || LibraryFolders.IsReadOnly(change.Library.Root));
        if (failed.Count != 0) { from.Push(new(redo ? failed : [.. failed.Select(change => change.Back)])); }
        if (done.Count == 0) { return; }
        to.Push(new(redo ? done : [.. done.Select(change => change.Back)]));

        // It can have been made in a library that is not shown.
        Notify($"{(redo ? "Made again" : "Took back")} the change of {NamesOf(done)}.", "info");

        async Task UndoTitles(LibraryStep made, MediaLibrary library, TitlesChange titles)
        {
            bool? put = null;
            TitlesChange change = redo ? titles : titles.Back;
            if (NamesDeleted(library, change))
            {
                Notify($"Files of those titles were deleted since, so the titles in {library.Name} are left as they are.", "info");
                return;
            }

            _ = await Arrange(library, () => (put = new LibraryArranger(library).Put(change)) == true ? change : null);
            if (put == true)
            {
                to.Push(made);
                Notify($"{(redo ? "Made again" : "Took back")} the change of titles in {library.Name}.", "info");
            }
            else if (put == false)
            {
                Notify($"{library.Name} changed since, so its titles are left as they are.", "info");
            }
            else if (Directory.Exists(library.Root) && !LibraryFolders.IsReadOnly(library.Root))
            {
                from.Push(made);
            }
        }
    });

    // Which details were changed, and in which libraries.
    private static string NamesOf(List<DetailChange> changes)
    {
        string which = string.Join(", ", changes.Select(change => DetailNames.Of(change.Now.Key)).Distinct());
        return $"{which} in {string.Join(" and ", changes.Select(change => change.Library.Name).Distinct())}";
    }

    // Runs a change of libraries once those asked for before are made and shown, so it is of the rows then selected.
    private Task InTurn(Func<Task> change)
    {
        return _detailsTurn = After(_detailsTurn);

        async Task After(Task before)
        {
            await before.ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing | ConfigureAwaitOptions.ContinueOnCapturedContext);
            await change();
        }
    }

    // Changes details of libraries, and shows them again. Gives those that were changed, and those that could not be written.
    private async Task<(List<DetailChange> Done, List<DetailChange> Failed)> Replace(IReadOnlyList<DetailChange> changes, bool restore, bool next = false)
    {
        List<DetailChange> done = [];
        List<DetailChange> failed = [];
        if (changes.Count == 0) { return (done, failed); }
        await Work(async () =>
        {
            List<string> problems = [];
            await Task.Run(() =>
            {
                foreach (IGrouping<string, DetailChange> group in changes.GroupBy(change => change.Library.Root))
                {
                    MediaLibrary library = group.First().Library;
                    try
                    {
                        done.AddRange(new LibraryEditor(library)
                            .Replace([.. group.Select(change => (change.Was, change.Now))], restore)
                            .Select(change => new DetailChange(library, change.Was, change.Now)));
                    }
                    catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is InvalidOperationException)
                    {
                        problems.Add($"{library.Name}: {exception.Message}");
                        failed.AddRange(group);
                    }
                }
            });

            if (problems.Count != 0) { Notify(string.Join("\n", problems)); }
            int left = changes.Count - done.Count - failed.Count;
            if (left != 0)
            {
                Notify($"{left:N0} {(left == 1 ? "detail" : "details")} changed since, so {(left == 1 ? "it is" : "they are")} left as found now.", "info");
            }

            _active.SelectAfter(done.Select(change => new ReviewItem(change.Library, change.Now, "", "").Key), next);
            foreach (MediaPane pane in (MediaPane[])[_left, _right]) { await pane.TitlesChanged(); }
            TitlesEdited?.Invoke();
            FindPlaces();
        });

        return (done, failed);
    }
}
