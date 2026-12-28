// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A tab of a media window: the place it shows, the places it came from, and how its list is sorted and filtered.
/// </summary>
/// <param name="location">The place it opens at.</param>
internal sealed class MediaTab(MediaLocation location)
{
    private readonly Stack<MediaVisit> _back = new();
    private readonly Stack<MediaVisit> _forward = new();

    /// <summary>
    ///  Gets the place it shows.
    /// </summary>
    internal MediaLocation Location { get; private set; } = location;

    /// <summary>
    ///  Gets or sets what the place holds, or null until it is read.
    /// </summary>
    internal MediaListing? Listing { get; set; }

    /// <summary>
    ///  Gets or sets the rows to select once the list is shown, by name, and by <see cref="MediaItem.Key"/> where
    ///  known, or none for the first; and none again once they are.
    /// </summary>
    internal IReadOnlyCollection<(string Name, string? Key)> Select { get; set; } = [];

    /// <summary>
    ///  Gets the column sorted by.
    /// </summary>
    internal MediaSort Sort { get; private set; }

    /// <summary>
    ///  Gets whether the sort is from the last to the first.
    /// </summary>
    internal bool Descending { get; private set; }

    /// <summary>
    ///  Gets or sets the text a row's name must have to show, or the words a library's row must have.
    /// </summary>
    internal string Filter { get; set; } = "";

    /// <summary>
    ///  Gets or sets which titles a list of them shows.
    /// </summary>
    internal TitleFilter Titles { get; set; } = TitleFilter.Every;

    /// <summary>
    ///  Gets or sets the search for the releases that can start, or null while nobody asked for it.
    /// </summary>
    internal Task<IReadOnlySet<string>>? Startable { get; set; }

    /// <summary>
    ///  Gets or sets the folders of ROM files that <see cref="Startable"/> looks in.
    /// </summary>
    internal IReadOnlyList<string> StartableRoms { get; set; } = [];

    // What could start when the place was last read, to show until that is found again.
    private IReadOnlySet<string>? _couldStart;

    private IReadOnlySet<string>? CanStartNow => Startable is
        {
        IsCompletedSuccessfully: true
    } found ? found.Result : _couldStart;

    // The place now, for Back or Forward to come back to: a library's list as it is filtered.
    private MediaVisit Here => Location.IsLibrary ? new(Location, Filter, Titles, CanStartNow) : new(Location, "", TitleFilter.Every, CouldStart: null);

    /// <summary>
    ///  Gets whether there is a place to go back to.
    /// </summary>
    internal bool CanGoBack => _back.Count != 0;

    /// <summary>
    ///  Gets whether there is a place to go forward to.
    /// </summary>
    internal bool CanGoForward => _forward.Count != 0;

    /// <summary>
    ///  Gets or sets the rows selected, which sorting keeps, showing another tab too, and a filter those it shows.
    /// </summary>
    internal IReadOnlyList<MediaItem> Selected { get; set; } = [];

    /// <summary>
    ///  Gets the rows as sorted and filtered, folders first.
    /// </summary>
    internal IReadOnlyList<MediaItem> Rows
    {
        get
        {
            if (Listing is null) { return []; }
            IEnumerable<MediaItem> rows = Listing.Items;
            if (Filter.Length != 0)
            {
                // Every word of it for a library's rows, whose titles are found by their publisher or platform too.
                rows = rows.Where(item => item.Words.Length == 0
                    ? item.Name.Contains(Filter, StringComparison.CurrentCultureIgnoreCase)
                    : LibrarySearch.HasWords($"{item.Name}\n{item.Words}", Filter));
            }

            if (Titles != TitleFilter.Every)
            {
                IReadOnlySet<string>? startable = CanStartNow;

                rows = rows.Where(item => item.Untitled is { } image
                    ? Titles.TakesPlatform(image.Platform)
                    : item.Entry is null || Titles.Takes(item.Entry, startable));
            }

            StringComparer names = StringComparer.CurrentCultureIgnoreCase;
            IOrderedEnumerable<MediaItem> folders = rows.OrderBy(item => item.Kind != MediaItemKind.Folder);
            return Sort switch
            {
                MediaSort.Name => [.. Descending ? folders.ThenByDescending(item => item.Name, names) : folders.ThenBy(item => item.Name, names)],
                MediaSort.Type => [.. Descending ? folders.ThenByDescending(item => item.Type, names) : folders.ThenBy(item => item.Type, names)],
                MediaSort.Size => [.. Descending ? folders.ThenByDescending(item => item.Size) : folders.ThenBy(item => item.Size)],
                MediaSort.Detail when Location.IsLibrary =>
                    [.. Descending ? folders.ThenByDescending(item => item.Detail, names) : folders.ThenBy(item => item.Detail, names)],
                MediaSort.Detail => [.. Descending ? folders.ThenByDescending(item => item.DetailOrder) : folders.ThenBy(item => item.DetailOrder)],
                _ => [.. folders]
            };
        }
    }

    /// <summary>
    ///  Goes to a place, which Back leaves.
    /// </summary>
    /// <param name="to">The place.</param>
    /// <param name="select">The name of the row to select there, or null for the first.</param>
    internal void Go(MediaLocation to, string? select = null)
    {
        _back.Push(Here);
        _forward.Clear();
        Show(to, select);
    }

    /// <summary>
    ///  Shows a place in this one's stead.
    /// </summary>
    /// <param name="to">The place.</param>
    /// <param name="select">The name of the row to select there, or null for the first.</param>
    internal void Show(MediaLocation to, string? select = null)
    {
        // Several titles, or releases of one, can have one name.
        Select = select is null ? [] : [(select, to.IsLibrary ? Location.Key : null)];
        Location = to;
        Listing = null;
        Startable = null;
        _couldStart = null;
        Filter = "";
        Titles = TitleFilter.Every;
        Selected = [];
    }

    /// <summary>
    ///  Shows the same place as it was read again, with the rows of the same names selected, and the same filter. Back
    ///  and forward lead to the image as it was read again too.
    /// </summary>
    /// <param name="now">The place as it is now.</param>
    internal void Refresh(MediaLocation now)
    {
        if (Location is ImageLocation { Image: { } before } && now is ImageLocation { Image: { } after })
        {
            Renew(_back);
            Renew(_forward);

            void Renew(Stack<MediaVisit> places)
            {
                MediaVisit[] renewed =
                [
                    .. places.Select(place => place.Location is ImageLocation on && on.Image == before ? place with
                    {
                        Location = on.On(after)
                    } : place)
                ];

                places.Clear();
                foreach (MediaVisit place in renewed.Reverse()) { places.Push(place); }
            }
        }

        if (Selected.Count != 0) { Select = [.. Selected.Select(item => (item.Name, item.Key))]; }
        Location = now;
        Listing = null;
        FindStartableAgain();
        Selected = [];
    }

    /// <summary>
    ///  Gets or sets the disk that this was last read again for as the machine changed it, so that one that does not read
    ///  is tried once.
    /// </summary>
    internal DiskStamp? Followed { get; set; }

    /// <summary>
    ///  Has the same place on an image as it is now, as its list is read.
    /// </summary>
    /// <param name="now">The place as it is now.</param>
    internal void Renew(MediaLocation now) => Location = now;

    /// <summary>
    ///  Goes back a place. A library's list has the filters it was left with.
    /// </summary>
    internal void Back()
    {
        if (!CanGoBack) { return; }
        MediaLocation from = Location;
        _forward.Push(Here);
        MediaVisit back = _back.Pop();
        MediaLocation to = back.Location;

        // A library's list can lead to a place that is in another one: All Titles to a title, a release to an image.
        Show(to, from.Parent is { } parent && parent.Location.Key == to.Key ? parent.Name : to.IsLibrary ? from.Title : null);
        FilterAs(back);
    }

    /// <summary>
    ///  Goes forward a place.
    /// </summary>
    internal void Forward()
    {
        if (!CanGoForward) { return; }
        _back.Push(Here);
        MediaVisit forward = _forward.Pop();
        Show(forward.Location);
        FilterAs(forward);
    }

    private void FilterAs(MediaVisit visit) => (Filter, Titles, _couldStart) = (visit.Filter, visit.Titles, visit.CouldStart);

    /// <summary>
    ///  Has what can start found again, and shows what could until then.
    /// </summary>
    internal void FindStartableAgain()
    {
        _couldStart = CanStartNow;
        Startable = null;
    }

    /// <summary>
    ///  Sorts by a column, and again by it the other way.
    /// </summary>
    /// <param name="column">The column. The third press gives the place's own order back.</param>
    internal void SortBy(MediaSort column)
    {
        if (Sort != column)
        {
            Sort = column;
            Descending = false;
        }
        else if (!Descending)
        {
            Descending = true;
        }
        else
        {
            Sort = MediaSort.None;
            Descending = false;
        }
    }
}
